# RoomSense | Engineering reference

**Arduino sensor nodes · Rust decision support server · Flutter desktop application**

The [desktop prototype](../desktop/README.md) runs independently with a simulated session. The diagram shows the planned connection to the server.

RoomSense combines indoor environmental measurements, room facilities, availability and individual preferences into an explainable room ranking.

```mermaid
flowchart LR
    A["Arduino<br/>Sense"] --> B["Raspberry Pi / Rust<br/>Understand and rank"]
    B <-->|REST| C["Desktop<br/>Explore and monitor"]
```

| Reference | Contents |
|---|---|
| [System architecture](architecture.md) | Component boundaries, communication interfaces, measurement lifecycle, decision engine and desktop |
| [Technology stack](technologies.md) | Selected tools, their responsibilities and engineering tradeoffs |
| [File architecture](file-architecture.md) | Monorepo layout, Rust modules and production filesystem |
| [Data and API contracts](contracts.md) | MQTT payloads, database entities and REST endpoints |
| [Identity and Access](backend/identity/README.md) | Human sessions, authorization, password recovery, firmware authentication and security review |
| [Backend database](backend/database/README.md) | PostgreSQL schemas, SQLx migrations, integrity tests, telemetry storage and maintenance |
| [Production and deployment](deployment.md) | Docker topology, protected main, release pipeline and verified host baseline |

**Scope:** v1 architecture and interface design. Verified host facts are identified in the deployment reference. Architecture diagrams describe selected system topology, not a live-service inventory.
