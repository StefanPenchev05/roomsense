# Passwords, login and session lifecycle

[Identity index](README.md) · [Policy settings](operations.md)

## Registration

[AccountDetails::new](../../../backend/src/domains/identity/domain.rs) trims names and mailboxes. Names require 1–100 Unicode scalar values and no embedded control characters. Mail accepts ASCII dot-atom local parts up to 64 bytes, a dotted DNS domain with 1–63 byte labels, and at most 254 bytes overall. Both parts are lowercased. Provider-specific alias rewriting is out of scope. The unique `lower(email)` index decides simultaneous attempts. Production approval is described in [authorization](authorization.md).

```mermaid
sequenceDiagram
    participant C as Desktop
    participant A as Axum
    participant I as Identity
    participant H as ArgonPasswords
    participant P as PostgreSQL
    C->>A: POST /auth/register
    A->>I: Strict Register fields
    I->>I: Normalize, rate check, validate passphrase
    I->>H: Hash outside transaction
    H-->>I: Salted PHC
    I->>P: Begin and insert account
    I->>P: Assign viewer and commit
    P-->>I: Safe identity or uniqueness conflict
    I-->>C: 201 account or 409 conflict
```

## Why Argon2id

Encryption requires a key that reverses the transformation. A password verifier only needs to check a guess. [RustCrypto Argon2](https://docs.rs/argon2/0.6.0/argon2/) derives a 32-byte result using a 16-byte operating-system salt. Each salt is public and independently generated, so even identical inputs produce different stored strings. The PHC format carries algorithm, version, cost parameters, salt and output. Verification parses this string and calls the library verifier. A password must never be treated like an already random session credential.

[ArgonPasswords::run](../../../backend/src/infrastructure/security.rs) acquires a permit without queuing and moves it into [Tokio's blocking pool](https://docs.rs/tokio/latest/tokio/task/fn.spawn_blocking.html). Dropping an HTTP future cannot free a running computation's slot. The [Rust drop mechanism](https://doc.rust-lang.org/std/ops/trait.Drop.html) releases the guard when the closure exits. Temporary inputs use [Zeroizing](https://docs.rs/zeroize/latest/zeroize/). Transport buffers, allocator copies, crash dumps and the final response still need protection.

Argon2id fills a memory matrix and revisits blocks. Raising memory increases the cost of running many guesses simultaneously. Iterations increase passes over that memory. Lanes partition the matrix and change the verifier. They do not multiply the memory budget or guarantee more OS threads. This build omits the optional parallel implementation. Defaults use 19 MiB, two passes and one lane per the [OWASP password storage guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html). Two default jobs use roughly 38 MiB of matrix space before runtime overhead. Stored costs are bounded independently before invoking the verifier, even if a row is corrupt. The hard ceiling is two 64 MiB jobs. Successful login can replace an older PHC using a fresh salt when parameters differ without lowering memory or iterations. Review mixed-cost changes and expand verification bounds before changing the supported format.

The proposed minimum is 15 Unicode scalars for password-only authentication, following [OWASP authentication guidance](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html). The 1,024-byte limit applies before hashing. Whitespace, case and Unicode are preserved without composition rules or truncation. Login accepts a shorter nonempty password to support older verifiers. The desktop simulation's eight-character letter-and-digit rule needs reconciliation during integration.

## Login

```mermaid
sequenceDiagram
    participant C as Desktop
    participant I as Identity.login
    participant R as PgUsers
    participant H as ArgonPasswords
    C->>I: Email and password
    I->>R: Look up normalized email and current roles
    I->>H: Verify PHC or do dummy work
    alt Invalid proof, missing grants or inactive account
        I-->>C: Generic 401
    else Valid account
        I->>H: Rehash if upgrade required
        I->>I: Generate random session credential
        I->>R: Lock, check PHC, evict, insert digest and commit
        I-->>C: Token, session UUID and absolute expiry
    end
```

A missing or malformed verifier incurs a real hash whose result is discarded. This narrows the largest timing difference. SQL access, cache state, old costs and scheduling still vary. The same 401 covers unknown email, invalid password and inactive status. Registration's 409 deliberately reveals a duplicate to the signup workflow.

## Opaque bearer sessions

[OpaqueTokens](../../../backend/src/infrastructure/security.rs) draws 32 bytes from [getrandom](https://docs.rs/getrandom/0.4.4/getrandom/), giving 256 random bits before encoding. The 43-character base64url body has no padding. A four-character public purpose prefix adds no entropy. SHA-256 covers the complete ASCII token including prefix. A deterministic digest permits an indexed equality lookup. A stolen database digest cannot be presented directly. An exposed bearer can be replayed until expiry or revocation.

This monolith can read current grants from the same database on each request. A signed JWT with embedded claims would require a separate freshness and revocation strategy. No refresh flow exists. See [OWASP session management](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html).

```mermaid
stateDiagram-v2
    [*] --> Active: login commit
    Active --> Active: valid request, optional activity write
    Active --> Revoked: logout, eviction, password or status action
    Active --> Expired: database time reaches expiry
    Revoked --> Expired: original deadline passes
    Expired --> [*]: cleanup
```

[Session authentication](../../../backend/src/domains/identity/postgres/sessions.rs) checks the digest, account, roles and database timestamp. `last_used_at` starts null. After five minutes without a recorded touch the adapter performs a conditional update, checking the cutoff again to avoid duplicate concurrent writes. This timestamp is approximate. Expiry never slides. There is no inactivity timeout. A login beyond the proposed ten-session cap revokes the oldest active rows. The [worker](../../../backend/src/lifecycle/worker.rs) removes up to 10,000 expired sessions and 10,000 expired recovery records per interval, skipping locked rows. Cleanup delays never extend validity.

Flutter should hold a transient session in memory. Persist a remembered credential only through macOS Keychain, Windows Credential Manager or Linux Secret Service. If secure storage is unavailable, disable remembering. Validate restoration via `GET /account/me`. Delete local credentials on sign-out or 401. On network failure, local deletion alone cannot revoke server access. Never put tokens in ordinary settings, logs, URLs, crash reports or analytics. No Flutter changes ship here.
