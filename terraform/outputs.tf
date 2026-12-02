output "app_url" {
  description = "Open this in a browser to see the Food Truck Tracker."
  value       = "http://localhost:${var.app_port}"
}

output "health_url" {
  description = "Health check endpoint (should return {\"status\": \"ok\", \"db\": \"ok\"})."
  value       = "http://localhost:${var.app_port}/health"
}

output "api_url" {
  description = "JSON API listing all food trucks."
  value       = "http://localhost:${var.app_port}/api/trucks"
}

output "network_name" {
  description = "User-defined Docker network shared by the app and database containers."
  value       = docker_network.foodtruck_net.name
}

output "volume_name" {
  description = "Named Docker volume holding the Postgres data."
  value       = docker_volume.pgdata.name
}

output "containers" {
  description = "The two containers Terraform created."
  value       = [docker_container.app.name, docker_container.db.name]
}
