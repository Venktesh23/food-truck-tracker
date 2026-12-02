# ---------------------------------------------------------------------------
# Food Truck Tracker — Terraform manages ALL Docker resources:
#   * images:    postgres:16-alpine + the app image built from app/Dockerfile
#   * network:   one user-defined bridge network, shared by both containers
#   * volume:    a named Docker volume for Postgres data (survives restarts)
#   * containers: db (Postgres) + app (Flask), app on the same network as db
# ---------------------------------------------------------------------------

# --- Images ---------------------------------------------------------------
resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = false
}

resource "docker_image" "app" {
  name = "food-truck-tracker:latest"

  # Rebuild the image whenever the app source changes; without this,
  # `terraform apply` would keep running the old image after code edits.
  triggers = {
    app_source_sha1 = sha1(join("", [
      for f in sort(setunion(
        fileset("${path.module}/../app", "{Dockerfile,requirements.txt,*.py}"),
        fileset("${path.module}/../app", "templates/*.html"),
      )) :
      filesha1("${path.module}/../app/${f}")
    ]))
  }

  build {
    context    = "${path.module}/../app"
    dockerfile = "Dockerfile"
    tag        = ["food-truck-tracker:latest"]
  }
}

# --- Network: one user-defined network for both containers ----------------
resource "docker_network" "foodtruck_net" {
  name   = "foodtruck-net"
  driver = "bridge"
}

# --- Volume: named volume for the database --------------------------------
resource "docker_volume" "pgdata" {
  name = "foodtruck-pgdata"
}

# --- Database container ----------------------------------------------------
resource "docker_container" "db" {
  name  = "foodtruck-db"
  image = docker_image.postgres.image_id

  env = [
    "POSTGRES_USER=${var.db_user}",
    "POSTGRES_PASSWORD=${var.db_password}",
    "POSTGRES_DB=${var.db_name}",
  ]

  networks_advanced {
    name = docker_network.foodtruck_net.name
  }

  volumes {
    volume_name    = docker_volume.pgdata.name
    container_path = "/var/lib/postgresql/data"
  }

  # Seed schema + trucks on first start (also done by the app on startup).
  mounts {
    source    = abspath("${path.module}/../db/init.sql")
    target    = "/docker-entrypoint-initdb.d/init.sql"
    type      = "bind"
    read_only = true
  }

  # -h forces a TCP check: during first-boot init Postgres only listens on
  # its Unix socket, so a socket check would report "ready" too early.
  healthcheck {
    test         = ["CMD-SHELL", "pg_isready -h localhost -U ${var.db_user} -d ${var.db_name}"]
    interval     = "5s"
    timeout      = "5s"
    retries      = 10
    start_period = "10s"
  }

  # Block until the healthcheck passes so the app never starts before the DB.
  wait         = true
  wait_timeout = 120
}

# --- App container ---------------------------------------------------------
resource "docker_container" "app" {
  name  = "foodtruck-app"
  image = docker_image.app.image_id

  env = [
    "DATABASE_URL=postgres://${var.db_user}:${var.db_password}@foodtruck-db:5432/${var.db_name}",
  ]

  networks_advanced {
    name = docker_network.foodtruck_net.name
  }

  ports {
    internal = 5000
    external = var.app_port
  }

  # Created only after the db container is healthy (see wait = true above).
  depends_on = [docker_container.db]

  healthcheck {
    test         = ["CMD-SHELL", "python -c \"import urllib.request; urllib.request.urlopen('http://localhost:5000/health')\""]
    interval     = "5s"
    timeout      = "5s"
    retries      = 10
    start_period = "10s"
  }
}
