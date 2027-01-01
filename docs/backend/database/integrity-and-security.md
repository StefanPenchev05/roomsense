# Integrity and security

## Data integrity and application boundaries

PostgreSQL checks every declared foreign key, including composite ownership and origin keys. A unique constraint arbitrates concurrent claims. CHECK expressions handle row-local invariants. Since a null CHECK result passes, required fields and conditional null cases have separate guards. See [PostgreSQL constraints](https://www.postgresql.org/docs/17/ddl-constraints.html) and the [dictionary](data-dictionary.md).

| Area | Enforced here | Application responsibility |
|---|---|---|
| Accounts | Case-insensitive unique email, unique token digests, expiry order and role membership | Authorize changes, verify email, generate secrets, enforce expiry and revocation when accepting credentials |
| Directory | Unique codes, known capacity ≥ 0, positive inventory quantity | Preserve unknown inventory separately from confirmed absence in decision evidence |
| Placement | One device cannot have overlapping historical or open intervals, room sharing is allowed | Lock active deployment, close and replace on a move, avoid retroactive edits |
| Intake | Device/message key, immutable envelope, exact origin, one channel per message, finite in-range readings | Authenticate, validate the envelope, commit registry, samples and projection together, classify duplicate digests |
| Preferences | Scoped version keys, single active/default choices, ordered bounds and comparisons, immutable published rows | Confirm caller identity, choose fallbacks, validate all required targets and matrix completeness |
| Decisions | Published inputs, bounded score, weight, compliance and contribution, ranked eligible rooms, frozen JSONB snapshots | Verify evidence coverage, normalization, total score, rank ordering, exclusions and independent safety checks |
| Alerts | Immutable thresholds, scoped incidents, one open incident per room/rule, one acknowledgement per account | Evaluate duration over quality-checked data, preserve identity of an incident and resolve separately |
| Availability | Scoped provider keys, nonempty intervals and consistent sync coverage | Order updates, maintain cursor and evaluate availability only with verified fresh coverage |

The GiST assignment exclusion combines device equality via [btree_gist](https://www.postgresql.org/docs/17/btree-gist.html) and overlap via [range operators](https://www.postgresql.org/docs/17/rangetypes.html). Two unbounded placements necessarily overlap. Adjacent intervals meet at an exclusive end. The calendar uses an ordinary GiST index because external conflicts must survive import.

Triggers handle cross-table and historical rules that cannot be plain row checks. New envelopes lock the assignment [FOR SHARE](https://www.postgresql.org/docs/17/explicit-locking.html), and a closure checks for observations at or beyond the proposed end. Use READ COMMITTED for these writes and a consistent lock order. Physical bounds are checked on both projections and raw writes. Publication guards lock the draft parent and prevent late inserts, moves, updates and deletes of its contents. Lock the draft before reading and validating its children for publication. Store a new version for revisions. Safety and alert revisions, envelopes, terminal runs, individual result rows and snapshots reject update and deletion. Completion across multiple inserted rows still requires a transaction and a restricted writer.

A row check cannot establish that n criteria have exactly n(n−1)/2 comparisons, that weights sum to one, that a contribution equals weight × compliance within tolerance, that totals match their terms or that every requested room has a complete explanation. The future Rust engine must check these, consistency and applicable safety policy. Treat database checks as a second boundary.

## Identity and credentials

The identity service trims and lowercases ASCII mailboxes. The database preserves the spelling supplied to it. Use the database locale's `lower` consistently. Bind `WHERE lower(email) = lower($1)` after validating the account input. This treats the whole address case-insensitively. Provider-specific aliases and Unicode equivalence beyond this strategy are separate policy questions.

The [identity implementation](../identity/authentication.md) generates salted [Argon2id password verifiers](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html) and stores encoded strings. Generate high-entropy session, reset and device secrets with a cryptographically secure generator in Rust. Store only nonempty digests in BYTEA and never log secrets. Nonempty columns cannot verify how hashes were produced. Choose algorithms, lifetimes, any separate key storage and device provisioning through security review. Verify active accounts, credential ownership, expiry and revocation at use. Rotate device credentials and revoke compromised versions. Device IP addresses and plaintext bearer credentials have no columns.

Claim a reset with a single conditional statement and require one returned account. Change the password and revoke affected sessions in the same transaction. Limit the writer’s ability to alter consumed tokens. Use the equivalent expiry and revocation predicates for sessions.

```sql
UPDATE identity.password_reset_tokens
SET used_at = statement_timestamp()
WHERE token_hash = $1 AND used_at IS NULL AND expires_at > statement_timestamp()
RETURNING user_id;
```

## Isolation and archival

- Keep PostgreSQL internal. Separate schema ownership and maintenance from runtime credentials. Grant only schema USAGE, required table or column rights and appropriate sequence access. Use separate read-only reporting and policy administration privileges. Deny application DDL, TRUNCATE, trigger management, ownership and direct updates to immutable evidence. The week helper runs with invoker rights and public EXECUTE is revoked. PostgreSQL [privileges](https://www.postgresql.org/docs/17/ddl-priv.html) and role provisioning are deployment concerns. No users or passwords for database login are seeded.
- Invoker triggers need read access to checked catalogs and suitable row-lock privileges. Grant narrowly scoped UPDATE rights for row locking, for example on assignment end, to an authorized service role. The placement adapter also takes FOR SHARE on a destination room. Grant only the row-lock permissions needed there. Readiness requires SELECT on `public._sqlx_migrations` and schema USAGE for all eight schemas. Verify the exact grants with least-privilege integration tests before deployment. Review function EXECUTE defaults and schema CREATE rights.
- Bind SQLx parameters. Allowlist identifiers where dynamic SQL is unavoidable. The partition helper formats identifiers and bounds from dates with a fixed search path. Never expose it to API inputs. Derive acting users from authenticated sessions. Match every personal change by user and object. Flags live on the owner's profile and composite FKs reject mismatched owners. The shared service role cannot infer the authenticated caller. No row-level security is assumed.
- Archive rooms, retire profiles and deactivate devices. Restrictive FKs protect historical references. Only dependent role memberships, sessions, reset tokens and the device activity cache cascade when their parent can be removed. Never erase audit data through broad cascades. Use an approved retention or anonymization migration if evidence must be removed.
- Keep secrets out of source, snapshots and error metadata. Protect opaque sync cursors. Encrypt backups in storage and transit, limit access, record restores and apply the approved retention policy to backups too. Test recovery away from production.
