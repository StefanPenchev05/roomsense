use chrono::{DateTime, Utc};
use uuid::Uuid;

#[derive(Debug, PartialEq, Eq)]
pub struct Assignment {
    id: Uuid,
    device: Uuid,
    room: Uuid,
    start: DateTime<Utc>,
    end: Option<DateTime<Utc>>,
}

impl Assignment {
    pub fn restore(
        id: Uuid,
        device: Uuid,
        room: Uuid,
        start: DateTime<Utc>,
        end: Option<DateTime<Utc>>,
    ) -> Option<Self> {
        if end.is_some_and(|until| until <= start) {
            return None;
        }
        Some(Self {
            id,
            device,
            room,
            start,
            end,
        })
    }

    pub fn id(&self) -> Uuid {
        self.id
    }
    pub fn device(&self) -> Uuid {
        self.device
    }
    pub fn room(&self) -> Uuid {
        self.room
    }
    pub fn can_close_at(&self, at: DateTime<Utc>) -> bool {
        self.end.is_none() && self.start < at
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn an_open_placement_cannot_end_at_its_start() {
        let t = DateTime::UNIX_EPOCH;
        let id = Uuid::nil();
        assert!(Assignment::restore(id, id, id, t, Some(t)).is_none());
        assert!(
            !Assignment::restore(id, id, id, t, None)
                .unwrap()
                .can_close_at(t)
        );
    }
}

/// Authenticated registry identity. Firmware uses the external serial, never the DB key.
pub struct DevicePrincipal {
    pub(super) id: Uuid,
    pub(super) serial: String,
}

impl DevicePrincipal {
    pub fn id(&self) -> Uuid {
        self.id
    }
    pub fn serial(&self) -> &str {
        &self.serial
    }
    pub fn allows_telemetry(&self, claimed: &str) -> bool {
        claimed == self.serial
    }
}

pub struct Credential {
    pub id: Uuid,
    pub created_at: DateTime<Utc>,
    pub expires_at: Option<DateTime<Utc>>,
    pub revoked_at: Option<DateTime<Utc>>,
}

impl Credential {
    pub fn active_at(&self, now: DateTime<Utc>) -> bool {
        self.created_at <= now
            && self.revoked_at.is_none()
            && self.expires_at.is_none_or(|end| now < end)
    }
}

#[cfg(test)]
mod credential_tests {
    use super::*;
    #[test]
    fn credentials_and_claims_are_scoped() {
        let t = DateTime::UNIX_EPOCH;
        let mut c = Credential {
            id: Uuid::nil(),
            created_at: t,
            expires_at: None,
            revoked_at: None,
        };
        assert!(c.active_at(t));
        c.expires_at = Some(t);
        assert!(!c.active_at(t));
        c.expires_at = None;
        c.revoked_at = Some(t);
        assert!(!c.active_at(t));
        let p = DevicePrincipal {
            id: Uuid::nil(),
            serial: "unit-01".into(),
        };
        assert!(p.allows_telemetry("unit-01"));
        assert!(!p.allows_telemetry("UNIT-01"));
    }
}
