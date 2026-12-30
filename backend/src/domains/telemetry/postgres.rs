use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

use super::{
    application::{CurrentReading, MeasurementRepository, Receipt, RoomReadings},
    domain::{Envelope, Reading},
};
use crate::application::{PersistenceError, Result};

#[derive(Clone)]
pub struct PgMeasurements(pub(crate) PgPool);

impl MeasurementRepository for PgMeasurements {
    async fn persist(&self, envelope: &Envelope) -> Result<Receipt> {
        let event = envelope.transmission();
        let measured_at = envelope.measured_at();
        let source = if event.observed_at.is_some() {
            "device"
        } else {
            "server"
        };
        let mut tx = self.0.begin().await?;
        // Never trust a client-supplied room. The assignment trigger locks the matched interval.
        // Identical retries can race on either the primary key or the full origin index.
        // Let both arbitrate, then verify the winning digest by device and message ID.
        let room: Option<Uuid> = sqlx::query_scalar(
            "INSERT INTO telemetry.ingested_messages
                (device_id,message_id,assignment_id,room_id,schema_version,payload_hash,measured_at,time_source,received_at)
             SELECT device_id,$2,id,room_id,$3,$4,$5,$6,$7
             FROM devices.device_assignments
             WHERE device_id=$1 AND tstzrange(assigned_from,assigned_until,'[)') @> $5::timestamptz
             ON CONFLICT DO NOTHING RETURNING room_id"
        ).bind(event.device).bind(&event.message_id).bind(event.schema_version)
         .bind(&event.payload_hash).bind(measured_at).bind(source).bind(event.received_at)
         .fetch_optional(&mut *tx).await?;

        let Some(room) = room else {
            // A new Read Committed snapshot sees the winner of a concurrent unique-key race.
            let prior: Option<(i32, Vec<u8>)> = sqlx::query_as(
                "SELECT schema_version,payload_hash FROM telemetry.ingested_messages
                 WHERE device_id=$1 AND message_id=$2",
            )
            .bind(event.device)
            .bind(&event.message_id)
            .fetch_optional(&mut *tx)
            .await?;
            tx.rollback().await?;
            return match prior {
                Some((version, digest))
                    if version == event.schema_version && digest == event.payload_hash =>
                {
                    Ok(Receipt::Duplicate)
                }
                Some(_) => Err(PersistenceError::Conflict),
                None => Err(PersistenceError::InvalidReference),
            };
        };

        let mut channels = Vec::with_capacity(event.samples.len());
        let mut values = Vec::with_capacity(event.samples.len());
        let mut qualities = Vec::with_capacity(event.samples.len());
        for (channel, sample) in &event.samples {
            let (value, quality) = match sample {
                Reading::Valid(number) => (Some(*number), "valid"),
                Reading::Missing => (None, "missing"),
                Reading::Invalid => (None, "invalid"),
            };
            channels.push(*channel);
            values.push(value);
            qualities.push(quality);
        }

        // RETURNING makes the projection use exactly the persisted values. Consistent key
        // order avoids acquiring the same set of projection locks in opposite orders.
        sqlx::query(
            "WITH inserted AS (
                INSERT INTO telemetry.measurements
                    (device_id,room_id,message_id,measured_at,received_at,measurement_type_id,value,quality)
                SELECT $1,$2,$3,$4,$5,channel,value,quality
                FROM unnest($6::smallint[], $7::double precision[], $8::text[]) AS s(channel,value,quality)
                RETURNING device_id,measurement_type_id,room_id,message_id,value,quality,measured_at,received_at
             )
             INSERT INTO telemetry.latest_measurements AS current_sample
                (device_id,measurement_type_id,room_id,message_id,value,quality,measured_at,received_at)
             SELECT * FROM inserted ORDER BY measurement_type_id
             ON CONFLICT (device_id,measurement_type_id) DO UPDATE SET
                (room_id,message_id,value,quality,measured_at,received_at) =
                (excluded.room_id,excluded.message_id,excluded.value,excluded.quality,excluded.measured_at,excluded.received_at)
             WHERE (excluded.measured_at,excluded.message_id) > (current_sample.measured_at,current_sample.message_id)"
        ).bind(event.device).bind(room).bind(&event.message_id).bind(measured_at).bind(event.received_at)
         .bind(channels).bind(values).bind(qualities).execute(&mut *tx).await
         .map_err(|error| {
            // PostgreSQL reports an unroutable partition as a check violation on the parent.
            if error.as_database_error().is_some_and(|db| db.code().as_deref()==Some("23514")
                && db.table()==Some("measurements") && db.constraint().is_none()) {
                PersistenceError::Incompatible
            } else { error.into() }
         })?;
        tx.commit().await?;
        Ok(Receipt::Stored { room })
    }
}

#[derive(sqlx::FromRow)]
struct LatestRow {
    device_id: Uuid,
    measurement_type_id: i16,
    measured_at: DateTime<Utc>,
    value: Option<f64>,
    quality: String,
}

impl TryFrom<LatestRow> for CurrentReading {
    type Error = PersistenceError;

    fn try_from(row: LatestRow) -> Result<Self> {
        let reading = match (row.quality.as_str(), row.value) {
            ("valid", Some(v)) if v.is_finite() => Reading::Valid(v),
            ("missing", None) => Reading::Missing,
            ("invalid", None) => Reading::Invalid,
            _ => return Err(PersistenceError::Internal),
        };
        Ok(Self {
            device: row.device_id,
            channel: row.measurement_type_id,
            measured_at: row.measured_at,
            reading,
        })
    }
}

impl RoomReadings for PgMeasurements {
    async fn latest(&self, room: Uuid, as_of: DateTime<Utc>) -> Result<Vec<CurrentReading>> {
        sqlx::query_as::<_,LatestRow>(
            "SELECT l.device_id,l.measurement_type_id,l.measured_at,l.value,l.quality
             FROM telemetry.latest_measurements l
             JOIN telemetry.ingested_messages m USING (device_id,message_id)
             JOIN devices.device_assignments a ON a.id=m.assignment_id
             JOIN rooms.rooms r ON r.id=l.room_id
             JOIN devices.devices d ON d.id=l.device_id
             WHERE l.room_id=$1 AND r.archived_at IS NULL AND d.status='active'
               AND l.measured_at<=$2 AND tstzrange(a.assigned_from,a.assigned_until,'[)') @> $2::timestamptz
             ORDER BY l.device_id,l.measurement_type_id"
        ).bind(room).bind(as_of).fetch_all(&self.0).await?.into_iter().map(TryInto::try_into).collect()
    }
}
