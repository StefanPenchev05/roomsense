use crate::{
    application::Secret,
    domains::{
        devices::domain::Credential,
        identity::domain::{Account, Session, User},
    },
};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use utoipa::ToSchema;
use uuid::Uuid;

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Register {
    /// ASCII dot-atom mailbox and DNS domain, trimmed and lowercased.
    #[schema(max_length = 254)]
    pub email: String,
    #[schema(min_length = 1, max_length = 100)]
    pub first_name: String,
    #[schema(min_length = 1, max_length = 100)]
    pub last_name: String,
    /// Configured minimum (default 15 Unicode scalars), at most 1024 UTF-8 bytes.
    #[schema(value_type=String,write_only,min_length=15,max_length=1024)]
    pub password: Secret,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct LoginInput {
    #[schema(max_length = 254)]
    pub email: String,
    /// Nonempty, at most 1024 UTF-8 bytes.
    #[schema(value_type=String,write_only,min_length=1,max_length=1024)]
    pub password: Secret,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Forgot {
    #[schema(max_length = 254)]
    pub email: String,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Reset {
    /// Raw reset credential from the URL fragment.
    #[schema(value_type=String,write_only,min_length=47,max_length=47)]
    pub token: Secret,
    /// Same limits as registration.
    #[schema(value_type=String,write_only,min_length=15,max_length=1024)]
    pub new_password: Secret,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct ChangePassword {
    #[schema(value_type=String,write_only,min_length=1,max_length=1024)]
    pub current_password: Secret,
    /// Must differ from current password. Same limits as registration.
    #[schema(value_type=String,write_only,min_length=15,max_length=1024)]
    pub new_password: Secret,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Profile {
    #[schema(min_length = 1, max_length = 100)]
    pub first_name: String,
    #[schema(min_length = 1, max_length = 100)]
    pub last_name: String,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Activation {
    pub active: bool,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Assignment {
    /// Exactly one of viewer, operator, administrator.
    pub role: String,
}

#[derive(Deserialize, ToSchema)]
#[serde(deny_unknown_fields)]
pub struct Provision {
    /// Omit for no expiry. Rotation revokes every prior credential.
    #[schema(minimum = 60, maximum = 31536000)]
    pub ttl_seconds: Option<u32>,
}

#[derive(Serialize, ToSchema)]
pub struct UserView {
    id: Uuid,
    email: String,
    first_name: String,
    last_name: String,
    /// pending, active or disabled
    status: &'static str,
    roles: Vec<&'static str>,
}

impl UserView {
    pub fn from_user(u: &User, roles: Vec<&'static str>) -> Self {
        Self {
            id: u.id(),
            email: u.email().into(),
            first_name: u.first_name().into(),
            last_name: u.last_name().into(),
            status: u.status().key(),
            roles,
        }
    }
}
impl From<&Account> for UserView {
    fn from(a: &Account) -> Self {
        Self::from_user(&a.user, a.roles.iter().map(|r| r.key()).collect())
    }
}

#[derive(Serialize, ToSchema)]
pub struct SessionView {
    id: Uuid,
    created_at: DateTime<Utc>,
    expires_at: DateTime<Utc>,
    last_used_at: Option<DateTime<Utc>>,
    current: bool,
}
impl SessionView {
    pub fn new(s: Session, id: Uuid) -> Self {
        Self {
            id: s.id,
            created_at: s.created_at,
            expires_at: s.expires_at,
            last_used_at: s.last_used_at,
            current: s.id == id,
        }
    }
}

#[derive(Serialize, ToSchema)]
pub struct LoginView {
    /// One-time disclosure, send in Authorization as Bearer.
    #[schema(value_type=String)]
    pub token: Secret,
    pub session_id: Uuid,
    pub expires_at: DateTime<Utc>,
}

#[derive(Serialize, ToSchema)]
pub struct CredentialView {
    id: Uuid,
    created_at: DateTime<Utc>,
    expires_at: Option<DateTime<Utc>>,
    revoked_at: Option<DateTime<Utc>>,
}
impl From<Credential> for CredentialView {
    fn from(c: Credential) -> Self {
        Self {
            id: c.id,
            created_at: c.created_at,
            expires_at: c.expires_at,
            revoked_at: c.revoked_at,
        }
    }
}

#[derive(Serialize, ToSchema)]
pub struct Provisioned {
    pub credential: CredentialView,
    /// One-time disclosure for the physical node only.
    #[schema(value_type=String)]
    pub token: Secret,
}
