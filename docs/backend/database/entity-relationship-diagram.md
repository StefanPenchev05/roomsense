# Entity relationships

Each detailed view expands keys for one domain. Boxes from neighbouring domains show the referenced keys. A circle marks optional participation, a bar means one and a fork means many. PK and FK on the same attribute indicate a shared key. The [dictionary](data-dictionary.md) gives exact composite groupings and deletion rules.

## Across domains

This selection follows a teacher, a room and its historical readings into an evaluation. Snapshot evidence includes calendar results and telemetry by value. Those copies intentionally have no foreign key to an expiring observation or mutable event.

```mermaid
erDiagram
    USERS ||--o{ PROFILES : owns
    PROFILES ||--o{ PROFILE_VERSIONS : publishes
    PROFILE_VERSIONS ||--o{ RECOMMENDATION_RUNS : informs
    RECOMMENDATION_RUNS ||--o{ RECOMMENDATION_ROOM_SCORES : evaluates
    ROOMS ||--o{ RECOMMENDATION_ROOM_SCORES : receives
    ROOMS ||--o{ ROOM_CALENDARS : maps
    ROOMS ||--o{ ALERTS : affects
    ROOMS ||--o{ DEVICE_ASSIGNMENTS : hosts
    DEVICES ||--o{ DEVICE_ASSIGNMENTS : moves
    DEVICE_ASSIGNMENTS ||--o{ INGESTED_MESSAGES : locates
    INGESTED_MESSAGES ||--o{ MEASUREMENTS : contains
```

## Accounts and grants

```mermaid
erDiagram
    USERS["identity.users"] {
        uuid id PK
    }
    ROLES["identity.roles"] {
        uuid id PK
    }
    USER_ROLES["identity.user_roles"] {
        uuid user_id PK, FK
        uuid role_id PK, FK
    }
    SESSIONS["identity.sessions"] {
        uuid id PK
        uuid user_id FK
    }
    PASSWORD_RESET_TOKENS["identity.password_reset_tokens"] {
        uuid id PK
        uuid user_id FK "indexed while unused"
        bytea token_hash UK
        timestamptz used_at
    }
    USERS ||--o{ USER_ROLES : user
    ROLES ||--o{ USER_ROLES : role
    USERS ||--o{ SESSIONS : user
    USERS ||--o{ PASSWORD_RESET_TOKENS : user
```

## Buildings and facilities

```mermaid
erDiagram
    BUILDINGS["rooms.buildings"] {
        uuid id PK
    }
    ROOMS["rooms.rooms"] {
        uuid id PK
        uuid building_id FK
    }
    FACILITIES["rooms.facilities"] {
        uuid id PK
    }
    ROOM_FACILITIES["rooms.room_facilities"] {
        uuid room_id PK, FK
        uuid facility_id PK, FK
    }
    BUILDINGS ||--o{ ROOMS : building
    ROOMS ||--o{ ROOM_FACILITIES : room
    FACILITIES ||--o{ ROOM_FACILITIES : facility
```

## Devices and deployments

```mermaid
erDiagram
    DEVICES["devices.devices"] {
        uuid id PK
    }
    DEVICE_CREDENTIALS["devices.device_credentials"] {
        uuid id PK
        uuid device_id FK
    }
    DEVICE_ASSIGNMENTS["devices.device_assignments"] {
        uuid id PK
        uuid device_id FK
        uuid room_id FK
    }
    DEVICE_ACTIVITY["devices.device_activity"] {
        uuid device_id PK, FK
    }
    ROOMS["rooms.rooms"] {
        uuid id PK
    }
    DEVICES ||--o{ DEVICE_CREDENTIALS : device
    DEVICES ||--o{ DEVICE_ASSIGNMENTS : device
    ROOMS ||--o{ DEVICE_ASSIGNMENTS : room
    DEVICES ||--o| DEVICE_ACTIVITY : device
```

## Messages and observations

```mermaid
erDiagram
    MEASUREMENT_TYPES["telemetry.measurement_types"] {
        smallint id PK
    }
    INGESTED_MESSAGES["telemetry.ingested_messages"] {
        uuid device_id PK
        text message_id PK
        uuid assignment_id FK
        uuid room_id
        timestamptz measured_at
        timestamptz received_at
    }
    MEASUREMENTS["telemetry.measurements"] {
        timestamptz measured_at PK, FK
        uuid device_id PK, FK
        uuid room_id FK
        text message_id PK, FK
        smallint measurement_type_id PK, FK
        timestamptz received_at FK
    }
    LATEST_MEASUREMENTS["telemetry.latest_measurements"] {
        uuid device_id PK, FK
        smallint measurement_type_id PK, FK
        uuid room_id FK
        text message_id FK
        timestamptz measured_at FK
        timestamptz received_at FK
    }
    DEVICE_ASSIGNMENTS["devices.device_assignments"] {
        uuid id PK
    }
    DEVICE_ASSIGNMENTS ||--o{ INGESTED_MESSAGES : assignment
    INGESTED_MESSAGES ||--o{ MEASUREMENTS : message
    MEASUREMENT_TYPES ||--o{ MEASUREMENTS : type
    INGESTED_MESSAGES ||--o{ LATEST_MEASUREMENTS : message
    MEASUREMENT_TYPES ||--o{ LATEST_MEASUREMENTS : type
```

The two message references also include room, device time and reception time. A trigger checks the original device, room and time against the assignment. The logical raw table represents every weekly child.

## Room statistics

```mermaid
erDiagram
    MEASUREMENT_HOURLY["telemetry.measurement_hourly"] {
        uuid room_id PK, FK
        smallint measurement_type_id PK, FK
        timestamptz bucket_start PK
    }
    MEASUREMENT_DAILY["telemetry.measurement_daily"] {
        uuid room_id PK, FK
        smallint measurement_type_id PK, FK
        timestamptz bucket_start PK
    }
    ROOMS["rooms.rooms"] {
        uuid id PK
    }
    MEASUREMENT_TYPES["telemetry.measurement_types"] {
        smallint id PK
    }
    ROOMS ||--o{ MEASUREMENT_HOURLY : room
    MEASUREMENT_TYPES ||--o{ MEASUREMENT_HOURLY : type
    ROOMS ||--o{ MEASUREMENT_DAILY : room
    MEASUREMENT_TYPES ||--o{ MEASUREMENT_DAILY : type
```

## Teaching profiles and AHP

```mermaid
erDiagram
    PROFILES["preferences.profiles"] {
        uuid id PK
        uuid user_id FK
    }
    PROFILE_VERSIONS["preferences.profile_versions"] {
        uuid id PK
        uuid profile_id FK
        uuid user_id FK
    }
    ENVIRONMENTAL_TARGETS["preferences.environmental_targets"] {
        uuid profile_version_id PK, FK
        smallint measurement_type_id PK, FK
    }
    REQUIRED_FACILITIES["preferences.required_facilities"] {
        uuid profile_version_id PK, FK
        uuid facility_id PK, FK
    }
    LOCATION_PREFERENCES["preferences.location_preferences"] {
        uuid id PK
        uuid profile_version_id FK
        uuid building_id FK
    }
    SCHEDULE_PREFERENCES["preferences.schedule_preferences"] {
        uuid profile_version_id PK, FK
    }
    AHP_CRITERIA["preferences.ahp_criteria"] {
        uuid profile_version_id PK, FK
        smallint measurement_type_id PK, FK
    }
    AHP_COMPARISONS["preferences.ahp_comparisons"] {
        uuid profile_version_id PK, FK
        smallint first_criterion_id PK, FK
        smallint second_criterion_id PK, FK
    }
    USERS["identity.users"] {
        uuid id PK
    }
    MEASUREMENT_TYPES["telemetry.measurement_types"] {
        smallint id PK
    }
    FACILITIES["rooms.facilities"] {
        uuid id PK
    }
    BUILDINGS["rooms.buildings"] {
        uuid id PK
    }
    USERS ||--o{ PROFILES : user
    PROFILES ||--o{ PROFILE_VERSIONS : profile
    PROFILE_VERSIONS ||--o{ ENVIRONMENTAL_TARGETS : version
    MEASUREMENT_TYPES ||--o{ ENVIRONMENTAL_TARGETS : type
    PROFILE_VERSIONS ||--o{ REQUIRED_FACILITIES : version
    FACILITIES ||--o{ REQUIRED_FACILITIES : facility
    PROFILE_VERSIONS ||--o{ LOCATION_PREFERENCES : version
    BUILDINGS |o--o{ LOCATION_PREFERENCES : building
    PROFILE_VERSIONS ||--o| SCHEDULE_PREFERENCES : version
    PROFILE_VERSIONS ||--o{ AHP_CRITERIA : version
    MEASUREMENT_TYPES ||--o{ AHP_CRITERIA : type
    AHP_CRITERIA ||--o{ AHP_COMPARISONS : first
    AHP_CRITERIA ||--o{ AHP_COMPARISONS : second
```

Each comparison points twice to criteria in the same version. Both links share `profile_version_id`. The owner participates in the profile reference.

## Comfort and safety policy

```mermaid
erDiagram
    COMFORT_PROFILES["decision.comfort_profiles"] {
        uuid id PK
    }
    COMFORT_PROFILE_VERSIONS["decision.comfort_profile_versions"] {
        uuid id PK
        uuid comfort_profile_id FK
    }
    COMFORT_PROFILE_CRITERIA["decision.comfort_profile_criteria"] {
        uuid comfort_profile_version_id PK, FK
        smallint measurement_type_id PK, FK
    }
    SAFETY_RULE_VERSIONS["decision.safety_rule_versions"] {
        uuid id PK
    }
    MEASUREMENT_TYPES["telemetry.measurement_types"] {
        smallint id PK
    }
    COMFORT_PROFILES ||--o{ COMFORT_PROFILE_VERSIONS : profile
    COMFORT_PROFILE_VERSIONS ||--o{ COMFORT_PROFILE_CRITERIA : version
    MEASUREMENT_TYPES ||--o{ COMFORT_PROFILE_CRITERIA : type
```

## Recommendation evidence

```mermaid
erDiagram
    RECOMMENDATION_RUNS["decision.recommendation_runs"] {
        uuid id PK
        uuid user_id FK
        uuid profile_version_id FK
        uuid comfort_profile_version_id FK
        uuid safety_rule_version_id FK
    }
    RECOMMENDATION_ROOM_SCORES["decision.recommendation_room_scores"] {
        uuid run_id PK, FK
        uuid room_id PK, FK
    }
    RECOMMENDATION_CRITERION_RESULTS["decision.recommendation_criterion_results"] {
        uuid run_id PK, FK
        uuid room_id PK, FK
        smallint measurement_type_id PK, FK
    }
    RECOMMENDATION_INPUT_SNAPSHOTS["decision.recommendation_input_snapshots"] {
        uuid run_id PK, FK
    }
    PROFILE_VERSIONS["preferences.profile_versions"] {
        uuid id PK
        uuid user_id FK
    }
    COMFORT_PROFILE_VERSIONS["decision.comfort_profile_versions"] {
        uuid id PK
    }
    SAFETY_RULE_VERSIONS["decision.safety_rule_versions"] {
        uuid id PK
    }
    ROOMS["rooms.rooms"] {
        uuid id PK
    }
    MEASUREMENT_TYPES["telemetry.measurement_types"] {
        smallint id PK
    }
    PROFILE_VERSIONS ||--o{ RECOMMENDATION_RUNS : profile_owner
    COMFORT_PROFILE_VERSIONS ||--o{ RECOMMENDATION_RUNS : comfort
    SAFETY_RULE_VERSIONS ||--o{ RECOMMENDATION_RUNS : safety
    RECOMMENDATION_RUNS ||--o{ RECOMMENDATION_ROOM_SCORES : run
    ROOMS ||--o{ RECOMMENDATION_ROOM_SCORES : room
    RECOMMENDATION_ROOM_SCORES ||--o{ RECOMMENDATION_CRITERION_RESULTS : score
    MEASUREMENT_TYPES ||--o{ RECOMMENDATION_CRITERION_RESULTS : type
    RECOMMENDATION_RUNS ||--o| RECOMMENDATION_INPUT_SNAPSHOTS : run
```

## Rules and incidents

```mermaid
erDiagram
    RULES["alerts.rules"] {
        uuid id PK
    }
    RULE_VERSIONS["alerts.rule_versions"] {
        uuid rule_id PK, FK
        integer version PK
        uuid room_id FK
        smallint measurement_type_id FK
    }
    ALERTS["alerts.alerts"] {
        uuid id PK
        uuid rule_id FK
        integer rule_version FK
        uuid room_id FK
    }
    ACKNOWLEDGEMENTS["alerts.acknowledgements"] {
        uuid alert_id PK, FK
        uuid user_id PK, FK
    }
    ROOMS["rooms.rooms"] {
        uuid id PK
    }
    MEASUREMENT_TYPES["telemetry.measurement_types"] {
        smallint id PK
    }
    USERS["identity.users"] {
        uuid id PK
    }
    RULES ||--o{ RULE_VERSIONS : rule
    ROOMS |o--o{ RULE_VERSIONS : room
    MEASUREMENT_TYPES ||--o{ RULE_VERSIONS : type
    RULE_VERSIONS ||--o{ ALERTS : version
    ROOMS ||--o{ ALERTS : room
    ALERTS ||--o{ ACKNOWLEDGEMENTS : alert
    USERS ||--o{ ACKNOWLEDGEMENTS : user
```

## Provider reservations

```mermaid
erDiagram
    CALENDAR_SOURCES["availability.calendar_sources"] {
        uuid id PK
    }
    ROOM_CALENDARS["availability.room_calendars"] {
        uuid id PK
        uuid source_id FK
        uuid room_id FK
    }
    CALENDAR_EVENTS["availability.calendar_events"] {
        uuid id PK
        uuid calendar_id FK
    }
    SYNC_STATE["availability.sync_state"] {
        uuid calendar_id PK, FK
    }
    ROOMS["rooms.rooms"] {
        uuid id PK
    }
    CALENDAR_SOURCES ||--o{ ROOM_CALENDARS : source
    ROOMS ||--o{ ROOM_CALENDARS : room
    ROOM_CALENDARS ||--o{ CALENDAR_EVENTS : calendar
    ROOM_CALENDARS ||--o| SYNC_STATE : calendar
```
