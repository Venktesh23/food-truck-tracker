# Food Truck Tracker — Terraform & Docker IaC Applied Practice

**Course:** CIS4930.013F26, Fall 26 — USF Learn assignment 21138229
**Due:** Sun Dec 6, 2026 at 11:59pm (ungraded practice assignment)
**Selected option:** Option 6 — Design Your Own Use Case of Interest

A small web application that tracks food trucks around Tampa / USF:
list trucks, filter by what's open, add a truck, and flip a truck
open/closed. Built with Flask + Postgres, and **all** Docker
resources are created and managed by Terraform.

## Why this is useful in industry

Food-truck operators and event organisers need one live list of
where trucks are, what they serve, and whether they are open right
now — otherwise customers drive to a truck that has moved or closed.
This app is that list, backed by a real database so the data
survives a container restart. The extra capability beyond the
lecture examples is the live open/closed status: trucks can be
toggled open/closed and filtered by status, cuisine and location,
with a working automated test (`test.sh`) proving it.

## What it is

| Piece | Technology |
|---|---|
| Web app | Python Flask (`app/app.py`), HTML page + JSON API |
| Database | Postgres 16 (`db/init.sql` seeds 4 trucks) |
| Containers | 2 — `foodtruck-app` and `foodtruck-db` |
| Network | 1 user-defined bridge network, `foodtruck-net` |
| Storage | 1 named Docker volume, `foodtruck-pgdata`, for Postgres data |
| IaC | Terraform, `kreuzwerker/docker` provider (`terraform/`) |
| Test | `test.sh` — health, list, filter, add, toggle, delete |

Seed trucks: Taco Bus (Mexican, USF Marshall Student Center),
The Rolling Pin (American, Fowler Ave), Saigon Scooter (Vietnamese,
Tampa Riverwalk), Sweet Streets (Desserts, Ybor City).

## Project layout

```
app/                  Flask app, Dockerfile, requirements.txt
  app.py              routes: /, /health, /api/trucks (+ POST, toggle, DELETE)
  templates/index.html
db/init.sql           Postgres schema + seed data
terraform/
  main.tf             provider + Terraform version
  variables.tf        docker_host, app_port, db user/password/name
  resources.tf        images, network, volume, db + app containers
  outputs.tf          app_url, health_url, api_url, network, volume
test.sh               automated test of the running app
verification/
  VERIFICATION.md     summary of the verified run
  evidence/           full terminal output of every step
```

## Deploy, test, destroy

On a machine with Docker — e.g. a Mac with Docker Desktop.
With Colima instead of Docker Desktop, first point Terraform at its socket:
`export TF_VAR_docker_host=unix://$HOME/.colima/default/docker.sock`

```bash
# 1. Environment check
terraform version
docker version
docker ps

# 2. Deploy
cd terraform
terraform init
terraform fmt
terraform validate
terraform plan      # 6 to add: 2 images, 1 network, 1 volume, 2 containers
terraform apply     # answer yes

# 3. Inspect
docker ps
docker network inspect foodtruck-net      # both containers listed
docker volume inspect foodtruck-pgdata

# 4. Container-to-container communication by name (no IPs)
docker exec foodtruck-app python -c "import socket; print(socket.gethostbyname('foodtruck-db'))"
docker exec foodtruck-app python -c "import psycopg2, os; c = psycopg2.connect(os.environ['DATABASE_URL']); cur = c.cursor(); cur.execute('SELECT name, status FROM food_trucks'); print(cur.fetchall())"
curl http://localhost:5000/health         # {"db":"ok","status":"ok"} = app reached foodtruck-db:5432

# 5. Feature test
curl http://localhost:5000/api/trucks
cd .. && ./test.sh && echo "exit code: $?"   # 9 checks, exit 0
cd terraform

# 6. Persistence: data in the named volume survives a DB container rebuild
curl -X POST http://localhost:5000/api/trucks/3/toggle   # Saigon Scooter -> open
docker rm -f foodtruck-db
terraform apply                                          # recreates foodtruck-db
curl http://localhost:5000/api/trucks/3                  # still "open"

# 7. Lifecycle
terraform plan      # second plan: "No changes."
terraform destroy   # collect evidence first, then destroy
```

## API

- `GET /` — HTML page with all trucks and an add-truck form
- `GET /health` — `{"status": "ok", "db": "ok"}`
- `GET /api/trucks` — list all trucks (`?status=open`, `?cuisine=Mexican`)
- `GET /api/trucks/<id>` — one truck
- `POST /api/trucks` — add a truck (JSON: name, cuisine, location, status, menu_item, hours)
- `POST /api/trucks/<id>/toggle` — flip open ↔ closed
- `DELETE /api/trucks/<id>` — remove a truck

Example:

```bash
curl -X POST http://localhost:5000/api/trucks \
  -H 'Content-Type: application/json' \
  -d '{"name":"Arepa Express","cuisine":"Venezuelan","location":"USF Juniper-Poplar Hall","status":"open","menu_item":"Arepa Reina Pepiada","hours":"Mon-Fri 10am-3pm"}'
```

## How the seven requirements are covered

1. **Environment setup** — Terraform and Docker installed and
   verified with `terraform version`, `docker version`, `docker ps`.
2. **Git and GitHub** — this repo, with at least two meaningful
   commits showing incremental progress.
3. **Terraform infrastructure** — Terraform with the Docker provider
   provisions exactly two containers and one user-defined network
   (`docker_network`); both containers are managed by Terraform.
4. **Container networking** — both containers share `foodtruck-net`;
   the app reaches the database at `foodtruck-db:5432`, proven by
   `/health` returning `{"db": "ok"}` and by the app reading trucks
   from Postgres.
5. **Storage mount** — Postgres data lives in the named volume
   `foodtruck-pgdata`, mounted at `/var/lib/postgresql/data`, so
   truck data survives a container recreate. `db/init.sql` is also
   bind-mounted read-only to seed the schema.
6. **Terraform lifecycle** — `init`, `fmt`, `validate`, `plan`,
   `apply`; a second `plan` reports no changes; `destroy` after
   collecting evidence. See `verification/VERIFICATION.md`.
7. **Industry functionality** — live open/closed tracking and
   filtering for food trucks, beyond the lecture examples, proven
   by `test.sh`.

Rubric: Terraform/lifecycle 30%, networking 25%, named volume 15%,
Git/GitHub + README 10%, functionality + verification 20%.

## Verification evidence

See `verification/` for terminal output of the deploy, connectivity
tests, the second `terraform plan` (no changes) and `terraform destroy`.
