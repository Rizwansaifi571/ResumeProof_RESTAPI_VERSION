<div align="center">

<img src="assets/hero.svg" alt="ResumeProof DevOps: infrastructure as code for the ResumeProof stack" width="100%"/>

<br/>

<a href="#deploy-with-terraform"><img src="https://img.shields.io/badge/Terraform-%E2%89%A5%201.5-7B42BC?style=for-the-badge&logo=terraform&logoColor=white" alt="Terraform"/></a>
<a href="#deploy-to-kubernetes"><img src="https://img.shields.io/badge/Kubernetes-Kustomize-326CE5?style=for-the-badge&logo=kubernetes&logoColor=white" alt="Kubernetes"/></a>
<a href="#verify-with-ansible"><img src="https://img.shields.io/badge/Ansible-Verification-EE0000?style=for-the-badge&logo=ansible&logoColor=white" alt="Ansible"/></a>
<img src="https://img.shields.io/badge/Docker-Multi--stage-2496ED?style=for-the-badge&logo=docker&logoColor=white" alt="Docker"/>
<br/>
<img src="https://img.shields.io/badge/PostgreSQL-16-4169E1?style=flat-square&logo=postgresql&logoColor=white" alt="PostgreSQL 16"/>
<img src="https://img.shields.io/badge/Redis-7%20%C2%B7%20BullMQ-DC382D?style=flat-square&logo=redis&logoColor=white" alt="Redis 7"/>
<img src="https://img.shields.io/badge/Node.js-20-339933?style=flat-square&logo=nodedotjs&logoColor=white" alt="Node.js 20"/>
<img src="https://img.shields.io/badge/Python-3.12-3776AB?style=flat-square&logo=python&logoColor=white" alt="Python 3.12"/>
<img src="https://img.shields.io/badge/Next.js-15-000000?style=flat-square&logo=nextdotjs&logoColor=white" alt="Next.js 15"/>
<a href="#verification-status"><img src="https://img.shields.io/badge/status-verified%20end--to--end-34D399?style=flat-square" alt="Verified end to end"/></a>

<br/><br/>

**[Architecture](#architecture)** &nbsp;·&nbsp;
**[Request lifecycle](#request-lifecycle)** &nbsp;·&nbsp;
**[Terraform](#deploy-with-terraform)** &nbsp;·&nbsp;
**[Kubernetes](#deploy-to-kubernetes)** &nbsp;·&nbsp;
**[Blue-green](#blue-green-releases)** &nbsp;·&nbsp;
**[Monitoring](#monitoring-and-alerting)** &nbsp;·&nbsp;
**[CI/CD](#cicd-pipeline)** &nbsp;·&nbsp;
**[Ansible](#verify-with-ansible)** &nbsp;·&nbsp;
**[Results](#verification-status)** &nbsp;·&nbsp;
**[Reference](#reference)**

</div>

<br/>

## At a glance

<table>
<tr>
<td width="20%" align="center"><h3>5</h3><sub>services in the stack</sub></td>
<td width="20%" align="center"><h3>21</h3><sub>Terraform resources</sub></td>
<td width="20%" align="center"><h3>3</h3><sub>deployment tools</sub></td>
<td width="20%" align="center"><h3>1</h3><sub>command to deploy</sub></td>
<td width="20%" align="center"><h3>~1 s</h3><sub>graceful shutdown</sub></td>
</tr>
</table>

| Service | Image | Port | Role |
|:--|:--|:--:|:--|
| 🟣 **MS1** | `resumeproof/ms1` · built from `ms1/` | `7002` | Public REST API and orchestrator: Prisma, BullMQ producer |
| 🔵 **MS2** | `resumeproof/ms2` · built from `ms2/` | `3002` | Verification worker that consumes `verification-queue` |
| 🟢 **Docs Portal** | `resumeproof/docs-portal` · built from `docs-portal/` | `3000` | Marketing site and client dashboard |
| 🔷 **PostgreSQL** | `postgres:16-alpine` | `5432` | Clients, keys, transactions, results, audit logs |
| 🔴 **Redis** | `redis:7-alpine` | `6379` | BullMQ broker between MS1 and MS2 |

> [!NOTE]
> The hiring portal and the demo portal are standalone demos, so they aren't part of this stack.

```text
devops/
├── terraform/    Docker provider: builds the images and runs the full stack locally
├── kubernetes/   Kustomize manifests for Docker Desktop, minikube or kind
├── ansible/      Post-deploy health verification for either target
└── assets/       Animated SVGs used in this README
```

<br/>

## Architecture

<img src="assets/architecture.svg" alt="Runtime architecture: client to MS1, Redis queue, MS2 worker, PostgreSQL and external APIs" width="100%"/>

<details>
<summary><b>What each numbered step means</b></summary>
<br/>

| Step | From → To | What happens |
|:--:|:--|:--|
| ① | Client → MS1 | `POST /v1/verify` with an `x-api-key` header, the resume PDF and a `githubUrl` |
| ② | MS1 → Redis | The job is pushed onto the BullMQ `verification-queue` |
| ③ | Redis → MS2 | The MS2 worker consumes the job (concurrency 1) |
| ④ | MS2 → GitHub / Groq | Resume claims are extracted and repository evidence is analyzed |
| ⑤ | MS2 → PostgreSQL | The result and the job and transaction status are written |
| ⑥ | MS2 → MS1 | `POST /internal/result`, authenticated with the shared `INTERNAL_SECRET` |

</details>

<br/>

## Request lifecycle

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","actorBkg":"#1E1B4B","actorBorder":"#A78BFA","actorTextColor":"#F8FAFC","actorLineColor":"#8B5CF6","signalColor":"#8B5CF6","signalTextColor":"#8B5CF6","labelBoxBkgColor":"#0E7490","labelBoxBorderColor":"#22D3EE","labelTextColor":"#FFFFFF","loopTextColor":"#0891B2","noteBkgColor":"#FEF3C7","noteBorderColor":"#F59E0B","noteTextColor":"#78350F","activationBkgColor":"#22D3EE","activationBorderColor":"#0891B2","sequenceNumberColor":"#FFFFFF"}}}%%
sequenceDiagram
    autonumber
    participant C as API Client
    participant M1 as MS1 Gateway
    participant R as Redis · BullMQ
    participant M2 as MS2 Worker
    participant X as GitHub + Groq
    participant DB as PostgreSQL

    rect rgba(167, 139, 250, 0.12)
    C->>+M1: POST /v1/verify (x-api-key, resume.pdf, githubUrl)
    M1->>M1: bcrypt key match · quota · PDF magic bytes
    M1->>DB: store transaction
    M1->>R: enqueue job on verification-queue
    M1-->>-C: { transactionId, trackingId, status: "queued" }
    end

    rect rgba(34, 211, 238, 0.12)
    R->>+M2: worker picks up job
    M2->>DB: status → processing
    M2->>X: extract claims · analyze repos
    X-->>M2: evidence
    M2->>DB: write result · status → completed / failed
    M2->>-M1: POST /internal/result (INTERNAL_SECRET)
    end

    rect rgba(52, 211, 153, 0.12)
    C->>+M1: GET /v1/verify/:trackingId
    M1-->>-C: result · confidence score · flags
    end
    Note over C,DB: The submit → queue → worker → callback path was verified against the Terraform stack.
```

<br/>

## Deployment targets

<img src="assets/targets.svg" alt="Deployment targets: Terraform, Kubernetes and Ansible" width="100%"/>

<br/>

## Deploy with Terraform

Terraform builds the three images from source and runs everything on a private `resumeproof-network`. Postgres and Redis keep their data in named volumes, so it survives re-applies. An image is rebuilt only when its source files change.

```bash
cd devops/terraform
cp terraform.tfvars.example terraform.tfvars   # fill in secrets
# Windows: set docker_host = "npipe:////./pipe/docker_engine" in terraform.tfvars

terraform init
terraform apply

# first run only: create the admin account
docker exec resumeproof-ms1 node scripts/seedAdmin.js
```

<img src="assets/lifecycle.svg" alt="Boot sequence: Postgres, Redis, migrations, MS1, MS2, Docs Portal" width="100%"/>

<table>
<tr>
<td width="50%" valign="top">

**Resource graph**

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#8B5CF6","clusterBkg":"#8B5CF615","clusterBorder":"#8B5CF6","titleColor":"#8B5CF6"}}}%%
flowchart TB
    subgraph found["Foundation · resumeproof-network"]
        VPG[("postgres-data")]
        VRD[("redis-data")]
    end
    subgraph data["Data · wait = true"]
        PG["postgres:16<br/>pg_isready"]
        RD["redis:7 · AOF<br/>redis-cli ping"]
    end
    subgraph apps["Apps · built from source"]
        M1["MS1 :7002<br/>migrate → serve"]
        M2["MS2 :3002<br/>BullMQ worker"]
        DP["Docs :3000<br/>next start"]
    end
    VPG --> PG
    VRD --> RD
    PG == healthy ==> M1
    RD == healthy ==> M1
    M1 --> M2
    M1 --> DP

    classDef vol fill:#1E293B,stroke:#64748B,color:#E2E8F0
    classDef db fill:#172554,stroke:#60A5FA,color:#F8FAFC
    classDef q fill:#450A0A,stroke:#F87171,color:#F8FAFC
    classDef ms1 fill:#2E1065,stroke:#A78BFA,color:#F8FAFC
    classDef ms2 fill:#083344,stroke:#22D3EE,color:#F8FAFC
    classDef web fill:#052E16,stroke:#34D399,color:#F8FAFC
    class VPG,VRD vol
    class PG db
    class RD q
    class M1 ms1
    class M2 ms2
    class DP web
```

</td>
<td width="50%" valign="top">

**What gets created**

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","pieOpacity":"1","pie1":"#7C3AED","pie2":"#0891B2","pie3":"#059669","pie4":"#E11D48","pieStrokeColor":"#0B1124","pieStrokeWidth":"2px","pieOuterStrokeWidth":"0px","pieTitleTextColor":"#8B5CF6","pieSectionTextColor":"#FFFFFF","pieLegendTextColor":"#8B5CF6"}}}%%
pie showData
    title 21 Terraform resources
    "Containers" : 9
    "Images" : 9
    "Volumes" : 2
    "Network" : 1
```

</td>
</tr>
</table>

| URL | Service |
|:--|:--|
| <http://localhost:7002/health> | MS1 |
| <http://localhost:3002/health> | MS2 |
| <http://localhost:3000> | Docs Portal |

> [!IMPORTANT]
> **Stop the root dev Redis first** by running `docker compose down` in the repo root. `docker-compose.yml` names its container `resumeproof-redis`, the same name Terraform uses, so `apply` fails with *"container name already in use"* while it's running. You can also set `name_prefix` to something else.

> [!TIP]
> - MS1 runs `prisma migrate deploy` on every start, so the schema is always current.
> - Postgres and Redis aren't published to the host by default. Set `expose_data_ports = true` to bind them on `127.0.0.1` for `psql`, Prisma Studio or `redis-cli`.
> - `NEXT_PUBLIC_API_URL` is compiled into the Docs Portal bundle. Change `api_public_url` and re-apply to rebuild it.
> - `terraform destroy` tears everything down, **including the named volumes**.

<br/>

## Deploy to Kubernetes

```bash
# 1. Build images into the cluster's Docker daemon
#    minikube: eval $(minikube docker-env)  ·  kind: kind load docker-image ...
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
kubectl -n resumeproof exec deploy/ms1-blue -- node scripts/seedAdmin.js
```

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#3B82F6","clusterBkg":"#3B82F612","clusterBorder":"#3B82F6","titleColor":"#3B82F6"}}}%%
flowchart TB
    U(["Browser / API client"])
    subgraph ns["namespace: resumeproof"]
        direction TB
        subgraph np["NodePort services"]
            direction LR
            SD["svc/docs-portal<br/>:30300"]
            S1["svc/ms1<br/>:30702"]
        end
        subgraph apps["Deployments"]
            direction LR
            DD["docs-portal<br/>next start"]
            D1["ms1<br/>init: wait for postgres + redis"]
            D2["ms2<br/>init: wait for postgres + redis"]
        end
        subgraph data["Data · persistent"]
            direction LR
            PG["svc/postgres · headless<br/>sts/postgres · PVC 1Gi"]
            RD["svc/redis<br/>deploy/redis · PVC 256Mi"]
        end
        CFG{{"ConfigMap + Secret<br/>secretGenerator"}}
    end
    U --> SD & S1
    SD --> DD
    S1 --> D1
    D1 --> PG & RD
    D2 --> PG & RD
    CFG -.-> D1 & D2

    classDef edge fill:#172554,stroke:#60A5FA,color:#F8FAFC
    classDef ms1 fill:#2E1065,stroke:#A78BFA,color:#F8FAFC
    classDef ms2 fill:#083344,stroke:#22D3EE,color:#F8FAFC
    classDef web fill:#052E16,stroke:#34D399,color:#F8FAFC
    classDef data fill:#1E293B,stroke:#94A3B8,color:#F8FAFC
    classDef cfg fill:#422006,stroke:#FBBF24,color:#FEF3C7
    class S1,SD edge
    class D1 ms1
    class D2 ms2
    class DD web
    class PG,RD data
    class CFG cfg
```

| Resource | Exposure | Probes |
|:--|:--|:--|
| `ms1` | NodePort **30702** | startup · readiness · liveness on `/health` |
| `docs-portal` | NodePort **30300** | readiness · liveness on `/` |
| `ms2` | ClusterIP | readiness · liveness on `/health` |
| `redis` | ClusterIP · PVC 256Mi | `redis-cli ping` |
| `postgres` | Headless · StatefulSet · PVC 1Gi | `pg_isready` |

> [!NOTE]
> On minikube, replace `localhost` with `$(minikube ip)` in the build arg and in `DOCS_PORTAL_URL` (`configmap.yaml`). `DATABASE_URL` is assembled inside each pod from `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB`, so **keep the password URL-safe**. Remove everything with `kubectl delete -k devops/kubernetes`. The Postgres PVC has to be deleted separately.

<br/>

## Blue-green releases

MS1 runs as two identical Deployments, `ms1-blue` (live) and `ms1-green` (idle, 0 replicas). The `ms1` Service sends all traffic to whichever one its `track` selector names. [`blue-green.sh`](kubernetes/blue-green.sh) releases a new image without downtime:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#3B82F6"}}}%%
flowchart LR
    A["deploy image to<br/>idle track"] --> B["rollout status<br/>readiness probes"]
    B --> C{"in-pod smoke test<br/>GET /health = ok?"}
    C -- yes --> D["patch Service selector<br/>→ new track"]
    C -- no --> E["scale idle to 0<br/>traffic never moved"]
    D --> F["old track stays warm<br/>blue-green.sh rollback"]

    classDef step fill:#172554,stroke:#60A5FA,color:#F8FAFC
    classDef ok fill:#052E16,stroke:#34D399,color:#DCFCE7
    classDef bad fill:#4C0519,stroke:#FB7185,color:#FFE4E6
    class A,B,C step
    class D,F ok
    class E bad
```

```bash
devops/kubernetes/blue-green.sh status
devops/kubernetes/blue-green.sh deploy ghcr.io/<owner>/resumeproof-ms1:sha-<commit>
devops/kubernetes/blue-green.sh rollback     # instant: previous track is still running
devops/kubernetes/blue-green.sh retire       # scale the old track to 0 once you trust the release
```

> [!WARNING]
> After a switch, re-running `kubectl apply -k devops/kubernetes` resets the Service to `track: blue` and the images to `:latest`. Update `ms1-service.yaml` to the live track first, or release only through `blue-green.sh`.

<br/>

## Monitoring and alerting

With `enable_monitoring = true` (the default), Terraform also runs a full observability stack, and MS1's existing OpenTelemetry instrumentation is switched on automatically.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#F59E0B"}}}%%
flowchart LR
    M1["MS1<br/>OpenTelemetry SDK"] -- "OTLP/HTTP :4318" --> C["OTel Collector"]
    C -- "metrics :8889" --> P["Prometheus<br/>5 alert rules"]
    C -- "traces OTLP" --> J["Jaeger"]
    P --> G["Grafana<br/>8-panel dashboard"]
    J --> G

    classDef app fill:#2E1065,stroke:#A78BFA,color:#F8FAFC
    classDef obs fill:#422006,stroke:#FBBF24,color:#FEF3C7
    class M1 app
    class C,P,J,G obs
```

| UI | URL | Notes |
|:--|:--|:--|
| Grafana | <http://localhost:3030> | user `admin`, password `grafana_admin_password` · dashboard **ResumeProof · Overview** |
| Prometheus | <http://localhost:9090> | targets, alert rules, PromQL |
| Jaeger | <http://localhost:16686> | traces for service `ms1-gateway` |

| Metric | Source | Meaning |
|:--|:--|:--|
| `ms1_verify_submitted_total` | MS1 counter | Verification requests accepted |
| `ms1_verify_completed_total{result_status}` | MS1 counter | Results received from MS2, by status |
| `ms1_verify_duration_ms_milliseconds_*` | MS1 histogram | End-to-end verification time |
| `ms1_auth_attempts_total{result}` | MS1 counter | Dashboard logins, success or failure |
| `http_server_duration_milliseconds_*` | auto-instrumentation | Request rate, status codes and latency |

**Alert rules** ([`alerts.yml`](monitoring/alerts.yml)): `MetricsPipelineDown` · `HighServerErrorRate` (> 5% 5xx) · `SlowApiResponses` (p95 > 1 s) · `VerificationFailureSpike` · `AuthFailureBurst` (> 20 failed logins in 5 min, a brute-force signal).

**Logging:** MS1 writes structured JSON logs to stdout, and with telemetry on, each line carries a `trace_id` and `span_id`, so a log line links straight to its Jaeger trace.

<br/>

## CI/CD pipeline

[`.github/workflows/ci-cd.yml`](../.github/workflows/ci-cd.yml) runs on every push and pull request:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#22C55E"}}}%%
flowchart LR
    subgraph ci["Continuous integration · parallel"]
        A1["MS1<br/>npm ci · tsc"]
        A2["MS2<br/>pip · compileall"]
        A3["Docs Portal<br/>lint · next build"]
        A4["IaC<br/>terraform validate · kubeconform<br/>shellcheck · ansible syntax"]
    end
    ci --> B["Build 3 images<br/>Buildx + GHA cache"]
    B --> T{"Trivy<br/>fixable CRITICAL?"}
    T -- none --> P["Push to GHCR<br/>:sha-&lt;commit&gt; · :latest<br/><i>main only</i>"]
    T -- found --> X["Pipeline fails"]
    P --> D["Manual: blue-green<br/>deploy MS1"]

    classDef ok fill:#052E16,stroke:#34D399,color:#DCFCE7
    classDef step fill:#1E293B,stroke:#94A3B8,color:#F8FAFC
    classDef bad fill:#4C0519,stroke:#FB7185,color:#FFE4E6
    class A1,A2,A3,A4,B,T step
    class P,D ok
    class X bad
```

- **Security gate:** Trivy fails the build on any **fixable** critical vulnerability in an image.
- **Delivery:** on `main`, images are pushed to GitHub Container Registry, tagged with the commit SHA (immutable) and `latest`.
- **Deployment:** *Run workflow* with `deploy = true` runs `blue-green.sh deploy` against your cluster. Add a base64-encoded kubeconfig as the `KUBE_CONFIG` repository secret first.

<br/>

## Verify with Ansible

```bash
cd devops/ansible
ansible-playbook -i inventory.ini playbook.yml                              # Terraform / Docker stack
ansible-playbook -i inventory.ini playbook.yml -e deploy_target=kubernetes  # Kubernetes stack
```

<table>
<tr>
<td width="55%" valign="top">

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#F43F5E"}}}%%
flowchart TD
    A(["ansible-playbook"]) --> V["validate deploy_target<br/>docker --version"]
    V --> B{target?}
    B -- docker --> C["docker inspect × 5<br/>running + healthy<br/>retry 24 × 5 s"]
    C --> D["pg_isready · redis-cli ping<br/>queue depth"]
    B -- kubernetes --> F["kubectl rollout status × 5<br/>kubectl get pods"]
    D --> H["MS1 /health → ok"]
    F --> H
    H --> J["MS2 /health → ok<br/><i>docker only</i>"]
    J --> K["Docs Portal → 200"]
    K --> L(["Healthy summary"])

    classDef start fill:#4C0519,stroke:#FB7185,color:#FFE4E6
    classDef step fill:#1E293B,stroke:#94A3B8,color:#F8FAFC
    classDef ok fill:#052E16,stroke:#34D399,color:#DCFCE7
    class A start
    class V,C,D,F,H,J,K step
    class L ok
```

</td>
<td width="45%" valign="top">

**What gets checked**

- ✅ Every container is `running`, and `healthy` where it has a health check
- ✅ PostgreSQL accepts connections
- ✅ Redis answers `PONG`
- ✅ `bull:verification-queue:wait` depth is readable
- ✅ MS1 `/health` returns `status: ok`
- ✅ MS2 `/health` returns `status: ok`
- ✅ Docs Portal returns HTTP 200

> [!TIP]
> Ansible doesn't run natively on Windows, so run it from **WSL**.

</td>
</tr>
</table>

<details>
<summary><b>Container lifecycle that the playbook accepts</b></summary>
<br/>

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#8B5CF6"}}}%%
flowchart LR
    S0(("start")) -->|created| A["starting"]
    A -->|HEALTHCHECK passes| B["running · healthy"]
    B -->|3 failed checks| C["unhealthy"]
    C -->|recovers| B
    B -->|docker stop| D["stopping"]
    D -->|"tini → SIGTERM · exit 143"| E["exited"]

    classDef dot fill:#8B5CF6,stroke:#8B5CF6,color:#FFFFFF
    classDef neutral fill:#1E293B,stroke:#94A3B8,color:#F8FAFC
    classDef ok fill:#052E16,stroke:#34D399,color:#DCFCE7
    classDef bad fill:#4C0519,stroke:#FB7185,color:#FFE4E6
    class S0 dot
    class A,D,E neutral
    class B ok
    class C bad
```

The playbook passes `running healthy`, or `running none` for containers that have no health check, such as the Docs Portal. Anything else, including `restarting`, fails the run.

</details>

<br/>

## Verification status

<img src="assets/metrics.svg" alt="Image sizes and the graceful shutdown improvement" width="100%"/>

Results from a real run on Docker 29.0.1 with Terraform 1.9.8 and the `kreuzwerker/docker` 3.9.0 provider:

| Check | Result |
|:--|:--|
| `terraform validate` · `terraform fmt -check` | ✅ Configuration valid and formatted |
| Images build from source | ✅ `ms1` 712 MB · `docs-portal` 676 MB · `ms2` 369 MB |
| `terraform apply` | ✅ 21 resources created · Postgres, Redis, MS1, MS2 healthy · Docs Portal and monitoring stack running |
| Monitoring | ✅ Generated traffic matched exactly in Prometheus (2 submitted, 2 completed, 3 failed logins, `202`/`401`/`404` counts) · traces in Jaeger · 5 alert rules healthy · Grafana dashboard provisioned |
| Prisma migrations | ✅ 2 migrations applied · 12 tables · password containing `@ : / #` |
| End-to-end job | ✅ MS1 → Redis → MS2 → PostgreSQL → `POST /internal/result` returned 200 |
| `seedAdmin.js` inside the container | ✅ Admin seeded |
| Graceful shutdown | ✅ MS1 1 s, exit 143 (exit 0 with telemetry on) · MS2 and Docs Portal clean exit 0 |
| CI checks, run locally in containers | ✅ actionlint · kubeconform (15/15 valid) · shellcheck · `ansible-playbook --syntax-check` · Python 3.12 compile |
| Kubernetes on a live cluster | 🟡 Manifests schema-valid. Not yet applied to a cluster, and the blue-green switch hasn't run live. |
| GitHub Actions on GitHub | 🟡 Every check passes locally. The workflow first runs on GitHub on the next push. |

<br/>

## Reference

<details>
<summary><b>Secrets checklist</b></summary>
<br/>

| Key | Used by |
|:--|:--|
| `POSTGRES_PASSWORD` | Postgres, MS1, MS2 |
| `JWT_SECRET` | MS1 dashboard auth |
| `INTERNAL_SECRET` | MS1 ⇄ MS2 internal callbacks (must match) |
| `SMTP_USER` / `SMTP_PASS` | MS1 email |
| `ADMIN_PASSWORD` | `scripts/seedAdmin.js` |
| `GROQ_API_KEY` | MS2 AI analysis |
| `GITHUB_TOKEN` | MS2 GitHub analysis |

`terraform.tfvars`, `secrets.env` and `*.tfstate` are gitignored. Never commit them.

</details>

<details>
<summary><b>Terraform variables</b></summary>
<br/>

| Variable | Default | Notes |
|:--|:--|:--|
| `docker_host` | `unix:///var/run/docker.sock` | Windows: `npipe:////./pipe/docker_engine` |
| `name_prefix` | `resumeproof` | Prefix for containers, network and volumes |
| `image_tag` | `latest` | Tag for the locally built images |
| `ms1_host_port` · `ms2_host_port` · `docs_portal_host_port` | `7002` · `3002` · `3000` | Host ports |
| `expose_data_ports` | `false` | Binds Postgres and Redis on `127.0.0.1` |
| `postgres_host_port` · `redis_host_port` | `5432` · `6379` | Used when `expose_data_ports = true` |
| `api_public_url` | `http://localhost:7002` | Baked into the Docs Portal as `NEXT_PUBLIC_API_URL` |
| `docs_portal_public_url` | `http://localhost:3000` | Used by MS1 for links in emails |
| `postgres_user` · `postgres_db` | `postgres` · `resumeproof` | The password is URL-encoded automatically |
| `jwt_access_ttl` · `jwt_refresh_ttl` | `1h` · `30d` | |
| `smtp_host` · `smtp_port` · `smtp_from` | `smtp.mailtrap.io` · `2525` · `no-reply@resumeproof.online` | |
| `admin_email` | `admin@example.com` | Used by `seedAdmin.js` |
| `log_level` | `info` | |
| **Required** | | `postgres_password` `jwt_secret` `internal_secret` `smtp_user` `smtp_pass` `admin_password` `groq_api_key` `github_token` |

</details>

<details>
<summary><b>Image design notes</b></summary>
<br/>

- **MS1:** a multi-stage `node:20-slim` build. `openssl` is installed for the Prisma engines, and `tini` is PID 1 so SIGTERM reaches Node. The image runs as `node` and applies migrations before it serves traffic.
- **MS2:** `python:3.12-slim`, running as the unprivileged `appuser`. `exec uvicorn --factory` makes the FastAPI lifespan shutdown close the BullMQ worker cleanly.
- **Docs Portal:** a multi-stage Next.js build with dev dependencies pruned. `NEXT_PUBLIC_API_URL` is a build argument because Next.js inlines it into the browser bundle.

</details>

<details>
<summary><b>Troubleshooting</b></summary>
<br/>

| Symptom | Fix |
|:--|:--|
| `container name "/resumeproof-redis" is already in use` | Run `docker compose down` in the repo root, or set `name_prefix` |
| `Bind for 0.0.0.0:6379 failed` | Leave `expose_data_ports = false`, or change `redis_host_port` |
| The Docs Portal calls the wrong API URL | Change `api_public_url` (Terraform) or the `--build-arg` (Kubernetes), then rebuild |
| Terraform can't reach Docker on Windows | Set `docker_host = "npipe:////./pipe/docker_engine"` |
| Pods are stuck in `Init` | The `wait-for-postgres` / `wait-for-redis` init containers are waiting. Check `kubectl -n resumeproof get pods` and the Postgres or Redis logs |
| MS1 fails to start on Kubernetes with a database URL error | `POSTGRES_PASSWORD` contains URL-reserved characters. Use only letters, digits and `- _ .` |

</details>

<br/>

<div align="center">
<sub>Built for <b>ResumeProof</b> · Terraform · Kubernetes · Ansible · Docker</sub>
</div>
