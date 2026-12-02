variable "docker_host" {
  description = "Docker daemon address. Default is the local Unix socket (Docker Desktop on macOS / Docker on Linux)."
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "app_port" {
  description = "Host port the food-truck web app is published on."
  type        = number
  default     = 5000
}

variable "db_user" {
  description = "Postgres user for the food-truck database."
  type        = string
  default     = "foodtruck"
}

variable "db_password" {
  description = "Postgres password. Override with -var or TF_VAR_db_password; this is a class project, not production."
  type        = string
  default     = "foodtruck"
  sensitive   = true
}

variable "db_name" {
  description = "Postgres database name."
  type        = string
  default     = "foodtrucks"
}
