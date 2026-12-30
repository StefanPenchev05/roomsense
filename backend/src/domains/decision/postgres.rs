use sqlx::{PgPool, Postgres, QueryBuilder};
use uuid::Uuid;

use super::{
    application::{RecommendationRepository, Snapshot},
    domain::{Outcome, RecommendationRun, RoomResult},
};
use crate::application::Result;

pub struct PgRecommendations(pub(crate) PgPool);

impl RecommendationRepository for PgRecommendations {
    async fn save(&self, run: &RecommendationRun, snapshot: &Snapshot) -> Result<Uuid> {
        let eval = run.evaluation();
        let (status, rooms) = match &eval.outcome {
            Outcome::Completed(candidates) => ("completed", candidates.as_slice()),
            Outcome::Failed => ("failed", &[][..]),
        };
        let mut tx = self.0.begin().await?;
        let run_id: Uuid = sqlx::query_scalar(
            "INSERT INTO decision.recommendation_runs
             (user_id,profile_version_id,comfort_profile_version_id,safety_rule_version_id,
              algorithm_version,evaluated_at,status,duration_ms,consistency_ratio)
             VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING id",
        )
        .bind(eval.owner)
        .bind(eval.teaching_version)
        .bind(eval.comfort_version)
        .bind(eval.safety_version)
        .bind(&eval.algorithm)
        .bind(eval.evaluated_at)
        .bind(status)
        .bind(eval.duration_ms)
        .bind(eval.consistency_ratio)
        .fetch_one(&mut *tx)
        .await?;

        sqlx::query(
            "INSERT INTO decision.recommendation_input_snapshots (run_id,schema_version,inputs)
                     VALUES ($1,$2,$3)",
        )
        .bind(run_id)
        .bind(snapshot.version)
        .bind(&snapshot.inputs)
        .execute(&mut *tx)
        .await?;

        if !rooms.is_empty() {
            let mut scores = QueryBuilder::<Postgres>::new(
                "INSERT INTO decision.recommendation_room_scores
                 (run_id,room_id,eligible,rank,score,exclusion_reasons) ",
            );
            scores.push_values(rooms, |mut row, candidate| {
                let (rank, score, reasons) = match &candidate.result {
                    RoomResult::Ranked { rank, score } => (Some(*rank), Some(*score), &[][..]),
                    RoomResult::Excluded { reasons } => (None, None, reasons.as_slice()),
                };
                row.push_bind(run_id)
                    .push_bind(candidate.room)
                    .push_bind(rank.is_some())
                    .push_bind(rank)
                    .push_bind(score)
                    .push_bind(reasons);
            });
            scores.build().persistent(false).execute(&mut *tx).await?;
        }
        let terms = rooms
            .iter()
            .flat_map(|candidate| {
                candidate
                    .criteria
                    .iter()
                    .map(move |term| (candidate.room, term))
            })
            .collect::<Vec<_>>();
        if !terms.is_empty() {
            let mut criteria = QueryBuilder::<Postgres>::new(
                "INSERT INTO decision.recommendation_criterion_results
                 (run_id,room_id,measurement_type_id,weight,compliance,contribution) ",
            );
            criteria.push_values(terms, |mut row, (room, term)| {
                row.push_bind(run_id)
                    .push_bind(room)
                    .push_bind(term.channel)
                    .push_bind(term.weight)
                    .push_bind(term.compliance)
                    .push_bind(term.contribution);
            });
            criteria.build().persistent(false).execute(&mut *tx).await?;
        }
        tx.commit().await?;
        Ok(run_id)
    }
}
