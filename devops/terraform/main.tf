terraform {
  required_version = ">= 1.5.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {
  host = var.docker_host
}

locals {
  repo_root = abspath("${path.module}/../..")

  postgres_name = "${var.name_prefix}-postgres"
  redis_name    = "${var.name_prefix}-redis"
  ms1_name      = "${var.name_prefix}-ms1"
  ms2_name      = "${var.name_prefix}-ms2"
  docs_name     = "${var.name_prefix}-docs-portal"

  # Shared by MS1 (Prisma) and MS2 (psycopg2 strips the ?schema= query itself).
  # Credentials are URL-encoded so passwords containing @ : / # etc. don't break the URL.
  database_url = "postgresql://${urlencode(var.postgres_user)}:${urlencode(var.postgres_password)}@${local.postgres_name}:5432/${var.postgres_db}?schema=public"
  redis_url    = "redis://${local.redis_name}:6379"

  # Rebuild an image only when its sources change
  ms1_src_hash = sha1(join("", [
    for f in sort(concat(
      tolist(fileset("${local.repo_root}/ms1", "src/**")),
      tolist(fileset("${local.repo_root}/ms1", "prisma/**")),
      tolist(fileset("${local.repo_root}/ms1", "scripts/**")),
      ["package.json", "package-lock.json", "tsconfig.json", "Dockerfile"],
    )) : filesha1("${local.repo_root}/ms1/${f}")
  ]))

  ms2_src_hash = sha1(join("", [
    for f in sort(concat(
      tolist(fileset("${local.repo_root}/ms2", "app/**/*.py")),
      ["requirements.txt", "Dockerfile"],
    )) : filesha1("${local.repo_root}/ms2/${f}")
  ]))

  docs_src_hash = sha1(join("", [
    for f in sort(concat(
      tolist(fileset("${local.repo_root}/docs-portal", "app/**")),
      tolist(fileset("${local.repo_root}/docs-portal", "components/**")),
      tolist(fileset("${local.repo_root}/docs-portal", "lib/**")),
      ["package.json", "package-lock.json", "next.config.mjs", "tailwind.config.ts", "Dockerfile"],
    )) : filesha1("${local.repo_root}/docs-portal/${f}")
  ]))
}

# ---------------------------------------------------------------------------
# Network & volumes
# ---------------------------------------------------------------------------

resource "docker_network" "resumeproof" {
  name = "${var.name_prefix}-network"
}

resource "docker_volume" "postgres_data" {
  name = "${var.name_prefix}-postgres-data"
}

resource "docker_volume" "redis_data" {
  name = "${var.name_prefix}-redis-data"
}

# ---------------------------------------------------------------------------
# Images
# ---------------------------------------------------------------------------

resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = true
}

resource "docker_image" "redis" {
  name         = "redis:7-alpine"
  keep_locally = true
}

resource "docker_image" "ms1" {
  name         = "resumeproof/ms1:${var.image_tag}"
  keep_locally = true

  build {
    context = "${local.repo_root}/ms1"
  }

  triggers = {
    src_hash = local.ms1_src_hash
  }
}

resource "docker_image" "ms2" {
  name         = "resumeproof/ms2:${var.image_tag}"
  keep_locally = true

  build {
    context = "${local.repo_root}/ms2"
  }

  triggers = {
    src_hash = local.ms2_src_hash
  }
}

resource "docker_image" "docs_portal" {
  name         = "resumeproof/docs-portal:${var.image_tag}"
  keep_locally = true

  build {
    context = "${local.repo_root}/docs-portal"
    build_args = {
      NEXT_PUBLIC_API_URL = var.api_public_url
    }
  }

  triggers = {
    src_hash = local.docs_src_hash
    api_url  = var.api_public_url
  }
}

# ---------------------------------------------------------------------------
# Data layer: PostgreSQL + Redis (BullMQ "verification-queue")
# ---------------------------------------------------------------------------

resource "docker_container" "postgres" {
  name    = local.postgres_name
  image   = docker_image.postgres.image_id
  restart = "unless-stopped"

  env = [
    "POSTGRES_USER=${var.postgres_user}",
    "POSTGRES_PASSWORD=${var.postgres_password}",
    "POSTGRES_DB=${var.postgres_db}",
  ]

  volumes {
    volume_name    = docker_volume.postgres_data.name
    container_path = "/var/lib/postgresql/data"
  }

  dynamic "ports" {
    for_each = var.expose_data_ports ? [1] : []
    content {
      internal = 5432
      external = var.postgres_host_port
      ip       = "127.0.0.1"
    }
  }

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.postgres_user} -d ${var.postgres_db}"]
    interval = "5s"
    timeout  = "5s"
    retries  = 10
  }

  networks_advanced {
    name = docker_network.resumeproof.name
  }

  wait         = true
  wait_timeout = 120
}

resource "docker_container" "redis" {
  name    = local.redis_name
  image   = docker_image.redis.image_id
  restart = "unless-stopped"

  # AOF persistence so queued verification jobs survive a restart
  command = ["redis-server", "--appendonly", "yes"]

  volumes {
    volume_name    = docker_volume.redis_data.name
    container_path = "/data"
  }

  dynamic "ports" {
    for_each = var.expose_data_ports ? [1] : []
    content {
      internal = 6379
      external = var.redis_host_port
      ip       = "127.0.0.1"
    }
  }

  healthcheck {
    test     = ["CMD", "redis-cli", "ping"]
    interval = "5s"
    timeout  = "3s"
    retries  = 10
  }

  networks_advanced {
    name = docker_network.resumeproof.name
  }

  wait         = true
  wait_timeout = 60
}

# ---------------------------------------------------------------------------
# MS1 — API gateway / orchestrator (runs `prisma migrate deploy` on start)
# ---------------------------------------------------------------------------

resource "docker_container" "ms1" {
  name    = local.ms1_name
  image   = docker_image.ms1.image_id
  restart = "unless-stopped"

  env = [
    "NODE_ENV=production",
    "MS1_PORT=7002",
    "LOG_LEVEL=${var.log_level}",
    "DATABASE_URL=${local.database_url}",
    "REDIS_URL=${local.redis_url}",
    "DOCS_PORTAL_URL=${var.docs_portal_public_url}",
    "JWT_SECRET=${var.jwt_secret}",
    "JWT_ACCESS_TTL=${var.jwt_access_ttl}",
    "JWT_REFRESH_TTL=${var.jwt_refresh_ttl}",
    "INTERNAL_SECRET=${var.internal_secret}",
    "SMTP_HOST=${var.smtp_host}",
    "SMTP_PORT=${var.smtp_port}",
    "SMTP_USER=${var.smtp_user}",
    "SMTP_PASS=${var.smtp_pass}",
    "SMTP_FROM=${var.smtp_from}",
    "ADMIN_EMAIL=${var.admin_email}",
    "ADMIN_PASSWORD=${var.admin_password}",
    "OTEL_ENABLED=false",
  ]

  ports {
    internal = 7002
    external = var.ms1_host_port
  }

  networks_advanced {
    name = docker_network.resumeproof.name
  }

  depends_on = [docker_container.postgres, docker_container.redis]
}

# ---------------------------------------------------------------------------
# MS2 — verification worker (consumes BullMQ jobs, calls back into MS1)
# ---------------------------------------------------------------------------

resource "docker_container" "ms2" {
  name    = local.ms2_name
  image   = docker_image.ms2.image_id
  restart = "unless-stopped"

  env = [
    "MS2_PORT=3002",
    "DATABASE_URL=${local.database_url}",
    "REDIS_URL=${local.redis_url}/0",
    "MS1_INTERNAL_URL=http://${local.ms1_name}:7002",
    "INTERNAL_SECRET=${var.internal_secret}",
    "GROQ_API_KEY=${var.groq_api_key}",
    "GITHUB_TOKEN=${var.github_token}",
  ]

  ports {
    internal = 3002
    external = var.ms2_host_port
  }

  networks_advanced {
    name = docker_network.resumeproof.name
  }

  depends_on = [docker_container.ms1]
}

# ---------------------------------------------------------------------------
# Docs Portal — marketing site + client dashboard
# ---------------------------------------------------------------------------

resource "docker_container" "docs_portal" {
  name    = local.docs_name
  image   = docker_image.docs_portal.image_id
  restart = "unless-stopped"

  ports {
    internal = 3000
    external = var.docs_portal_host_port
  }

  networks_advanced {
    name = docker_network.resumeproof.name
  }

  depends_on = [docker_container.ms1]
}
