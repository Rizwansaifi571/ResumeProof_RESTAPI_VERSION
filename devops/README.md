# ResumeProof — DevOps

Infrastructure-as-code for running the ResumeProof core stack outside of local `npm run dev`.

| Service | Image | Port | Role |
|---|---|---|---|
| **MS1** | `resumeproof/ms1` (built from `ms1/`) | 7002 | Public REST API / orchestrator, Prisma, BullMQ producer |
| **MS2** | `resumeproof/ms2` (built from `ms2/`) | 3002 | Verification worker, consumes `verification-queue` |
| **Docs Portal** | `resumeproof/docs-portal` (built from `docs-portal/`) | 3000 | Marketing site + client dashboard |
| **PostgreSQL** | `postgres:16-alpine` | 5432 | Clients, keys, transactions, results, audit logs |
| **Redis** | `redis:7-alpine` | 6379 | BullMQ broker between MS1 and MS2 |

The hiring portal and demo portal are standalone demos and are not part of this stack.

```
devops/
├── terraform/    # Docker provider: builds images + runs the full stack locally
├── kubernetes/   # Kustomize manifests for minikube / Docker Desktop / kind
└── ansible/      # Post-deploy health verification for either target
```

---

## 1. Terraform (Docker)

Builds the three images from source and runs everything on a private `resumeproof-network`. Postgres and Redis use named volumes, so data survives `terraform apply` re-runs. Images rebuild only when their source files change.

```bash
cd devops/terraform
cp terraform.tfvars.example terraform.tfvars   # fill in secrets
# Windows: set docker_host = "npipe:////./pipe/docker_engine" in terraform.tfvars

terraform init
terraform apply

# first run only: create the admin account
docker exec resumeproof-ms1 node scripts/seedAdmin.js
```

| URL | |
|---|---|
| http://localhost:7002/health | MS1 |
| http://localhost:3002/health | MS2 |
| http://localhost:3000 | Docs Portal |

Notes
- **Stop the root dev Redis first** (`docker compose down` in the repo root). `docker-compose.yml` names its container `resumeproof-redis`, the same name Terraform uses, so `apply` fails with "container name already in use" while it runs. Alternatively, set `name_prefix` to something else.
- MS1 runs `prisma migrate deploy` on every start, so the schema is always current.
- Postgres and Redis are not published to the host by default. Set `expose_data_ports = true` to bind them on `127.0.0.1` for `psql`, Prisma Studio, or `redis-cli`.
- `NEXT_PUBLIC_API_URL` is compiled into the Docs Portal bundle. Change `api_public_url` and re-apply to rebuild it.
- Tear down with `terraform destroy`. Named volumes are removed too.

---

## 2. Kubernetes

```bash
# 1. Build images into the cluster's Docker daemon
#    (minikube: run `eval $(minikube docker-env)` first; kind: `kind load docker-image ...`)
docker build -t resumeproof/ms1:latest ms1
docker build -t resumeproof/ms2:latest ms2
docker build -t resumeproof/docs-portal:k8s \
  --build-arg NEXT_PUBLIC_API_URL=http://localhost:30702 docs-portal

# 2. Secrets
cp devops/kubernetes/secrets.env.example devops/kubernetes/secrets.env   # fill in

# 3. Deploy
kubectl apply -k devops/kubernetes
kubectl -n resumeproof get pods

# 4. Seed admin (first run)
kubectl -n resumeproof exec deploy/ms1 -- node scripts/seedAdmin.js
```

| Resource | Exposure |
|---|---|
| `ms1` | NodePort **30702** |
| `docs-portal` | NodePort **30300** |
| `ms2`, `redis` | ClusterIP |
| `postgres` | Headless + StatefulSet with 1Gi PVC |

On minikube, replace `localhost` with `$(minikube ip)` in the build arg and in `DOCS_PORTAL_URL` (`configmap.yaml`).

Config lives in `configmap.yaml`, and secrets come from `secrets.env` through Kustomize's `secretGenerator`. `DATABASE_URL` is assembled inside each pod from `POSTGRES_USER`, `POSTGRES_PASSWORD`, and `POSTGRES_DB`, so keep the password URL-safe.

Remove everything with `kubectl delete -k devops/kubernetes` (the Postgres PVC must be deleted separately).

---

## 3. Ansible (verification)

Checks that containers or pods are up, Postgres and Redis respond, the verification-queue depth is readable, and MS1, MS2, and the Docs Portal health endpoints return OK.

```bash
cd devops/ansible
ansible-playbook -i inventory.ini playbook.yml                              # Terraform/Docker stack
ansible-playbook -i inventory.ini playbook.yml -e deploy_target=kubernetes  # Kubernetes stack
```

Ansible does not run natively on Windows. Use WSL.

---

## Secrets checklist

| Key | Used by |
|---|---|
| `POSTGRES_PASSWORD` | Postgres, MS1, MS2 |
| `JWT_SECRET` | MS1 dashboard auth |
| `INTERNAL_SECRET` | MS1 ⇄ MS2 internal callbacks (must match) |
| `SMTP_USER` / `SMTP_PASS` | MS1 email |
| `ADMIN_PASSWORD` | `scripts/seedAdmin.js` |
| `GROQ_API_KEY` | MS2 AI analysis |
| `GITHUB_TOKEN` | MS2 GitHub analysis |

`terraform.tfvars`, `secrets.env`, and `*.tfstate` are gitignored. Never commit them.
