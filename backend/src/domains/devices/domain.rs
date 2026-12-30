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
