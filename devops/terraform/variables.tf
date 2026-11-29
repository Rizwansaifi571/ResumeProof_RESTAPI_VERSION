# ---------------------------------------------------------------------------
# Docker host & naming
# ---------------------------------------------------------------------------

variable "docker_host" {
  description = "Docker daemon address. Linux/macOS: unix:///var/run/docker.sock — Windows (Docker Desktop): npipe:////./pipe/docker_engine"
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "name_prefix" {
  description = "Prefix for every container, network and volume"
  type        = string
  default     = "resumeproof"
}

variable "image_tag" {
  description = "Tag applied to the locally built ResumeProof images"
  type        = string
  default     = "latest"
}

# ---------------------------------------------------------------------------
# Host ports & public URLs
# ---------------------------------------------------------------------------

variable "ms1_host_port" {
  description = "Host port for the MS1 public API"
  type        = number
  default     = 7002
}

variable "ms2_host_port" {
  description = "Host port for the MS2 health endpoint"
  type        = number
  default     = 3002
}

variable "docs_portal_host_port" {
  description = "Host port for the Docs Portal"
  type        = number
  default     = 3000
}

variable "expose_data_ports" {
  description = "Publish Postgres and Redis on 127.0.0.1 (for Prisma Studio, psql, redis-cli). Leave false if the root docker-compose Redis already uses 6379."
  type        = bool
  default     = false
}

variable "postgres_host_port" {
  description = "Host port for Postgres when expose_data_ports = true"
  type        = number
  default     = 5432
}

variable "redis_host_port" {
  description = "Host port for Redis when expose_data_ports = true"
  type        = number
  default     = 6379
}

variable "api_public_url" {
  description = "Browser-reachable MS1 URL, baked into the Docs Portal bundle as NEXT_PUBLIC_API_URL"
  type        = string
  default     = "http://localhost:7002"
}

variable "docs_portal_public_url" {
  description = "Browser-reachable Docs Portal URL, used by MS1 for links in emails (DOCS_PORTAL_URL)"
  type        = string
  default     = "http://localhost:3000"
}

# ---------------------------------------------------------------------------
# PostgreSQL
# ---------------------------------------------------------------------------

variable "postgres_user" {
  type    = string
  default = "postgres"
}

variable "postgres_password" {
  type      = string
  sensitive = true
}

variable "postgres_db" {
  type    = string
  default = "resumeproof"
}

# ---------------------------------------------------------------------------
# MS1 settings
# ---------------------------------------------------------------------------

variable "log_level" {
  type    = string
  default = "info"
}

variable "jwt_secret" {
  type      = string
  sensitive = true
}

variable "jwt_access_ttl" {
  type    = string
  default = "1h"
}

variable "jwt_refresh_ttl" {
  type    = string
  default = "30d"
}

variable "internal_secret" {
  description = "Shared secret for MS2 -> MS1 internal callbacks"
  type        = string
  sensitive   = true
}

variable "smtp_host" {
  type    = string
  default = "smtp.mailtrap.io"
}

variable "smtp_port" {
  type    = number
  default = 2525
}

variable "smtp_user" {
  type      = string
  sensitive = true
}

variable "smtp_pass" {
  type      = string
  sensitive = true
}

variable "smtp_from" {
  type    = string
  default = "no-reply@resumeproof.online"
}

variable "admin_email" {
  description = "Used by `node scripts/seedAdmin.js` inside the MS1 container"
  type        = string
  default     = "admin@example.com"
}

variable "admin_password" {
  type      = string
  sensitive = true
}

# ---------------------------------------------------------------------------
# Observability
# ---------------------------------------------------------------------------

variable "enable_monitoring" {
  description = "Run the OpenTelemetry Collector, Prometheus, Jaeger and Grafana, and turn on MS1 telemetry"
  type        = bool
  default     = true
}

variable "grafana_admin_password" {
  description = "Password for the Grafana 'admin' user"
  type        = string
  sensitive   = true
}

variable "grafana_host_port" {
  type    = number
  default = 3030
}

variable "prometheus_host_port" {
  type    = number
  default = 9090
}

variable "jaeger_host_port" {
  type    = number
  default = 16686
}

# ---------------------------------------------------------------------------
# MS2 settings
# ---------------------------------------------------------------------------

variable "groq_api_key" {
  type      = string
  sensitive = true
}

variable "github_token" {
  type      = string
  sensitive = true
}
