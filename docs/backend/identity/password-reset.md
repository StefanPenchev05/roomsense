# Password recovery

[Identity index](README.md) · [Recovery service](../../../backend/src/domains/identity/application/recovery.rs) · [SQL adapter](../../../backend/src/domains/identity/postgres.rs)

## Delivery boundary

No production mail provider, approved sender address, reset site or Flutter deep-link handler is configured. With delivery disabled, valid forgot requests return the same 503 for known and unknown addresses before account lookup. Rate limits still apply. The test environment always uses a one-message [TestInbox](../../../backend/src/infrastructure/email.rs) with a reserved test URL. It has no HTTP retrieval route.

For a **local Unix development instance only**, use synthetic accounts, a trusted working directory under `backend/` and these environment values.

```dotenv
ROOMSENSE_ENVIRONMENT=development
ROOMSENSE_EMAIL_PROVIDER=capture
ROOMSENSE_PASSWORD_RESET_BASE_URL=https://localhost/reset
```

Use `POST /api/v1/auth/password/forgot`. A newly generated file in `.reset-mail/` contains the synthetic recipient and link on separate lines. The directory is created with mode 0700. Existing directories with group or other access and symlinks are refused. Each file is exclusively created with mode 0600. Keep it out of backups and source control. Delete captures immediately after use. This is a local mailbox simulation. No message is sent. Pass the fragment after `#` as `token` to the reset operation without printing it or adding it to a URL query.

## Claim and invalidate

```mermaid
sequenceDiagram
    participant C as Client
    participant I as Identity
    participant DB as PostgreSQL
    participant M as ResetEmail
    C->>I: Forgot email
    I->>I: Normalize and budget
    I->>DB: Lock eligible owner and issue digest if active
    DB-->>I: Committed
    opt Eligible owner
        I->>M: Configured HTTPS page plus secret fragment
    end
    I-->>C: Generic 202 with capture enabled
    C->>I: Reset token and new passphrase
    I->>DB: Check claimable before hashing
    I->>I: Validate and hash outside SQL
    I->>DB: Lock owner, claim if unused and unexpired
    alt Claim succeeded
        I->>DB: Replace PHC, delete remaining links, revoke all sessions, commit
        I-->>C: 204, sign in again
    else Invalid, expired or consumed
        I-->>C: 422, no state change
    end
```

The reset bearer is domain-separated by `rsr_`. Only its SHA-256 digest and lifetime enter PostgreSQL. The default claim window is 15 minutes. A valid preflight avoids expensive hashing for random junk. It grants no exclusive claim. `PgUsers::consume_reset` locks the owner before the conditional `UPDATE ... RETURNING`. This serializes different outstanding links for the same owner too. The timestamp is checked again after the wait. Only a successful claim permits a password update. A second claimant sees an already used or deleted link. The [database tests](../../../backend/tests/database/identity.rs) force a failure during revocation to verify rollback. [HTTP tests](../../../backend/tests/database/identity_http.rs) race two identical tokens.

Only active users receive new links. Production and test databases must be isolated since reset completion can consume a valid outstanding digest independently of the current delivery setting. Multiple requests can coexist until one succeeds. This avoids letting a requester cancel another user's valid email simply by requesting a new link. The client never gets an automatic login.

## Provider integration decision

The proposed flow is a trusted HTTPS browser page that reads the fragment locally, clears it from history and posts the credential in a JSON body. Then the user returns to Flutter to sign in. The page must avoid third-party scripts, analytics and referrer leakage. Never derive an origin from Host or forwarded headers. Review the exact host and path before enabling a real adapter. The current validator requires HTTPS and rejects URL credentials, queries and fragments. The operator controls the host.

A 202 acknowledges the request only. Capture errors are logged without the link or address. Known active addresses incur extra storage and capture work. Before production mail, add bounded asynchronous delivery, uniform acknowledgement timing, retry and expiry policy, secure provider configuration, delivery-failure monitoring and post-reset notifications. Do not write plaintext links to a general job table. See [OWASP forgot password guidance](https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html).
