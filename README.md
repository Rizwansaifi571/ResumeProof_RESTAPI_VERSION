<div align="center">

<img src="assets/readme/hero.svg" alt="ResumeProof: the trust layer for technical hiring" width="100%"/>

<br/>

<a href="https://www.resumeproof.online/"><img src="https://img.shields.io/badge/Live%20Demo-resumeproof.online-7C3AED?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Live demo"/></a>
<a href="https://resumeproof.netlify.app/"><img src="https://img.shields.io/badge/Presentation-View%20deck-0891B2?style=for-the-badge&logo=netlify&logoColor=white" alt="Presentation"/></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-059669?style=for-the-badge" alt="MIT License"/></a>

<br/>

<img src="https://img.shields.io/badge/Node.js-Express%20%C2%B7%20TypeScript-339933?style=flat-square&logo=nodedotjs&logoColor=white" alt="Node.js"/>
<img src="https://img.shields.io/badge/Python-FastAPI%20%C2%B7%20LangGraph-3776AB?style=flat-square&logo=python&logoColor=white" alt="Python"/>
<img src="https://img.shields.io/badge/Next.js-15%20%26%2016-000000?style=flat-square&logo=nextdotjs&logoColor=white" alt="Next.js"/>
<img src="https://img.shields.io/badge/PostgreSQL-Prisma-4169E1?style=flat-square&logo=postgresql&logoColor=white" alt="PostgreSQL"/>
<img src="https://img.shields.io/badge/Redis-BullMQ-DC382D?style=flat-square&logo=redis&logoColor=white" alt="Redis"/>
<img src="https://img.shields.io/badge/Groq-LLM-F55036?style=flat-square" alt="Groq"/>
<a href="devops/README.md"><img src="https://img.shields.io/badge/DevOps-Terraform%20%C2%B7%20K8s%20%C2%B7%20Ansible-7B42BC?style=flat-square&logo=terraform&logoColor=white" alt="DevOps"/></a>

<br/><br/>

**[Overview](#overview)** &nbsp;·&nbsp;
**[Architecture](#architecture)** &nbsp;·&nbsp;
**[Pipeline](#the-verification-pipeline)** &nbsp;·&nbsp;
**[Scoring](#how-the-score-works)** &nbsp;·&nbsp;
**[API](#api-reference)** &nbsp;·&nbsp;
**[Data model](#data-model)** &nbsp;·&nbsp;
**[Getting started](#getting-started)** &nbsp;·&nbsp;
**[DevOps](devops/README.md)**

</div>

<br/>

## Overview

> **The trust layer for technical hiring.** ResumeProof is a production-oriented verification platform. It cross-checks a candidate's resume claims against GitHub evidence, computes a deterministic confidence score, and delivers signed results to hiring systems asynchronously.

<table>
<tr>
<td width="20%" align="center"><h3>5</h3><sub>product surfaces</sub></td>
<td width="20%" align="center"><h3>6</h3><sub>LangGraph stages</sub></td>
<td width="20%" align="center"><h3>100</h3><sub>point deterministic score</sub></td>
<td width="20%" align="center"><h3>12</h3><sub>Prisma data models</sub></td>
<td width="20%" align="center"><h3>202</h3><sub>async API, never blocks</sub></td>
</tr>
</table>

### The problem

Hiring teams have to evaluate claims that are hard to verify quickly. Manual review is slow, inconsistent and hard to audit.

<table>
<tr>
<td width="33%" valign="top"><b>Stack claims</b><br/><sub>Does the candidate actually work in the stack listed on the resume?</sub></td>
<td width="33%" valign="top"><b>Project authorship</b><br/><sub>Are the showcased projects genuinely authored by the candidate?</sub></td>
<td width="33%" valign="top"><b>Career consistency</b><br/><sub>Is the GitHub footprint consistent with the career history in the CV?</sub></td>
</tr>
</table>

### The solution

ResumeProof treats verification as a **system design problem** rather than a simple API call. It turns unstructured resume claims into a measurable, evidence-based workflow.

1. A client submits a resume and a GitHub URL to **MS1**, which returns `202 Accepted` immediately.
2. MS1 validates the request, stores a transaction, and pushes a job to **Redis** through **BullMQ**.
3. **MS2** consumes the job. It extracts resume claims, fetches GitHub evidence, runs an AI-assisted pipeline and calculates a confidence score.
4. MS2 persists the result and posts it back to MS1 through an internal authenticated channel.
5. MS1 exposes the result through polling and dashboards, and delivers it as an **HMAC-signed webhook**.

The public API stays responsive while the expensive analysis runs in an isolated worker tier.

### Product surfaces

| | Surface | Stack | Role |
|:--:|:--|:--|:--|
| 🟣 | **MS1** | Express · TypeScript · Prisma · BullMQ | Public API gateway and transactional backend |
| 🔵 | **MS2** | FastAPI · LangGraph · Groq · PyGithub | Asynchronous verification worker and analysis engine |
| 🟢 | **Docs Portal** | Next.js 15 · React 19 · Tailwind | Marketing site and authenticated client dashboard |
| 🩷 | **Hiring Portal** | Next.js 16 · React 19 · PostgreSQL | Recruiter-facing demo that consumes ResumeProof results |
| 🟠 | **Demo Portal** | React + Vite · Express | End-to-end example of a client app integrating the API |

<br/>

## Architecture

<img src="assets/readme/system.svg" alt="ResumeProof system map: clients, MS1, Redis, MS2, PostgreSQL, GitHub, Groq and webhooks" width="100%"/>

ResumeProof is built as a set of coordinated services rather than a single monolith. That separation improves fault isolation, keeps the public API responsive, and makes each surface independently deployable.

<details>
<summary><b>What each component owns</b></summary>
<br/>

| Component | Responsibilities |
|:--|:--|
| **MS1** | Client-facing API traffic, authentication, request validation, quota checks, transactional persistence, polling endpoints, internal result intake, webhook signing |
| **MS2** | The compute-heavy pipeline: external data retrieval, AI orchestration, score calculation, handoff back to MS1 |
| **Redis + BullMQ** | Durable asynchronous scheduling between request intake and verification |
| **PostgreSQL** | Authoritative state: clients, API keys, sessions, transactions, jobs, results, webhook deliveries, audit logs |
| **Docs Portal** | Onboarding and operational control for API consumers |
| **Hiring Portal** | Simulates the recruiter-side consumer of verification results |
| **Demo Portal** | Shows an integrated candidate application flow with webhook handling |

</details>

### Request lifecycle

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","actorBkg":"#1E1B4B","actorBorder":"#A78BFA","actorTextColor":"#F8FAFC","actorLineColor":"#8B5CF6","signalColor":"#8B5CF6","signalTextColor":"#8B5CF6","labelBoxBkgColor":"#0E7490","labelBoxBorderColor":"#22D3EE","labelTextColor":"#FFFFFF","loopTextColor":"#0891B2","noteBkgColor":"#FEF3C7","noteBorderColor":"#F59E0B","noteTextColor":"#78350F","activationBkgColor":"#22D3EE","activationBorderColor":"#0891B2","sequenceNumberColor":"#FFFFFF"}}}%%
sequenceDiagram
    autonumber
    participant C as Client App
    participant M1 as MS1 API
    participant R as Redis · BullMQ
    participant M2 as MS2 Worker
    participant DB as PostgreSQL
    participant W as Webhook Endpoint

    rect rgba(167, 139, 250, 0.12)
    C->>+M1: POST /v1/verify (x-api-key · resume.pdf · githubUrl)
    M1->>M1: authenticate key · quota · PDF magic bytes · Zod
    M1->>DB: create Transaction + Job
    M1->>R: enqueue on verification-queue
    M1-->>-C: 202 Accepted { transactionId, trackingId, status: "queued" }
    end

    rect rgba(34, 211, 238, 0.12)
    R->>+M2: deliver job
    M2->>M2: extract claims → GitHub evidence → AI analysis → score
    M2->>DB: save Result · update Job / Transaction
    M2->>-M1: POST /internal/result (X-Internal-Secret)
    end

    rect rgba(52, 211, 153, 0.12)
    M1->>W: POST payload · x-rp-signature (HMAC-SHA256)
    W-->>M1: 2xx, or a retryable failure that is recorded
    C->>M1: GET /v1/verify/:trackingId (optional polling)
    end
```

> [!NOTE]
> **Control-flow guarantees**
> - The API returns **202 Accepted**, so the client never waits on AI analysis.
> - The queue decouples request volume from worker throughput.
> - MS2 writes to the database before and after the internal handoff, so verification state never lives only in memory.
> - Webhook delivery is tracked separately from verification success.

<br/>

## The verification pipeline

<img src="assets/readme/pipeline.svg" alt="Six-stage LangGraph pipeline with a terminal error route" width="100%"/>

MS2 orchestrates verification as a **LangGraph state machine**. Every stage enriches a shared graph state, and a conditional router sends any failure straight to `terminal_error`. A broken stage ends the run cleanly with `status: error` and a `PIPELINE_ERROR` flag instead of hanging the job.

| # | Node | What it does |
|:--:|:--|:--|
| 01 | `extract_resume_claims` | Uses Groq to extract claimed skills and projects from the resume |
| 02 | `fetch_github_data` | Collects repositories, commits, languages and account age |
| 03 | `analyze_github_quality` | Derives authenticity, contribution cadence, fork ratio and README coverage |
| 04 | `ai_analysis` | AI cross-check that matches claimed projects and skills against the evidence |
| 05 | `score_calculation` | Deterministic 0–100 score, status and auto-flags |
| 06 | `build_final_result` | Assembles the result and hands it back to MS1 |

<br/>

## How the score works

<img src="assets/readme/score.svg" alt="Confidence score anatomy: weighted categories, status thresholds and auto-flags" width="100%"/>

The AI interprets the evidence, but **the score itself is computed by plain, auditable rules**. The same inputs always produce the same score, and every point traces back to a rule.

<details>
<summary><b>Exact scoring rules</b></summary>
<br/>

| Category | Max | Rule |
|:--|:--:|:--|
| GitHub legitimacy | 20 | +5 each for ≥ 5 repos, ≥ 15 repos, ≥ 100 commits, and account age ≥ 180 days |
| Project verification | 35 | `verified ÷ claimed × 35`. A neutral +15 if no projects are claimed, and a +15 floor when none verify but there are ≥ 50 commits |
| Commit authorship | 15 | The candidate authored commits on a matched project, or the profile has any commits at all |
| Skill alignment | 20 | Share of claimed skills found in GitHub languages or AI-verified skills |
| Quality bonus | 10 | +5 authenticity ≥ 70 · +3 consistent contribution pattern · +2 README coverage ≥ 50% |

| Status | Range |
|:--|:--|
| 🟢 `verified` | ≥ 75 |
| 🟡 `flagged` | 50–74 |
| 🔴 `rejected` | < 50 |

</details>

<br/>

## Key features

<table>
<tr>
<td width="50%" valign="top">

**Verification engine**
- Resume PDF intake with fail-fast validation
- Asynchronous processing through Redis and BullMQ
- AI-assisted claim analysis orchestrated by LangGraph
- Deterministic confidence scoring with structured flags
- HMAC-signed webhook delivery to downstream systems

</td>
<td width="50%" valign="top">

**Platform**
- API-key auth for integrations and JWT auth for the dashboard
- Client dashboard for API keys, usage, profile and webhooks
- Recruiter-facing hiring portal and a standalone demo portal
- Persisted transactions, jobs, results, deliveries and audit logs
- Telemetry and response-timing instrumentation in the gateway

</td>
</tr>
</table>

<details>
<summary><b>Feature walkthrough by surface</b></summary>
<br/>

**MS1 gateway**
- Request validation with Zod and PDF magic-byte checks
- API key authentication with prefix lookup and bcrypt comparison
- JWT authentication for the client dashboard and settings routes
- Quota enforcement for verification submissions
- Transactional persistence for jobs and results
- Internal result ingestion with a shared secret
- Timing and OpenTelemetry hooks for request visibility

**MS2 worker**
- Background worker lifecycle managed by FastAPI lifespan hooks
- Resume extraction and claim normalization
- GitHub verification and repository evidence collection
- LangGraph orchestration with terminal error handling
- Confidence score computation from evidence and flags
- Database updates plus handoff back to MS1

**Docs Portal**
- Marketing homepage and API-oriented product copy
- Sign-in, registration, email verification and password reset
- Dashboard overview with usage meter and profile state
- Webhook configuration and API key management

**Hiring Portal**
- Public candidate flow
- Admin dashboard backed by its own candidate store
- Status view showing the verification lifecycle and confidence
- Webhook receiver for signed result updates

**Demo Portal**
- Applicant submission frontend
- Demo backend that forwards a resume to ResumeProof
- Local candidate persistence and webhook receiver

</details>

<br/>

## API reference

```bash
curl -X POST http://localhost:7002/v1/verify \
  -H "x-api-key: rp_live_your_key_here" \
  -F "resume=@resume.pdf" \
  -F "githubUrl=https://github.com/octocat"
```

```jsonc
// 202 Accepted
{
  "transactionId": "c684eca8-96c1-408e-8890-77d4f9dd93a0",
  "trackingId": "req_6f9bce1706e0d730d5287f1215861977",
  "status": "queued"
}
```

Then poll `GET /v1/verify/:trackingId`, or wait for the signed webhook.

<details>
<summary><b>Public client API (MS1)</b></summary>
<br/>

| Method | Endpoint | Auth | Purpose |
|:--|:--|:--|:--|
| `POST` | `/v1/auth/register` | — | Register a client account |
| `GET` | `/v1/auth/verify-email` | token | Verify a new account |
| `POST` | `/v1/auth/login` | — | Create a dashboard session |
| `POST` | `/v1/auth/refresh` | refresh token | Rotate the access token |
| `POST` | `/v1/auth/logout` | refresh token | Revoke a refresh token |
| `POST` | `/v1/auth/forgot-password` | — | Request a password reset |
| `POST` | `/v1/auth/reset-password` | token | Complete a password reset |
| `POST` | `/v1/keys/generate` | JWT | Generate a new API key |
| `GET` | `/v1/keys` | JWT | List API keys |
| `DELETE` | `/v1/keys/:keyId` | JWT | Revoke an API key |
| `GET` | `/v1/settings/profile` | JWT | Fetch dashboard profile details |
| `POST` | `/v1/settings/webhook` | JWT | Update webhook configuration |
| `GET` | `/v1/usage` | JWT | Fetch quota and usage stats |
| `POST` | `/v1/verify` | API key | Submit a verification request → `202` |
| `GET` | `/v1/verify/:trackingId` | API key | Poll verification status |
| `POST` | `/internal/result` | internal secret | Accept the worker result from MS2 |
| `GET` | `/health` | — | Readiness-style health check |

**Admin API:** `/v1/admin/auth` · `/v1/admin/stats` · `/v1/admin/clients` · `/v1/admin/jobs` · `/v1/admin/system`

</details>

<details>
<summary><b>Verifying a webhook signature</b></summary>
<br/>

MS1 signs the raw JSON body with your webhook secret and sends the hex digest in `x-rp-signature`:

```js
import crypto from "node:crypto";

function isValidResumeProofWebhook(rawBody, signatureHeader, webhookSecret) {
  const expected = crypto.createHmac("sha256", webhookSecret).update(rawBody).digest("hex");
  const received = signatureHeader ?? "";
  return received.length === expected.length &&
    crypto.timingSafeEqual(Buffer.from(received), Buffer.from(expected));
}
```

Compute the HMAC over the **raw** request body before parsing the JSON.

</details>

<br/>

## Security model

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","lineColor":"#8B5CF6"}}}%%
flowchart LR
    AC(["API client"]) -->|"x-api-key · bcrypt match"| M1
    DU(["Dashboard user"]) -->|"JWT access + refresh rotation"| M1
    AD(["Admin"]) -->|"admin session"| M1
    M2["MS2 worker"] -->|"X-Internal-Secret"| M1
    M1{{"MS1 Gateway<br/>Helmet · CORS · Zod"}} -->|"x-rp-signature · HMAC-SHA256"| WR(["Client webhook receiver"])

    classDef actor fill:#1E293B,stroke:#94A3B8,color:#F8FAFC
    classDef gw fill:#2E1065,stroke:#A78BFA,color:#F8FAFC
    classDef worker fill:#083344,stroke:#22D3EE,color:#F8FAFC
    classDef recv fill:#052E16,stroke:#34D399,color:#DCFCE7
    class AC,DU,AD actor
    class M1 gw
    class M2 worker
    class WR recv
```

Each actor crosses its own trust boundary, with a separate secret per responsibility.

<details>
<summary><b>Authentication, validation and hardening details</b></summary>
<br/>

**Client API:** consumers authenticate with `x-api-key`. Keys are stored hashed, matched by prefix plus bcrypt, and support rotation and revocation. Prefixes separate live and test credentials.

**Dashboard:** JWT access and refresh tokens cover register, email verification, login, refresh, logout, and forgot and reset password. Settings and usage endpoints sit behind JWT middleware.

**Internal:** MS2 posts results with `X-Internal-Secret`, and MS1 rejects internal writes when the secret doesn't match.

**Webhooks:** receivers validate payloads with HMAC signatures. The hiring and demo portals both verify integrity before accepting results.

**Layered validation**
- File: uploads must exist and match the PDF magic bytes
- Payload: Zod schemas validate auth, settings, key and verification bodies
- Auth: API keys, JWTs and internal secrets each have dedicated middleware
- Worker: any failing graph stage routes to a terminal error node

**Error handling**
- A shared `AppError` type in MS1, a structured 404 for unmatched routes, and global error middleware
- MS2 catches node-level exceptions and routes them to a terminal node
- Webhook failures are logged and stored, so a transient callback failure can't lose a result
- The hiring and demo portals return explicit JSON errors for invalid forms, missing configuration and signature mismatches

</details>

<br/>

## Data model

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"Segoe UI, Inter, sans-serif","primaryColor":"#EDE9FE","primaryTextColor":"#3B0764","primaryBorderColor":"#8B5CF6","lineColor":"#8B5CF6","textColor":"#3B0764","tertiaryColor":"#F5F3FF","tertiaryTextColor":"#3B0764"}}}%%
erDiagram
    Client ||--o{ ApiKey : owns
    Client ||--o{ Transaction : submits
    Client ||--o{ WebhookDelivery : receives
    Client |o--o{ AuditLog : "is audited in"
    Client ||--o{ Session : "signs in with"
    Client ||--o{ EmailVerification : verifies
    Client ||--o{ PasswordReset : resets
    Transaction ||--o| Job : "runs as"
    Transaction ||--o| Result : produces
    Transaction ||--o{ WebhookDelivery : notifies
    Admin ||--o{ AdminSession : "signs in with"
```

<details>
<summary><b>All 12 models</b></summary>
<br/>

| Model | Purpose |
|:--|:--|
| `Client` | Customer account, plan, webhook URL and secret, and relationships to keys, transactions, deliveries and audit logs |
| `ApiKey` | Hashed API keys with prefix, label, rotation state and last-used metadata |
| `Session` | Dashboard refresh-token sessions |
| `EmailVerification` | Email verification tokens for new accounts |
| `PasswordReset` | Password reset tokens |
| `Transaction` | One verification request: tracking ID, GitHub URL, resume metadata and lifecycle status |
| `Job` | Queue-level execution state: BullMQ job ID, retry metadata and timestamps |
| `Result` | Final confidence score, flags, evidence payloads and verification output |
| `WebhookDelivery` | Delivery attempt history, response metadata, retry scheduling and success state |
| `AuditLog` | Event stream for important client actions and system activity |
| `Admin` | Platform administrator accounts |
| `AdminSession` | Administrator sessions |

**Design notes**
- Transactions and jobs are separate, so request intake and worker execution can evolve independently.
- Results are stored apart from transactions, to support retries and richer analysis payloads.
- Webhook delivery history is first-class, so operators can reason about failure modes.
- Audit logs provide a trail for sensitive actions such as key creation and verification submission.

</details>

<br/>

## Technology stack

| Layer | Technologies | Purpose |
|:--|:--|:--|
| API gateway (MS1) | Node.js, Express, TypeScript, Prisma, BullMQ, Zod, OpenTelemetry, Helmet, CORS, Multer | Public API, validation, persistence, queueing, telemetry |
| Worker (MS2) | Python, FastAPI, LangGraph, Groq, PyGithub, httpx | Verification orchestration and analysis |
| Docs Portal | Next.js 15, React 19, Tailwind CSS, Axios | Marketing site, auth views, dashboard |
| Hiring Portal | Next.js 16, React 19, Tailwind CSS, `pg` | Recruiter-facing demo application |
| Demo Portal | React, Vite, React Router · Express, TypeScript | Candidate submission UI · demo backend and webhook consumer |
| Data | PostgreSQL · Redis + BullMQ | Authoritative state · asynchronous jobs |
| Auth | JWT, bcrypt, HMAC signatures | Client auth, dashboard sessions, signed webhooks |
| Observability | Structured logging, timing middleware, OpenTelemetry | Operational visibility and tracing |
| Deployment | Docker, Docker Compose, **[Terraform · Kubernetes · Ansible](devops/README.md)** | Local and production runtime orchestration |

<br/>

## Getting started

### Prerequisites

| Requirement | Version / notes |
|:--|:--|
| Node.js | **20+** (the Next.js 16 hiring portal needs it) |
| Python | 3.10+ for MS2 |
| PostgreSQL · Redis | Local install or `docker compose up -d` for Redis |
| Groq API key | Used by the MS2 worker |
| GitHub token | Used by MS2 for GitHub API access |

### Install

```bash
npm install                                   # root package metadata

(cd ms1                   && npm install)
(cd docs-portal           && npm install)
(cd hiring-portal         && npm install)
(cd demo-portal/frontend  && npm install)
(cd demo-portal/backend   && npm install)

cd ms2
python -m venv .venv
.venv\Scripts\activate                       # macOS / Linux: source .venv/bin/activate
pip install -r requirements.txt
```

### Run locally

| # | Service | Command |
|:--:|:--|:--|
| 1 | Infrastructure (Redis) | `docker compose up -d` |
| 2 | Environment | Create each service's `.env` from the tables below |
| 3 | MS1 | `cd ms1 && npm run dev` |
| 4 | MS2 | `cd ms2 && uvicorn app.main:create_app --factory --reload --host 0.0.0.0 --port 3002` |
| 5 | Docs Portal | `cd docs-portal && npm run dev` |
| 6 | Hiring Portal | `cd hiring-portal && npm run dev` |
| 7 | Demo Portal | `cd demo-portal/backend && npm run dev` · `cd demo-portal/frontend && npm run dev` |

> [!TIP]
> **Want the whole stack with one command?** The [DevOps guide](devops/README.md) builds MS1, MS2 and the Docs Portal with Postgres and Redis using `terraform apply`, deploys to Kubernetes with `kubectl apply -k`, and verifies everything with Ansible.

<details>
<summary><b>Environment variables</b></summary>
<br/>

**MS1**

| Variable | Required | Purpose |
|:--|:--:|:--|
| `DATABASE_URL` | ✅ | PostgreSQL connection string |
| `REDIS_URL` | ✅ | BullMQ and queue connection string |
| `MS1_PORT` | ✅ | Public API port (default `7002`) |
| `NODE_ENV` | | `development`, `production` or `test` |
| `SMTP_HOST` · `SMTP_PORT` · `SMTP_USER` · `SMTP_PASS` | ✅ | Mail server for account emails |
| `SMTP_FROM` | | Sender address |
| `DOCS_PORTAL_URL` | ✅ | Public portal URL used in email links |
| `JWT_SECRET` | ✅ | JWT signing secret |
| `JWT_ACCESS_TTL` · `JWT_REFRESH_TTL` | | Token lifetimes |
| `INTERNAL_SECRET` | ✅ | Shared secret for MS2 callbacks |
| `OTEL_ENABLED` · `OTEL_EXPORTER_OTLP_ENDPOINT` · `OTEL_EXPORTER_OTLP_HEADERS` | | OpenTelemetry export |
| `LOG_LEVEL` | | Logger verbosity |

**MS2**

| Variable | Required | Purpose |
|:--|:--:|:--|
| `REDIS_URL` | ✅ | Queue connection string |
| `DATABASE_URL` | ✅ | PostgreSQL connection string |
| `GROQ_API_KEY` | ✅ | AI model access key |
| `GITHUB_TOKEN` | ✅ | GitHub API token |
| `INTERNAL_SECRET` | ✅ | Shared secret for MS1 callbacks |
| `MS1_INTERNAL_URL` | ✅ | Internal MS1 base URL, such as `http://localhost:7002` |
| `MS2_PORT` | | Worker port (default `3002`) |

**Docs Portal:** `NEXT_PUBLIC_API_URL`, the MS1 base URL.

**Hiring Portal**

| Variable | Required | Purpose |
|:--|:--:|:--|
| `DATABASE_URL` | ✅ | Candidate data store |
| `ADMIN_KEY` | ✅ | Admin dashboard access key |
| `RESUMEPROOF_API_KEY` · `RESUMEPROOF_API_URL` | ✅ | Credentials and base URL for MS1 |
| `NEXT_PUBLIC_APP_URL` | | Public origin used to build webhook URLs |
| `WEBHOOK_SECRET` | ✅ | Secret used by the webhook receiver |

**Demo Portal backend**

| Variable | Required | Purpose |
|:--|:--:|:--|
| `DEMO_DATABASE_URL` | ✅ | Demo backend database |
| `DEMO_PORT` | | Demo backend port |
| `RESUMEPROOF_API_KEY` · `RESUMEPROOF_API_URL` | ✅ | Credentials and base URL for MS1 |
| `WEBHOOK_SECRET` | ✅ | HMAC secret for webhook verification |

**Demo Portal frontend:** `VITE_API_URL`, the browser-side API base URL.

</details>

<details>
<summary><b>Production deployment and build process</b></summary>
<br/>

**Suggested topology**
- **MS1** behind a public HTTP reverse proxy
- **MS2** as a private worker with outbound access to GitHub, Groq and MS1's internal routes
- **PostgreSQL** as the shared data store and **Redis** as the job queue
- **Docs Portal** and **Hiring Portal** as separate web apps, with the **Demo Portal** as an optional showcase

**Checklist**
- Provision PostgreSQL and Redis, and set all secrets in the target environment
- Configure SMTP credentials, and point portal base URLs at the production MS1
- Expose only the public gateway and the web apps
- Keep `INTERNAL_SECRET` private to MS1 and MS2
- Enable monitoring and log aggregation, and rotate API keys and webhook secrets per client

**Build**

```bash
(cd ms1 && npm run build)                  # TypeScript → dist/, started with node dist/server.js
(cd docs-portal && npm run build)          # Next.js production build
(cd hiring-portal && npm run build)        # Next.js production build
(cd demo-portal/frontend && npm run build) # Vite production build
```

MS2 runs directly as a Python worker application. For containerized deployment, see the **[DevOps guide](devops/README.md)**.

</details>

<details>
<summary><b>Folder structure</b></summary>
<br/>

```text
.
├── ms1/              Public API gateway: config, controllers, middlewares, repositories,
│                     routes, schemas, services, jobs, utils, plus prisma/ (schema + migrations)
├── ms2/              Verification worker: analyzers, services, workers, utils
├── docs-portal/      Next.js marketing site and client dashboard
├── hiring-portal/    Next.js recruiter demo
├── demo-portal/      backend/ (Express) + frontend/ (React + Vite)
├── devops/           Terraform, Kubernetes and Ansible
├── prisma/           Data model reference (schema.prisma, schema.sql)
├── assets/readme/    Animated SVGs used in this README
└── docker-compose.yml
```

</details>

<br/>

## Design decisions

<details>
<summary><b>Why asynchronous verification?</b></summary>
<br/>A resume-to-GitHub analysis can take time. Returning <code>202</code> immediately keeps the API responsive and usable under load.
</details>
<details>
<summary><b>Why split MS1 and MS2?</b></summary>
<br/>The public API and the worker have different failure modes, resource profiles and deployment needs. Splitting them reduces the blast radius, and each can scale independently.
</details>
<details>
<summary><b>Why use both deterministic rules and AI?</b></summary>
<br/>The AI interprets nuanced evidence, while the final score comes from explicit rules. That keeps every score explainable and reproducible.
</details>
<details>
<summary><b>Why store results separately from transactions?</b></summary>
<br/>Request state is preserved even if result generation or webhook delivery is retried later.
</details>
<details>
<summary><b>Why keep the demo portal separate?</b></summary>
<br/>It shows how a client integration behaves without coupling it to the main product portal.
</details>
<details>
<summary><b>Performance and scalability</b></summary>
<br/>

- BullMQ offloads expensive verification, so request latency stays flat
- MS1 and MS2 scale horizontally and independently, and extra MS2 workers consume the same queue
- Prisma transactions keep multi-step writes consistent
- The schema separates transactional state from result payloads and delivery logs
- Public API, background compute and portal traffic are isolated by service
- The Docs Portal caches state client-side and only fetches dashboard data when needed

</details>

<br/>

## Testing, limitations and roadmap

<table>
<tr>
<td width="33%" valign="top">

**Testing today**
- Manual scripts in `ms1/` and `ms2/scripts/`
- Validation in middleware and route handlers
- Webhook signature checks in the portal receivers
- End-to-end stack verification in the [DevOps guide](devops/README.md#verification-status)

</td>
<td width="33%" valign="top">

**Known limitations**
- Depends on the external GitHub and Groq services
- Some portal data comes from demo storage
- No screenshots are committed yet
- Observability and alerting are only partially implemented

</td>
<td width="33%" valign="top">

**Roadmap**
- [ ] Automated lifecycle integration tests
- [ ] Rate limiting and abuse detection
- [ ] Dead-letter queue and retry introspection
- [ ] Versioned webhook schemas and replay
- [ ] Client SLA and quota reporting
- [ ] Portal UI component tests

</td>
</tr>
</table>

<br/>

## Contributing

1. Fork the repository and create a feature branch.
2. Keep each commit atomic and scoped to a single concern.
3. Add or update tests when behavior changes.
4. Open a pull request that describes the user-facing impact.

```bash
git commit -m "feat(ms1): add webhook retry tracking"
```

<br/>

<div align="center">

**Built by Mohd Rizwan**

<a href="https://www.resumeproof.online/">Website</a> &nbsp;·&nbsp;
<a href="https://resumeproof.netlify.app/">Presentation</a> &nbsp;·&nbsp;
<a href="LICENSE">MIT License</a>

<sub>Built with the Next.js, Express, FastAPI, PostgreSQL and Redis ecosystems.<br/>ResumeProof aims to make hiring claims auditable.</sub>

</div>
