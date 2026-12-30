use chrono::{DateTime, Utc};
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Reading {
    Valid(f64),
    Missing,
    Invalid,
}

pub struct Transmission {
    pub device: Uuid,
    pub message_id: String,
    pub schema_version: i32,
    pub payload_hash: Vec<u8>,
    pub observed_at: Option<DateTime<Utc>>,
    pub received_at: DateTime<Utc>,
    pub samples: Vec<(i16, Reading)>,
}

/// One atomic unit of intake, with a unique, deterministic channel order.
pub struct Envelope(Transmission);

impl Envelope {
    pub fn validate(mut input: Transmission) -> Option<Self> {
        if input.message_id.trim().is_empty()
            || input.payload_hash.is_empty()
            || input.schema_version <= 0
            // A future sample would hide current readings and prevent a move until its clock catches up.
            || input.observed_at.is_some_and(|at| at > input.received_at)
            || input.samples.is_empty()
            || input.samples.iter().any(|(channel, reading)| {
                *channel <= 0 || matches!(reading,Reading::Valid(value) if !value.is_finite())
            })
        {
            return None;
        }
        input.samples.sort_unstable_by_key(|(channel, _)| *channel);
        if input.samples.windows(2).any(|pair| pair[0].0 == pair[1].0) {
            return None;
        }
        Some(Self(input))
    }

    pub fn transmission(&self) -> &Transmission {
        &self.0
    }

    pub fn measured_at(&self) -> DateTime<Utc> {
        self.0.observed_at.unwrap_or(self.0.received_at)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn input(samples: Vec<(i16, Reading)>) -> Transmission {
        Transmission {
            device: Uuid::nil(),
            message_id: "boot-1".into(),
            schema_version: 1,
            payload_hash: vec![1],
            observed_at: None,
            received_at: DateTime::UNIX_EPOCH,
            samples,
        }
    }

    #[test]
    fn rejects_empty_nonfinite_and_repeated_channels() {
        for samples in [
            vec![],
            vec![(1, Reading::Valid(f64::NAN))],
            vec![(1, Reading::Missing), (1, Reading::Invalid)],
        ] {
            assert!(Envelope::validate(input(samples)).is_none());
        }
        let valid =
            Envelope::validate(input(vec![(2, Reading::Missing), (1, Reading::Valid(0.0))]))
                .unwrap();
        assert_eq!(valid.measured_at(), DateTime::UNIX_EPOCH);
        assert_eq!(valid.transmission().samples[0], (1, Reading::Valid(0.0)));
    }
}
