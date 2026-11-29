# Protected main and automatic Raspberry Pi delivery

Status: design only. No live workflow, registry credentials, branch rules or Pi services installed by this document.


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

The diagram represents the target production environment, not yet deployed services. PostgreSQL stays on the internal network; API and MQTT exposure will be restricted to intended clients. The Pi initiates outbound registry connections.

### Verified host baseline (2026-11-29)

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

Source: team-provided terminal output. ARM64 container execution is verified; production directory setup, daemon boot enablement, application containers, branch protection and CI/CD activation still require confirmation.


## Workflow
Feature branch -> PR -> hosted CI -> review -> protected main -> hosted ARM image build -> immutable GHCR image -> release pointer -> Pi outbound pull -> health check -> promote or roll back.

Use GitHub-hosted CI, not a persistent self-hosted runner on the production Pi, especially because the repository is public. Untrusted PR code must never execute on the production machine. No router port forwarding or inbound webhook required. Pi polls a release pointer every 60 seconds using a systemd timer, rather than receiving a direct GitHub push. Alternative: hosted runner with tightly scoped Tailscale identity and SSH, only if instant delivery is necessary.

## Branch policy
Repository Settings -> Rules -> Rulesets -> New branch ruleset targeting main. Active: require pull request, at least one approval, dismiss stale approvals, require conversation resolution, require status check server-ci (once it exists), block deletion and force pushes, restrict bypass. Protect workflows and infrastructure through CODEOWNERS once team identities are known. Do not configure a required check until it exists and runs for every PR; docs-only PRs must receive a successful check too. No direct development on Pi production checkout. Reviewers must inspect deployment scripts and migrations.

## CI and release design
PR workflow always runs, with path detection inside jobs. On server changes run cargo fmt --all -- --check, cargo clippy --locked --all-targets -- -D warnings, cargo test --locked, and PostgreSQL integration tests. On irrelevant changes return successful required check. Release workflow triggers on push to main with server/, shared/, infrastructure/, and server workflow paths; docs/desktop/firmware-only commits do not deploy. If root build config is introduced add it to filters. Use contents:read; grant packages:write only to release job. Pin actions to reviewed commit SHAs. Serialize releases so stale builds cannot overwrite newer pointers; publish only successful builds from current main. Validate native ARM64 image, tag with full commit SHA and use digest for deployment. Registry tag stable is a release pointer, not a reproducible identity. Build and publish compatible Compose/config bundle as part of release when infrastructure changes; validate before applying. Do not publish until tests pass. Never bake secrets into images.

## Pi layout
```text
/opt/roomsense/                # deployment config, root-controlled
/etc/roomsense/                # restricted environment and credentials
/var/lib/roomsense/            # state, release metadata and backups
```
Use dedicated service/deployment identity, not personal accounts. Docker access is effectively root; restrict deployment identity and protect scripts. Bind PostgreSQL to internal Compose network, API to intended LAN/tailnet interface or firewall, MQTT to intended devices only, with authentication and topic ACLs. Tailscale is already used for teammate access. Use named persistent volumes, restart policies, log rotation and health checks. Store database and broker credentials outside Git. Public GHCR image can be pulled anonymously; private packages need narrowly scoped read-only credentials.

## Rollout algorithm
1. Verify architecture (uname -m, dpkg --print-architecture), disk, Docker/Compose and connectivity.
2. Timer invokes a trusted, root-owned deployment script with a lock (flock); fetch approved release manifest and verify image digest/config identity. Skip unchanged release.
3. Pull candidate image; preserve last known-good image digest/config and database backup when migrations require it.
4. Validate Compose and run compatible migrations; replace API service without deleting volumes. Check readiness and expected release SHA with bounded retries.
5. On success save deployed SHA/digest; on failure restore previous compatible image/config and log/alert. Database migrations must be backward-compatible or have a separately tested restore plan; binary rollback alone is insufficient.
6. Retry transient network failures next timer tick. Never run docker compose down -v or automatic destructive migration.

## Activation checklist
- Implement server and Dockerfile, Compose and health endpoints.
- Add CI/release workflows; verify successful hosted builds.
- Enable branch rules and required check.
- Confirm Pi OS/architecture, install Docker and configure runtime credentials.
- Install deployment script and systemd service/timer; test manual invocation.
- Merge a harmless server change and confirm release SHA on Pi.
- Merge docs-only change and confirm no redeploy.
- Simulate failed readiness and verify rollback, persistence and logs.

Useful checks: systemctl list-timers, journalctl -u roomsense-deploy.service, docker compose ps, curl --fail http://127.0.0.1:8080/health/ready (adjust to actual binding). Do not assume these services exist yet.

References: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets ; https://docs.github.com/en/actions ; https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry ; https://docs.docker.com/compose/ ; https://tailscale.com/kb/
