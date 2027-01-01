use super::{
    authentication::{AuthenticatedUser, Id, Input, protect},
    dto::*,
    error::ApiError,
};
use crate::{
    domains::identity::{
        application::{AdminChange, Revocation},
        domain::Role,
    },
    state::AppState,
};
use axum::{
    Json, Router,
    extract::{DefaultBodyLimit, Query, State, rejection::QueryRejection},
    http::StatusCode,
    middleware,
    routing::{delete, get, patch, post, put},
};
use serde::Deserialize;
use uuid::Uuid;

type Api<T> = Result<T, ApiError>;

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/auth/register", post(register))
        .route("/auth/login", post(login))
        .route("/auth/logout", post(logout))
        .route("/auth/password/forgot", post(forgot))
        .route("/auth/password/reset", post(reset))
        .route("/account/me", get(me).patch(profile))
        .route("/account/password/change", post(change_password))
        .route("/account/sessions", get(sessions))
        .route("/account/sessions/{session_id}", delete(revoke))
        .route("/account/sessions/revoke-others", post(revoke_others))
        .route("/admin/users", get(users))
        .route("/admin/users/{user_id}", get(user))
        .route("/admin/users/{user_id}/status", patch(status))
        .route("/admin/users/{user_id}/roles", put(assign))
        .route(
            "/devices/{device_id}/credentials",
            get(credentials).post(issue),
        )
        .route(
            "/devices/{device_id}/credentials/{credential_id}",
            delete(revoke_device),
        )
        .route("/devices/{device_id}/deactivate", post(deactivate))
        .layer(DefaultBodyLimit::max(16 * 1024))
        .layer(middleware::from_fn(protect))
}

/// Register a viewer. Production accounts await administrator approval. No automatic login.
#[utoipa::path(post, path="/api/v1/auth/register", tag="auth", request_body=Register, responses((status=201,description="Created",body=UserView)))]
async fn register(
    State(s): State<AppState>,
    Input(v): Input<Register>,
) -> Api<(StatusCode, Json<UserView>)> {
    let u = s
        .services()?
        .identity
        .register(v.email, v.first_name, v.last_name, v.password)
        .await?;
    Ok((
        StatusCode::CREATED,
        Json(UserView::from_user(&u, vec![Role::Viewer.key()])),
    ))
}

/// Authenticate an active account. Absolute expiry never slides. Older sessions may be evicted.
#[utoipa::path(post, path="/api/v1/auth/login", tag="auth", request_body=LoginInput, responses((status=200,description="Success",body=LoginView)))]
async fn login(State(s): State<AppState>, Input(v): Input<LoginInput>) -> Api<Json<LoginView>> {
    let result = s.services()?.identity.login(&v.email, v.password).await?;
    Ok(Json(LoginView {
        token: result.token,
        session_id: result.session.id,
        expires_at: result.session.expires_at,
    }))
}

/// Revoke this session. A repeat with the same token returns 401.
#[utoipa::path(post, path="/api/v1/auth/logout", tag="auth", security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn logout(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
) -> Api<StatusCode> {
    s.services()?
        .identity
        .revoke(&p, Revocation::Selected(p.session_id()))
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Accept a recovery request without confirming account existence or delivery. Without capture, valid requests return 503 for all addresses. Test mode uses an in-memory inbox.
#[utoipa::path(post, path="/api/v1/auth/password/forgot", tag="auth", request_body=Forgot, responses((status=202,description="Accepted")))]
async fn forgot(State(s): State<AppState>, Input(v): Input<Forgot>) -> Api<StatusCode> {
    s.services()?.identity.forgot(&v.email).await?;
    Ok(StatusCode::ACCEPTED)
}

/// Consume an unexpired single-use reset token. Invalidate all other links and sessions. Sign in again.
#[utoipa::path(post, path="/api/v1/auth/password/reset", tag="auth", request_body=Reset, responses((status=204,description="Completed")))]
async fn reset(State(s): State<AppState>, Input(v): Input<Reset>) -> Api<StatusCode> {
    s.services()?
        .identity
        .reset(v.token, v.new_password)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Read your own account and current grants.
#[utoipa::path(get, path="/api/v1/account/me", tag="account", security(("userSession"=[])), responses((status=200,description="Success",body=UserView)))]
async fn me(AuthenticatedUser(p): AuthenticatedUser) -> Api<Json<UserView>> {
    Ok(Json(p.current()?.into()))
}

/// Update both names on your own account. Email and protected fields cannot be changed here.
#[utoipa::path(patch, path="/api/v1/account/me", tag="account", request_body=Profile, security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn profile(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Input(v): Input<Profile>,
) -> Api<StatusCode> {
    s.services()?
        .identity
        .rename(&p, &v.first_name, &v.last_name)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Verify your current password, keep this session and revoke other sessions and recovery links.
#[utoipa::path(post, path="/api/v1/account/password/change", tag="account", request_body=ChangePassword, security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn change_password(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Input(v): Input<ChangePassword>,
) -> Api<StatusCode> {
    s.services()?
        .identity
        .change_password(&p, v.current_password, v.new_password)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// List your active sessions, newest first. Identifiers cannot authenticate.
#[utoipa::path(get, path="/api/v1/account/sessions", tag="account", security(("userSession"=[])), responses((status=200,description="Success",body=[SessionView])))]
async fn sessions(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
) -> Api<Json<Vec<SessionView>>> {
    let list = s.services()?.identity.sessions(&p).await?;
    Ok(Json(
        list.into_iter()
            .map(|session| SessionView::new(session, p.session_id()))
            .collect(),
    ))
}

/// Revoke one of your active sessions. Foreign and missing identifiers both return 404.
#[utoipa::path(delete, path="/api/v1/account/sessions/{session_id}", tag="account", params(("session_id"=Uuid,Path)), security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn revoke(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
) -> Api<StatusCode> {
    s.services()?
        .identity
        .revoke(&p, Revocation::Selected(id))
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Revoke every other session you own.
#[utoipa::path(post, path="/api/v1/account/sessions/revoke-others", tag="account", security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn revoke_others(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
) -> Api<StatusCode> {
    s.services()?
        .identity
        .revoke(&p, Revocation::Others)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Page {
    after: Option<Uuid>,
}

/// Administrators only. Return up to 50 accounts ordered by UUID after the optional exclusive cursor.
#[utoipa::path(get, path="/api/v1/admin/users", tag="admin", params(("after"=Option<Uuid>,Query)), security(("userSession"=[])), responses((status=200,description="Success",body=[UserView])))]
async fn users(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    page: Result<Query<Page>, QueryRejection>,
) -> Api<Json<Vec<UserView>>> {
    let after = page.map_err(|_| ApiError::BadRequest)?.after;
    let list = s.services()?.identity.users(&p, after).await?;
    Ok(Json(list.iter().map(UserView::from).collect()))
}

/// Administrators only. Read one account.
#[utoipa::path(get, path="/api/v1/admin/users/{user_id}", tag="admin", params(("user_id"=Uuid,Path)), security(("userSession"=[])), responses((status=200,description="Success",body=UserView)))]
async fn user(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
) -> Api<Json<UserView>> {
    Ok(Json((&s.services()?.identity.user(&p, id).await?).into()))
}

/// Administrators only. Activate or disable another account. Disabling revokes all sessions and links.
#[utoipa::path(patch, path="/api/v1/admin/users/{user_id}/status", tag="admin", request_body=Activation, params(("user_id"=Uuid,Path)), security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn status(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
    Input(v): Input<Activation>,
) -> Api<StatusCode> {
    s.services()?
        .identity
        .administer(&p, id, AdminChange::Active(v.active))
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Administrators only. Replace another user's grants with one role, effective on the next request.
#[utoipa::path(put, path="/api/v1/admin/users/{user_id}/roles", tag="admin", request_body=Assignment, params(("user_id"=Uuid,Path)), security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn assign(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
    Input(v): Input<Assignment>,
) -> Api<StatusCode> {
    let role = Role::parse(&v.role).ok_or(ApiError::Invalid)?;
    s.services()?
        .identity
        .administer(&p, id, AdminChange::Role(role))
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Administrators only. Return the latest 100 credential records. Unknown devices return an empty array.
#[utoipa::path(get, path="/api/v1/devices/{device_id}/credentials", tag="devices", params(("device_id"=Uuid,Path)), security(("userSession"=[])), responses((status=200,description="Success",body=[CredentialView])))]
async fn credentials(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
) -> Api<Json<Vec<CredentialView>>> {
    Ok(Json(
        s.services()?
            .devices
            .list(&p, id)
            .await?
            .into_iter()
            .map(Into::into)
            .collect(),
    ))
}

/// Administrators only. Issue or rotate credentials for a registered active device with no overlap.
#[utoipa::path(post, path="/api/v1/devices/{device_id}/credentials", tag="devices", request_body=Provision, params(("device_id"=Uuid,Path)), security(("userSession"=[])), responses((status=201,description="Created",body=Provisioned)))]
async fn issue(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
    Input(v): Input<Provision>,
) -> Api<(StatusCode, Json<Provisioned>)> {
    let (credential, token) = s.services()?.devices.issue(&p, id, v.ttl_seconds).await?;
    Ok((
        StatusCode::CREATED,
        Json(Provisioned {
            credential: credential.into(),
            token,
        }),
    ))
}

/// Administrators only. Revoke a credential belonging to this device.
#[utoipa::path(delete, path="/api/v1/devices/{device_id}/credentials/{credential_id}", tag="devices", params(("device_id"=Uuid,Path),("credential_id"=Uuid,Path)), security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn revoke_device(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id((device, id)): Id<(Uuid, Uuid)>,
) -> Api<StatusCode> {
    s.services()?.devices.revoke(&p, device, id).await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Operators and administrators. Deactivate the device and revoke every credential.
#[utoipa::path(post, path="/api/v1/devices/{device_id}/deactivate", tag="devices", params(("device_id"=Uuid,Path)), security(("userSession"=[])), responses((status=204,description="Completed")))]
async fn deactivate(
    State(s): State<AppState>,
    AuthenticatedUser(p): AuthenticatedUser,
    Id(id): Id<Uuid>,
) -> Api<StatusCode> {
    s.services()?.devices.deactivate(&p, id).await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(utoipa::OpenApi)]
#[openapi(
    paths(
        register,
        login,
        logout,
        forgot,
        reset,
        me,
        profile,
        change_password,
        sessions,
        revoke,
        revoke_others,
        users,
        user,
        status,
        assign,
        credentials,
        issue,
        revoke_device,
        deactivate,
        super::health::health_handler,
        super::health::readiness
    ),
    components(schemas(super::error::ErrorResponse, super::error::ErrorBody))
)]
pub(super) struct Contract;
