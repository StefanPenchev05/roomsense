# Production architecture | Release and runtime

> Deployment design · ARM64 · pull-based delivery

## Production environment architecture

```mermaid
flowchart TD
    G["GitHub repository<br/>Protected main branch"]
    CI["GitHub Actions + GHCR<br/>Test, build, publish ARM64"]
    G --> CI
    subgraph PI["roomsense-core — Ubuntu · Raspberry Pi 4"]
        direction TB
        T["systemd deployment timer<br/>Release checks and rollback"]
        subgraph NET["Docker Compose network"]
            direction TB
            API["Rust / Axum<br/>roomsense-api : 8080"]
            DB["PostgreSQL<br/>:5432"]
            MQTT["Mosquitto<br/>:1883 / :8883"]
            DV[("Database volume")]
            MV[("MQTT volume")]
            API --> DB
            API --> MQTT
            DB --> DV
            MQTT --> MV
        end
        T --> API
    end
    CI -->|"Outbound pull initiated by Pi"| T
    classDef git fill:#e2e8f0,stroke:#64748b,color:#172033
    classDef ci fill:#dbeafe,stroke:#2563eb,color:#172033
    classDef rust fill:#ffedd5,stroke:#c87941,color:#172033
    classDef broker fill:#f3e8ff,stroke:#9333ea,color:#172033
    class G,T,DV,MV git
    class CI,DB ci
    class API rust
    class MQTT broker
    style PI fill:none,stroke:#16a34a,stroke-width:2px
    style NET fill:none,stroke:#2563eb,stroke-dasharray:5 3
```


PostgreSQL operates on the internal Compose network. The API uses restricted tailnet access; MQTT exposure is limited to authenticated sensor clients. Persistent named volumes separate state from container lifecycles.

## Verified host baseline (2026-11-29)

| Component | Observed result |
|---|---|
| OS | Ubuntu 26.10 |
| CPU | ARM64 / aarch64, 4 Cortex-A72 cores |
| RAM | 3.7 GiB (Docker reports 3960483840 bytes) |
| Root filesystem | 29 GB total, 25 GB available |
| Docker Engine | 29.10.1 |
| Docker Compose | 5.8.1 |
| Rust / Cargo | 1.100.1 |
| Git | 2.55.0 |
| Docker storage driver | overlayfs |
| Docker smoke test | `sudo docker run --rm hello-world` succeeded with ARM64 image |
| SSH / Tailscale | Running |
| Swap | None reported |


| Docker boot startup | enabled |
| Production directories | created, root-owned |
| Environment file | root-owned, mode 0600 |

Source: team-provided terminal output. Application containers, branch rules and automated release execution are not verified.

## Release topology

```mermaid
flowchart TD
    F["Feature branch"] --> PR["Pull request"]
    PR --> CI["Hosted CI · format / lint / tests"]
    CI --> REV["Review and approval"]
    REV --> M["Protected main"]
    M --> B["ARM64 build"]
    B --> G["GHCR · image digest and release manifest"]
    G -->|"Pi initiates outbound pull"| T["systemd timer"]
    T --> H{"Readiness and release identity"}
    H -->|Pass| OK["Promote candidate"]
    H -->|Fail| RB["Restore compatible release"]
```

GitHub-hosted CI isolates untrusted pull-request code from the production machine. GHCR stores immutable image identities. The Raspberry Pi checks the release pointer at 60-second intervals; the pull model requires neither an inbound webhook nor router port forwarding. A persistent self-hosted CI runner on the public repository's production host is excluded from this design.

## Source control policy

| Control | Design |
|---|---|
| Protected branch | main |
| Merge gate | Pull request, at least one approval, resolved conversations, successful required CI |
| Review integrity | Stale approvals dismissed on new commits |
| History integrity | Force pushes and deletion blocked; restricted bypass |
| Ownership | CODEOWNERS for workflows and infrastructure; team identities not assigned in this reference |
| CI coverage | Required status check reports on every PR, including documentation-only changes |

## Deployment scope

| Path | Release trigger |
|---|---|
| server/ | Yes |
| shared/ | Yes |
| infrastructure/ | Yes |
| Server CI/release workflows | Yes |
| desktop/ | No |
| firmware/ | No |
| docs/ | No |

The server CI gate consists of Cargo formatting, Clippy, locked dependency tests and PostgreSQL integration tests on relevant changes. Hosted ARM64 builds publish only after successful checks. The release identity combines the full commit SHA, immutable image digest and compatible configuration bundle. Serialized publication prevents an older build from replacing a newer server release; documentation-only commits do not invalidate an unchanged server build. Registry write permission belongs to the release job, and actions use reviewed commit SHA references.

## Runtime filesystem and isolation

| Location | Function |
|---|---|
| /opt/roomsense | Root-controlled Compose configuration and scripts |
| /etc/roomsense/server.env | Restricted runtime environment and credentials |
| /var/lib/roomsense/releases | Release metadata |
| /var/lib/roomsense/backups | Database backups |
| /var/lib/roomsense/deployment-state | Active and last known-good release identities |
| Docker named volumes | PostgreSQL and MQTT persistence |

Docker access is effectively root-equivalent. The deployment service owns privileged container operations; application processes operate with limited privileges. Database credentials, MQTT credentials and registry tokens reside outside Git. Private GHCR packages use read-only registry credentials; public packages permit anonymous pulls.

## Deployment transaction

```mermaid
flowchart TD
    A["Timer tick"] --> L["Acquire deployment lock"]
    L --> F["Fetch release manifest"]
    F --> D{"Digest changed?"}
    D -->|No| N["No operation"]
    D -->|Yes| P["Pull and validate candidate"]
    P --> S["Preserve previous release and backup as required"]
    S --> M["Compatible database migrations"]
    M --> U["Replace application container"]
    U --> H{"Readiness and expected SHA"}
    H -->|Pass| C["Record active release"]
    H -->|Fail| R["Restore previous compatible image/config"]
```

The deployment lock prevents overlapping runs. Health checks use bounded retries; transient network failures are retried on subsequent ticks. Image rollback preserves persistent volumes. Database migrations remain backward-compatible or have a separately tested restoration strategy; replacing a binary alone does not reverse schema changes. Log rotation bounds local log growth.

## Network boundaries

| Interface | Port | Access |
|---|---|---|
| SSH | 22 | Authorized administrators and developers |
| Axum HTTP | 8080 | Authorized tailnet clients |
| PostgreSQL | 5432 | Internal Compose network |
| MQTT | 1883 / 8883 | Authenticated sensor clients; TLS across untrusted networks |

The diagram and policies specify the selected design; they do not assert active deployment or branch protection. [System architecture](architecture.md) · [File architecture](file-architecture.md)
