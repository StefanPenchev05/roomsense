# Transactions and isolation · Lesson 24

## Where atomicity lives

Each write port represents a complete persistence operation. Its PostgreSQL adapter calls `pool.begin()`, executes every dependent statement on `&mut *tx` and returns success only after `commit().await`. A transaction holds one pooled session. An unknown registration role and a duplicate claim explicitly roll back. Early error returns also roll back through [SQLx Transaction](https://docs.rs/sqlx/0.8.6/sqlx/struct.Transaction.html) when dropped. A later borrower cannot commit abandoned work.

The adapter is the unit of work for one operation. Sharing a transaction object across repositories would add a second abstraction without a present multi-owner write requirement. Keep future application operations explicit if a new atomic boundary appears.

| Operation | Sequence and protection |
|---|---|
| [Create account](../../../backend/src/domains/identity/postgres.rs) | Insert and reconstruct the user, resolve and insert the requested role, then commit. An unknown role leaves no user. The email expression index arbitrates case variants. |
| [Reset password](../../../backend/src/domains/identity/postgres.rs) | Claim an unexpired, unused digest by UPDATE RETURNING, replace the verifier and revoke current sessions. Concurrent claimants recheck the predicate after waiting. Only one receives the user ID. |
| [Move a device](../../../backend/src/domains/devices/postgres.rs) | Read and validate the expected open assignment. Within a transaction conditionally close that same ID and insert its successor from a locked, active destination room. A stale ID conflicts. Failure of either write retains the old placement. |
| [Edit a profile](../../../backend/src/domains/preferences/postgres.rs) | Lock the owner’s live headers in UUID order, verify target membership, clear requested flags on other rows, then rename or select the target. A conflicting name rolls the entire change back. |
| [Persist telemetry](../../../backend/src/domains/telemetry/postgres.rs) | Resolve the historical assignment, claim the retry key, insert all channels and conditionally advance latest rows. The [telemetry guide](telemetry-storage.md) describes the equal-time rule and clock fallback. |
| [Save a recommendation](../../../backend/src/domains/decision/postgres.rs) | Insert the terminal run, immutable snapshot, candidate scores and criterion terms. An invalid final channel FK removes the entire attempted run. The adapter receives results already calculated outside the transaction. |

## PostgreSQL guarantees

- **Atomicity.** All dependent statements commit together. Sequence numbers allocated by an aborted insert can leave gaps.
- **Consistency.** Domain validation protects input shape. Database foreign keys, checks, unique indexes, exclusion constraints and triggers protect relationships against competing writers.
- **Isolation.** [Multiversion concurrency control](https://www.postgresql.org/docs/17/mvcc-intro.html) makes each statement see visible tuple versions according to its snapshot. UPDATE creates a new version. Vacuum eventually reclaims obsolete versions. Long-lived transactions can delay reclamation. Readers usually avoid blocking writers, but conflicting row locks still wait.
- **Durability.** PostgreSQL [write-ahead logging](https://www.postgresql.org/docs/17/wal-intro.html) records changes before the data pages reach disk. Commit durability depends on the configured WAL, flush and storage semantics. Preserve durable defaults and restore-tested backups. A lost connection during commit can leave the result unknown.

## Isolation choices

The deployment must retain PostgreSQL’s default **Read Committed** for ordinary application operations. Each statement sees a fresh snapshot. If two consumers claim one device/message key, `ON CONFLICT DO NOTHING` can lose to a transaction invisible to the original statement. The next SELECT sees the committed winner. It compares version and digest before returning Duplicate or Conflict. A conditional latest upsert orders by observation time then bytewise message key.

**Repeatable Read** keeps a stable snapshot after the first data statement. A future multi-query recommendation input reader may need this to capture one consistent view. Release it before expensive scoring and persist the captured inputs alongside the result. Updating a row changed since that snapshot can abort the transaction.

**Serializable** can also abort transactions when dependencies make the outcome inconsistent with serial execution. Use it for future cross-row invariants that cannot be handled by constraints or targeted locks. The current write paths use Read Committed. The [isolation tests](../../../backend/tests/database/isolation.rs) exercise all three levels on independent PostgreSQL sessions. See [PostgreSQL isolation](https://www.postgresql.org/docs/17/transaction-iso.html).

## Lock order and failure handling

The placement trigger takes FOR SHARE on the matched interval. Concurrent closure must wait and check linked message times. Profile switches acquire FOR UPDATE in stable order. Telemetry upserts acquire channel keys in ascending order. Keep locks short and avoid holding them while waiting for external services.

SQLSTATE `40001` indicates serialization failure and `40P01` a detected deadlock. PostgreSQL aborts a participant. Both become `PersistenceError::Retryable`. The adapter never retries an isolated statement on a failed transaction. The caller must reload inputs and retry the **entire** operation only if safe, with a bounded attempt budget, jitter and cancellation. Automatic retries are deferred until each use case has a defined idempotency policy. A connection loss near commit requires reconciliation first. A duplicate message can be resubmitted with the same stable key. A uniqueness failure such as duplicate email normally needs caller action. See [PostgreSQL retry guidance](https://www.postgresql.org/docs/17/mvcc-serialization-failure-handling.html).
