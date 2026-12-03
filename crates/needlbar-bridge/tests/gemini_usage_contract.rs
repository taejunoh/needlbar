use std::{fs, path::Path};

use needlbar_bridge::usage::collect_usage_from_home;
use rusqlite::{params, Connection};

fn varint(mut value: u64) -> Vec<u8> {
    let mut out = Vec::new();
    while value > 0x7f {
        out.push((value & 0x7f) as u8 | 0x80);
        value >>= 7;
    }
    out.push(value as u8);
    out
}

fn number(field: u64, value: u64) -> Vec<u8> {
    [varint(field << 3), varint(value)].concat()
}

fn bytes(field: u64, value: &[u8]) -> Vec<u8> {
    [
        varint((field << 3) | 2),
        varint(value.len() as u64),
        value.to_vec(),
    ]
    .concat()
}

/// One conversation that began `days_before` days before its one response.
fn conversation(path: &Path, id: &str, model: &str, answered: u64, days_before: u64) {
    conversation_with_input(path, id, model, answered, days_before, 100);
}

fn conversation_with_input(
    path: &Path,
    id: &str,
    model: &str,
    answered: u64,
    days_before: u64,
    input: u64,
) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    let usage = [
        number(2, input),
        number(5, input.saturating_mul(10)),
        number(9, input / 5),
        number(10, 3),
        bytes(11, id.as_bytes()),
    ]
    .concat();
    let chat = [
        bytes(2, b"CANARY prompt"),
        bytes(4, &usage),
        bytes(19, model.as_bytes()),
    ]
    .concat();
    let step = [
        bytes(1, &number(1, answered)),
        bytes(9, &bytes(7, id.as_bytes())),
    ]
    .concat();
    let created = bytes(2, &number(1, answered - days_before * 86_400));
    let db = Connection::open(path).unwrap();
    db.execute_batch(
        "CREATE TABLE gen_metadata (idx INTEGER, data BLOB, size INTEGER);
         CREATE TABLE trajectory_metadata_blob (data BLOB);
         CREATE TABLE steps (idx INTEGER, metadata BLOB, step_payload BLOB);",
    )
    .unwrap();
    db.execute(
        "INSERT INTO gen_metadata VALUES (0, ?1, 0)",
        params![bytes(1, &chat)],
    )
    .unwrap();
    db.execute(
        "INSERT INTO trajectory_metadata_blob VALUES (?1)",
        params![created],
    )
    .unwrap();
    db.execute(
        "INSERT INTO steps VALUES (0, ?1, ?2)",
        params![step, b"CANARY conversation".to_vec()],
    )
    .unwrap();
}

#[test]
fn antigravity_databases_are_reported_as_gemini_on_the_day_of_the_response() {
    let home = tempfile::tempdir().unwrap();
    let now = chrono::Utc::now().timestamp() as u64;
    let root = home.path().join(".gemini");
    // All three folders count, and so does another vendor's model.
    for (folder, model) in [
        ("antigravity-acp", "gemini-4-carbon"),
        ("antigravity", "claude-sonnet-4-5"),
        ("antigravity-cli", "gemini-4-carbon"),
    ] {
        let path = root.join(folder).join("conversations/c.db");
        conversation(&path, folder, model, now, 40);
    }
    // Other formats in those folders are left alone.
    fs::write(root.join("antigravity/conversations/old.pb"), b"CANARY").unwrap();

    let snapshots = collect_usage_from_home(home.path()).unwrap();

    assert_eq!(snapshots.len(), 1);
    let gemini = &snapshots[0];
    assert_eq!(gemini.provider, "gemini");
    assert_eq!(gemini.today.total_tokens, 3 * 1_123);
    assert_eq!(gemini.today.cache_read_tokens, 3 * 1_000);
    assert_eq!(gemini.all_time_split.total_tokens, 3 * 1_123);
    assert!(!serde_json::to_string(&snapshots)
        .unwrap()
        .contains("CANARY"));
}

#[test]
fn gemini_cli_recordings_are_not_read_as_gemini_usage() {
    let home = tempfile::tempdir().unwrap();
    let chats = home.path().join(".gemini/tmp/project/chats");
    fs::create_dir_all(&chats).unwrap();
    fs::write(
        chats.join("session-1.json"),
        r#"{"sessionId":"s","messages":[{"id":"m","timestamp":"2026-12-01T00:00:00Z","type":"gemini","model":"gemini-2.5-pro","tokens":{"input":5,"output":5,"total":10}}]}"#,
    )
    .unwrap();

    let snapshots = collect_usage_from_home(home.path()).unwrap();

    assert!(snapshots.is_empty());
}

#[test]
fn an_unusable_antigravity_value_does_not_cost_the_other_providers() {
    let home = tempfile::tempdir().unwrap();
    let fixture =
        Path::new(env!("CARGO_MANIFEST_DIR")).join("../../Fixtures/usage/cursor/usage.csv");
    let cache = home.path().join(".config/tokscale/cursor-cache/usage.csv");
    fs::create_dir_all(cache.parent().unwrap()).unwrap();
    fs::copy(fixture, cache).unwrap();
    let now = chrono::Utc::now().timestamp() as u64;
    conversation_with_input(
        &home
            .path()
            .join(".gemini/antigravity-acp/conversations/c.db"),
        "huge",
        "gemini-4-carbon",
        now,
        0,
        // Input and cache at the limit: the total does not fit.
        i64::MAX as u64,
    );

    let snapshots = collect_usage_from_home(home.path()).unwrap();

    let providers: Vec<&str> = snapshots.iter().map(|s| s.provider.as_str()).collect();
    assert_eq!(providers, ["cursor"]);
}
