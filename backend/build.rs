fn main() {
    // Rebuild the embedded manifest when a migration is added or removed.
    println!("cargo:rerun-if-changed=migrations");
}
