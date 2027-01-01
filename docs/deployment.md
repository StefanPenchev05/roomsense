# Production architecture | Release and runtime

> Deployment design · ARM64 · pull-based delivery

## Production environment architecture

```mermaid
flowchart TD
    G["GitHub repository<br/>Protected main branch"]
    CI["GitHub Actions + GHCR<br/>Test, build, publish ARM64"]
    G --> CI
    DEV["Authorized developers<br/>Cloudflare One Client + SSH"]
    CF["Cloudflare Zero Trust<br/>Private CIDR route"]
    DEV --> CF
    subgraph PI["roomsense-core — Ubuntu · Raspberry Pi 4"]
        direction TB
        T["systemd deployment timer<br/>Release checks and rollback"]
        CT["cloudflared<br/>Outbound tunnel"]
        SSH["OpenSSH :22<br/>10.250.250.1"]
        CT --> SSH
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
    CT -->|"Outbound tunnel established by Pi"| CF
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


PostgreSQL operates on the internal Compose network. The current Cloudflare developer route permits SSH only; private API access requires a separate authorized policy or SSH forwarding where permitted; the planned MQTT handoff stays internal to the gateway and worker. Persistent named volumes separate state from container lifecycles.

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
| SSH | Running |
| Swap | None reported |


| Docker boot startup | enabled |
| Production directories | created, root-owned |
| Environment file | root-owned, mode 0600 |

Source: team-provided terminal output. Application containers, branch rules and automated release execution are not verified. The remote-access configuration was subsequently migrated to Cloudflare on 2026-12-06.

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
| backend/ | Yes |
| shared/ | Yes |
| infrastructure/ | Yes |
| Server CI/release workflows | Yes |
| desktop/ | No |
| firmware/ | No |
| docs/ | No |

The [backend verification workflow](../.github/workflows/backend.yml) runs Cargo formatting, Clippy, locked dependency tests and disposable PostgreSQL integration tests on backend changes. The [runtime configuration](backend/database/connection-pooling.md) uses `ROOMSENSE_DATABASE_URL`. Run the [migration procedure](backend/database/migration-guide.md) with the deployment owner before expecting `/api/v1/health/ready` to succeed. The following release stages remain deployment plans. Hosted ARM64 builds publish only after successful checks. The release identity combines the full commit SHA, immutable image digest and compatible configuration bundle. Serialized publication prevents an older build from replacing a newer server release; documentation-only commits do not invalidate an unchanged server build. Registry write permission belongs to the release job, and actions use reviewed commit SHA references.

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
| SSH | 22 | Authorized developers via Cloudflare One Client, individual Linux accounts |
| Cloudflare private route | 10.250.250.1/32 | SSH only; identity-based Gateway network policy |
| Axum HTTP | 8080 | Restricted access; not enabled by the SSH-only Cloudflare policy |
| PostgreSQL | 5432 | Internal Compose network |
| MQTT | 1883 / 8883 | Internal gateway and worker only. No direct Arduino access |

## Developer SSH access

RoomSense uses a remotely managed Cloudflare Tunnel named `roomsense-core`. The Raspberry Pi initiates an outbound connection through `cloudflared`, so no public IP, router port forwarding or domain purchase is required for private developer access.

### Connect from your computer

1. Install the latest stable [Cloudflare One Client (WARP)](https://developers.cloudflare.com/cloudflare-one/team-and-resources/devices/cloudflare-one-client/download/) for your operating system.
2. Open the client's Settings/Preferences → Account and select **Login with Cloudflare Zero Trust**.
3. Enter the actual Zero Trust team name supplied by the RoomSense administrator (not the Raspberry Pi hostname or the enrollment policy name).
4. Sign in with the email address authorized by the administrator and complete the one-time PIN verification.
5. Turn on the client and confirm it shows **Connected**.
6. Open Terminal or PowerShell and connect with your existing Linux username:

```bash
ssh YOUR_USERNAME@10.250.250.1
```

For example, `ssh stefan@10.250.250.1`. Authenticate with your assigned Linux credentials. Use individual SSH keys where configured; never share passwords, private keys or tunnel tokens. Cloudflare enrollment and Linux authentication are separate.

### Server and Cloudflare configuration

| Setting | Value |
|---|---|
| Hostname | `roomsense-core` |
| Virtual interface | `cf-roomsense` |
| Private static address | `10.250.250.1/32` |
| SSH destination | TCP 22 |
| Connector | `cloudflared` systemd service |
| Private CIDR route | `10.250.250.1/32` → `roomsense-core` tunnel |
| Device enrollment | RoomSense Developers; authorized email addresses; one-time PIN |
| Client service mode | Traffic and DNS |
| Split Tunnels | Include `10.250.250.1/32` and required authentication domains |
| Gateway | TCP proxy enabled |
| Network policy | Allow authorized team emails to destination TCP 22; then block remaining traffic to the same IP |

The virtual IP is independent of the Pi's physical Ethernet or Wi-Fi address. Persist the dummy interface in `/etc/netplan/99-roomsense-cloudflare.yaml`:

```yaml
network:
  version: 2
  dummy-devices:
    cf-roomsense:
      addresses:
        - 10.250.250.1/32
```

Validate network changes using `sudo netplan generate` and `sudo netplan try` while a local recovery connection is available. The Pi still requires working internet access. This private route does not publish the website, REST API, database or MQTT broker to the internet.

### Troubleshooting

On the developer computer, reconnect Cloudflare One Client after profile changes and run:

```bash
ssh -v -o ConnectTimeout=10 YOUR_USERNAME@10.250.250.1
```

A timeout suggests routing, tunnel or firewall problems; an authentication rejection indicates a Linux account or SSH credential problem. The administrator can verify the route, device profile and Gateway network logs in the Cloudflare dashboard, and check the Pi with:

```bash
ip -br addr show cf-roomsense
sudo ss -lntp | grep ':22'
sudo systemctl is-active cloudflared
sudo systemctl is-enabled cloudflared
```

The team reported successful Cloudflare connectivity on 2026-12-06; reboot persistence and individual developer access should be checked when needed. The actual organization name and credentials are distributed separately, not stored in this public repository.

The diagram and policies specify the selected design; they do not assert active deployment or branch protection. [System architecture](architecture.md) · [File architecture](file-architecture.md)
