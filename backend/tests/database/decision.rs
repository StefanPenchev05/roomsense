use super::repositories::fixture;
use anyhow::Result;
use roomsense_backend::{
    application::PersistenceError,
    domains::decision::{
        application::Snapshot,
        domain::{Candidate, Criterion, Evaluation, Outcome, RoomResult},
    },
};
use serde_json::json;
use sqlx::Executor;
use uuid::Uuid;

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn recommendation_evidence_commits_only_with_all_criterion_results() -> Result<()> {
    let (state, mut db) = fixture("evidence").await?;
    let recommendations = &state.services()?.recommendations;
    db.execute("
        INSERT INTO preferences.profiles(user_id,name) SELECT id,'Test' FROM identity.users WHERE first_name='Ada';
        INSERT INTO preferences.profile_versions(profile_id,user_id,version,student_count,minimum_capacity,published_at)
            SELECT id,user_id,1,1,1,now() FROM preferences.profiles;
        INSERT INTO decision.comfort_profiles(name) VALUES ('Test');
        INSERT INTO decision.comfort_profile_versions(comfort_profile_id,version,published_at)
            SELECT id,1,now() FROM decision.comfort_profiles;
        INSERT INTO decision.safety_rule_versions(version,rules) VALUES (1,'{\"fixture\":true}');
    ").await?;
    let (owner,teaching_version,comfort_version,safety_version,first,second):(Uuid,Uuid,Uuid,Uuid,Uuid,Uuid) =
        sqlx::query_as("SELECT p.user_id,p.id,c.id,s.id,
                        (SELECT id FROM rooms.rooms WHERE code='A'),(SELECT id FROM rooms.rooms WHERE code='B')
                        FROM preferences.profile_versions p CROSS JOIN decision.comfort_profile_versions c
                        CROSS JOIN decision.safety_rule_versions s").fetch_one(&mut db).await?;
    let evaluation = |channel| Evaluation {
        owner,
        teaching_version,
        comfort_version,
        safety_version,
        algorithm: "test".into(),
        duration_ms: 2,
        evaluated_at: chrono::DateTime::UNIX_EPOCH,
        consistency_ratio: Some(0.0),
        outcome: Outcome::Completed(vec![
            Candidate {
                room: first,
                result: RoomResult::Ranked {
                    rank: 1,
                    score: 0.8,
                },
                criteria: vec![Criterion {
                    channel,
                    weight: 1.0,
                    compliance: 0.8,
                    contribution: 0.8,
                }],
            },
            Candidate {
                room: second,
                result: RoomResult::Excluded {
                    reasons: vec!["missing".into()],
                },
                criteria: vec![],
            },
        ]),
    };
    let snapshot = || {
        Snapshot::new(
            1,
            json!({"rooms":[first.to_string(),second.to_string()],"measurements":[21.0],"availability":[]}),
        )
        .unwrap()
    };
    assert!(Snapshot::new(1, json!({})).is_none());
    assert_eq!(
        recommendations.record(evaluation(30000), snapshot()).await,
        Err(PersistenceError::InvalidReference)
    );
    let empty: bool = sqlx::query_scalar(
        "SELECT NOT EXISTS(SELECT FROM decision.recommendation_runs)
        AND NOT EXISTS(SELECT FROM decision.recommendation_input_snapshots)
        AND NOT EXISTS(SELECT FROM decision.recommendation_room_scores)",
    )
    .fetch_one(&mut db)
    .await?;
    assert!(empty);
    let id = recommendations.record(evaluation(1), snapshot()).await?;
    let counts: (i64, i64, i64) = sqlx::query_as(
        "SELECT (SELECT count(*) FROM decision.recommendation_input_snapshots WHERE run_id=$1),
        (SELECT count(*) FROM decision.recommendation_room_scores WHERE run_id=$1),
        (SELECT count(*) FROM decision.recommendation_criterion_results WHERE run_id=$1)",
    )
    .bind(id)
    .fetch_one(&mut db)
    .await?;
    assert_eq!(counts, (1, 2, 1));
    state.close().await;
    Ok(())
}
