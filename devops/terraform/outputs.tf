output "ms1_api_url" {
  description = "MS1 public API"
  value       = "http://localhost:${var.ms1_host_port}"
}

output "ms1_health_url" {
  value = "http://localhost:${var.ms1_host_port}/health"
}

output "ms2_health_url" {
  value = "http://localhost:${var.ms2_host_port}/health"
}

output "docs_portal_url" {
  value = "http://localhost:${var.docs_portal_host_port}"
}

output "grafana_url" {
  value = var.enable_monitoring ? "http://localhost:${var.grafana_host_port}" : null
}

output "prometheus_url" {
  value = var.enable_monitoring ? "http://localhost:${var.prometheus_host_port}" : null
}

output "jaeger_url" {
  value = var.enable_monitoring ? "http://localhost:${var.jaeger_host_port}" : null
}

output "network_name" {
  value = docker_network.resumeproof.name
}

output "seed_admin_command" {
  description = "Run once after the first apply to create the admin account"
  value       = "docker exec ${docker_container.ms1.name} node scripts/seedAdmin.js"
}
