# Verification evidence — Food Truck Tracker (Option 6)

Run on 2026-12-02, macOS (arm64), Terraform v1.17.2, Docker Desktop
(Engine 29.10.1). Full terminal output for each step is in [`evidence/`](evidence/).

| # | Step | Result | Output |
|---|---|---|---|
| 1 | `terraform version`, `docker version`, `docker ps` | Both tools working | [01](evidence/01_environment.txt) |
| 2 | `terraform init` / `fmt` / `validate` / `plan` | Valid; `Plan: 6 to add, 0 to change, 0 to destroy` | [02](evidence/02_init_fmt_validate_plan.txt) |
| 3 | `terraform apply` | `Apply complete! Resources: 6 added` | [03](evidence/03_apply.txt) |
| 4 | `docker ps --filter network=foodtruck-net`, `docker network inspect foodtruck-net` | Both containers `Up (healthy)`, both attached to `foodtruck-net` | [04](evidence/04_docker_ps_network_volume.txt) |
| 5 | Communication by container name | `foodtruck-app` resolves `foodtruck-db` and queries Postgres; `/health` → `{"db":"ok"}` | [05](evidence/05_container_communication.txt) |
| 6 | `./test.sh` | `All 10 checks passed.` exit code 0 | [06](evidence/06_test_sh.txt) |
| 7 | Named volume persistence | Toggled truck 3 to open, `docker rm -f foodtruck-db`, `terraform apply` recreated it — truck 3 still open | [07](evidence/07_volume_persistence.txt) |
| 8 | Second `terraform plan` | `No changes. Your infrastructure matches the configuration.` | [08](evidence/08_second_plan.txt) |
| 9 | `terraform destroy` | `Destroy complete! Resources: 6 destroyed.`; no containers, network or volume left | [09](evidence/09_destroy.txt) |

Key excerpts:

```
$ docker exec foodtruck-app python -c "import socket; print(socket.gethostbyname('foodtruck-db'))"
172.19.0.2
$ docker exec foodtruck-app python -c "...SELECT name, status FROM food_trucks..."
[('Taco Bus', 'open'), ('The Rolling Pin', 'open'), ('Saigon Scooter', 'closed'), ('Sweet Streets', 'open')]
$ curl http://localhost:5000/health
{"db":"ok","status":"ok"}

$ terraform plan
No changes. Your infrastructure matches the configuration.

$ terraform destroy
Destroy complete! Resources: 6 destroyed.
```

`docker ps` is filtered to `foodtruck-net` because other, unrelated
containers run on the same Docker host; the filter shows exactly the two
containers this project manages.
