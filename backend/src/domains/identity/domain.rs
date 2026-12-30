use uuid::Uuid;

#[derive(Debug, PartialEq, Eq)]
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
        if email.is_empty()
            || email.contains(char::is_whitespace)
            || first_name.trim().is_empty()
            || last_name.trim().is_empty()
        {
            return None;
        }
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

/// Encoded verifier supplied by the future identity implementation. Never printable.
pub struct PasswordHash(pub(super) String);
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
