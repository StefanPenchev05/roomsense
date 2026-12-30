pub struct ProfileName(pub(super) String);

impl ProfileName {
    pub fn new(value: String) -> Option<Self> {
        if value.trim() != value
            || value.chars().any(char::is_control)
            || !(1..=60).contains(&value.chars().count())
        {
            return None;
        }
        Some(Self(value))
    }
}

#[derive(Clone, Copy)]
pub enum Selection {
    Keep,
    Active,
    Default,
    Both,
}
