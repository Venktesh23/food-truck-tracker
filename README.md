# Food Truck Tracker — Terraform & Docker

**Selected option:** Option 6 — Design Your Own Use Case of Interest

A Flask web app + Postgres database that tracks food trucks around
Tampa / USF: list trucks, add a truck, toggle a truck open/closed, and
filter by status or cuisine. All Docker resources are created and
managed by Terraform.

## Industry application

Food-truck operators and event organisers need one live list of where
trucks are and whether they are open right now. This app provides that
list, backed by a database whose data survives container restarts.
The capability beyond the lecture examples is live open/closed status
tracking with filtering, verified by an automated test (`test.sh`).

| Piece | Details |
|---|---|
| Containers | `foodtruck-app` (Flask API + web page) and `foodtruck-db` (Postgres 16) |
| Network | User-defined bridge network `foodtruck-net`; the app reaches the DB at `foodtruck-db:5432` |
| Storage | Named volume `foodtruck-pgdata` for Postgres data; `db/init.sql` bind-mounted to seed the schema |
| Test | `test.sh` — health, list, filter, input validation, add, toggle, delete |

## Deploy, test, destroy

Requires Terraform and Docker (e.g. Docker Desktop).

```bash
# Environment check
terraform version
docker version
docker ps

# Deploy
cd terraform
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply

# Inspect
docker ps
docker network inspect foodtruck-net

# Container-to-container communication by name
docker exec foodtruck-app python -c "import socket; print(socket.gethostbyname('foodtruck-db'))"
curl http://localhost:5000/health          # {"db":"ok","status":"ok"}

# Feature test
cd .. && ./test.sh; echo "exit code: $?"   # expect exit code 0
cd terraform

# Persistence: data in the named volume survives a DB container rebuild
curl -X POST http://localhost:5000/api/trucks/3/toggle
docker rm -f foodtruck-db
terraform apply
curl http://localhost:5000/api/trucks/3    # status unchanged

# Lifecycle
terraform plan      # expect: No changes
terraform destroy
```
