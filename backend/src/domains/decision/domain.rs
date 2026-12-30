use chrono::{DateTime, Utc};
use std::collections::HashSet;
use uuid::Uuid;

pub struct Evaluation {
    pub owner: Uuid,
    pub teaching_version: Uuid,
    pub comfort_version: Uuid,
    pub safety_version: Uuid,
    pub algorithm: String,
    pub evaluated_at: DateTime<Utc>,
    pub duration_ms: i32,
    pub consistency_ratio: Option<f64>,
    pub outcome: Outcome,
}

pub enum Outcome {
    Completed(Vec<Candidate>),
    Failed,
}

pub struct Candidate {
    pub room: Uuid,
    pub result: RoomResult,
    pub criteria: Vec<Criterion>,
}

pub enum RoomResult {
    Ranked { rank: i32, score: f64 },
    Excluded { reasons: Vec<String> },
}

pub struct Criterion {
    pub channel: i16,
    pub weight: f64,
    pub compliance: f64,
    pub contribution: f64,
}

impl Criterion {
    fn valid(&self) -> bool {
        self.channel > 0
            && [self.weight, self.compliance, self.contribution]
                .iter()
                .all(|n| (0.0..=1.0).contains(n))
    }
}

/// Structurally valid terminal evaluation. The decision engine owns the mathematics.
pub struct RecommendationRun(Evaluation);

impl RecommendationRun {
    pub fn validate(evaluation: Evaluation) -> Option<Self> {
        if evaluation.algorithm.trim().is_empty()
            || evaluation.duration_ms < 0
            || evaluation
                .consistency_ratio
                .is_some_and(|r| !r.is_finite() || r < 0.0)
        {
            return None;
        }
        let mut rooms = HashSet::new();
        let mut ranks = HashSet::new();
        if let Outcome::Completed(candidates) = &evaluation.outcome {
            for candidate in candidates {
                let mut channels = HashSet::new();
                if !rooms.insert(candidate.room)
                    || candidate
                        .criteria
                        .iter()
                        .any(|c| !c.valid() || !channels.insert(c.channel))
                {
                    return None;
                }
                let valid = match &candidate.result {
                    RoomResult::Ranked { rank, score } => {
                        *rank > 0 && ranks.insert(*rank) && (0.0..=1.0).contains(score)
                    }
                    RoomResult::Excluded { reasons } => {
                        !reasons.is_empty() && reasons.iter().all(|r| !r.trim().is_empty())
                    }
                };
                if !valid {
                    return None;
                }
            }
        }
        Some(Self(evaluation))
    }
    pub fn evaluation(&self) -> &Evaluation {
        &self.0
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn criterion_rejects_nonfinite_and_out_of_range_terms() {
        for weight in [f64::NAN, -0.01, 1.1] {
            assert!(
                !Criterion {
                    channel: 1,
                    weight,
                    compliance: 1.0,
                    contribution: 0.5
                }
                .valid()
            );
        }
    }
}
