///|
let sample : String =
  #|{"headers":["id"],"rows":[["06073"],["8"]]}

///|
/// A caller's policy for an id column. Only print a decision, a change
/// count and the audit summary for the fixed column name. The full audit
/// can still contain source values, even with the preview limit at zero.
fn review_ids(text : String) -> Array[String] {
  let table = @cellcheck.parse_json_table(text) catch {
    _ => return ["blocked | invalid table"]
  }
  let preview = @cellcheck.preview_integer_roundtrip(
    table.headers, table.rows, "id", limit=0,
  )
  let audit = preview.audit
  let decision = if !audit.issues.is_empty() || !audit.conflicts.is_empty() {
    "blocked"
  } else if preview.difference_count > 0 {
    "review"
  } else {
    "pass"
  }
  [
    "\{decision} | changed=\{preview.difference_count}",
    @cellcheck.report_json(IntegerKey(audit), limit=0),
  ]
}

///|
fn main {
  for line in review_ids(sample) {
    println(line)
  }
}
