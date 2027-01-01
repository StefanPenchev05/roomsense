use chrono::{DateTime, Utc};
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Status {
    Pending,
    Active,
    Disabled,
}

#[derive(Debug, PartialEq, Eq)]
pub struct User {
    id: Uuid,
    details: AccountDetails,
    status: Status,
}

#[derive(Debug, PartialEq, Eq)]
pub struct AccountDetails {
    pub(super) email: String,
    pub(super) first_name: String,
    pub(super) last_name: String,
}

impl AccountDetails {
    pub fn new(email: String, first_name: String, last_name: String) -> Option<Self> {
        let email = normalize_email(&email)?;
        let first_name = name(&first_name)?;
        let last_name = name(&last_name)?;
        Some(Self {
            email,
            first_name,
            last_name,
        })
    }
}

impl User {
    pub fn restore(id: Uuid, details: AccountDetails, status: Status) -> Self {
        Self {
            id,
            details,
            status,
        }
    }
    pub fn id(&self) -> Uuid {
        self.id
    }
    pub fn email(&self) -> &str {
        &self.details.email
    }
    pub fn first_name(&self) -> &str {
        &self.details.first_name
    }
    pub fn last_name(&self) -> &str {
        &self.details.last_name
    }
    pub fn status(&self) -> &Status {
        &self.status
    }
}

/// Encoded verifier. Deliberately neither printable nor serializable.
pub struct PasswordHash(pub(crate) String);
impl PasswordHash {
    pub fn new(encoded: String) -> Option<Self> {
        (!encoded.trim().is_empty()).then_some(Self(encoded))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn rejects_blank_names_whitespace_addresses_and_empty_verifiers() {
        assert!(AccountDetails::new("a@b".into(), " ".into(), "B".into()).is_none());
        assert!(AccountDetails::new("a @b".into(), "A".into(), "B".into()).is_none());
        assert!(PasswordHash::new(String::new()).is_none());
    }
}

/// RoomSense accepts ASCII dot-atom mailboxes on DNS domains, without display names.
pub fn normalize_email(raw: &str) -> Option<String> {
    let email = raw.trim();
    let (local, domain) = email.split_once('@')?;
    if email.len() > 254
        || local.len() > 64
        || !domain.contains('.')
        || !local.split('.').all(|atom| {
            !atom.is_empty()
                && atom
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b"!#$%&'*+-/=?^_`{|}~".contains(&b))
        })
        || !domain.split('.').all(|label| {
            (1..=63).contains(&label.len())
                && !label.starts_with('-')
                && !label.ends_with('-')
                && label
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b == b'-')
        })
    {
        return None;
    }
    Some(email.to_ascii_lowercase())
}

pub fn name(raw: &str) -> Option<String> {
    let trimmed = raw.trim();
    (!trimmed.is_empty() && trimmed.chars().count() <= 100 && !trimmed.contains(char::is_control))
        .then(|| trimmed.to_owned())
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    Viewer,
    Operator,
    Administrator,
}

impl Role {
    pub fn parse(key: &str) -> Option<Self> {
        match key {
            "viewer" => Some(Self::Viewer),
            "operator" => Some(Self::Operator),
            "administrator" => Some(Self::Administrator),
            _ => None,
        }
    }

    pub fn key(self) -> &'static str {
        match self {
            Self::Viewer => "viewer",
            Self::Operator => "operator",
            Self::Administrator => "administrator",
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub enum Permission {
    ReadAccount(Uuid),
    EditAccount(Uuid),
    ManageSessions(Uuid),
    ManagePreferences(Uuid),
    ReadUsers,
    ManageUsers,
    ManageRoles,
    ManageDevices,
    ManageCredentials,
}

pub struct Account {
    pub user: User,
    pub roles: Vec<Role>,
}

impl Account {
    pub fn allows(&self, permission: Permission) -> bool {
        use Permission::*;
        if self.user.status != Status::Active || self.roles.is_empty() {
            return false;
        }
        let admin = self.roles.contains(&Role::Administrator);
        match permission {
            ReadAccount(owner)
            | EditAccount(owner)
            | ManageSessions(owner)
            | ManagePreferences(owner) => self.user.id == owner,
            ManageDevices => admin || self.roles.contains(&Role::Operator),
            ReadUsers | ManageRoles | ManageUsers | ManageCredentials => admin,
        }
    }
}

pub struct Session {
    pub id: Uuid,
    pub created_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
    pub last_used_at: Option<DateTime<Utc>>,
    pub revoked_at: Option<DateTime<Utc>>,
}

impl Session {
    pub fn active_at(&self, now: DateTime<Utc>) -> bool {
        self.revoked_at.is_none() && self.created_at <= now && now < self.expires_at
    }
}

/// Constructible only by the identity boundary, after a digest lookup.
pub struct Principal {
    pub(super) account: Account,
    pub(super) session: Uuid,
}

impl Principal {
    pub fn id(&self) -> Uuid {
        self.account.user.id()
    }
    pub fn session_id(&self) -> Uuid {
        self.session
    }
    pub fn allows(&self, permission: Permission) -> bool {
        self.account.allows(permission)
    }
}

#[cfg(test)]
mod policy_tests {
    use super::*;
    #[test]
    fn addresses_and_names_are_bounded() {
        assert_eq!(
            normalize_email(" X+Desk@A.TEST ").as_deref(),
            Some("x+desk@a.test")
        );
        for bad in [
            "x@a",
            "x@-a.b",
            "x..y@a.test",
            "@a.com",
            "x@a@b.c",
            "a b@a.b",
            "x@.a.b",
        ] {
            assert!(normalize_email(bad).is_none());
        }
        assert!(name("A\nB").is_none());
    }
    #[test]
    fn ownership_survives_elevation_and_inactive_accounts_have_no_rights() {
        let id = Uuid::nil();
        let details = AccountDetails::new("x@a.test".into(), "X".into(), "Y".into()).unwrap();
        let mut a = Account {
            user: User::restore(id, details, Status::Active),
            roles: vec![],
        };
        assert!(!a.allows(Permission::ReadAccount(id)));
        a.roles.push(Role::Operator);
        assert!(a.allows(Permission::ManageDevices));
        assert!(!a.allows(Permission::ManageCredentials));
        a.roles.push(Role::Administrator);
        assert!(a.allows(Permission::ManageCredentials));
        assert!(!a.allows(Permission::ManagePreferences(Uuid::from_u128(1))));
        for status in [Status::Disabled, Status::Pending] {
            a.user.status = status;
            assert!(!a.allows(Permission::ManageUsers));
        }
    }
    #[test]
    fn expiration_is_exclusive() {
        let t = DateTime::UNIX_EPOCH;
        let mut s = Session {
            id: Uuid::nil(),
            created_at: t,
            expires_at: t + chrono::Duration::seconds(1),
            last_used_at: None,
            revoked_at: None,
        };
        assert!(s.active_at(t));
        assert!(!s.active_at(s.expires_at));
        s.revoked_at = Some(t);
        assert!(!s.active_at(t));
    }
}

impl Status {
    pub fn key(self) -> &'static str {
        match self {
            Self::Pending => "pending",
            Self::Active => "active",
            Self::Disabled => "disabled",
        }
    }
}
