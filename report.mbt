///|
/// A completed result to export. Reporting never runs checks or parses input.
pub(all) enum Report {
  Validation(Array[Diagnostic])
  IntegerKey(IntegerKeyAudit)
  InputError(JsonTableError)
}

///|
/// Export one version 1 JSON document, including unredacted source values.
/// Pass an audit with both arrays in their original order. The merge neither
/// sorts nor validates them. An empty array can have a nonzero total when
/// the other category uses the budget. A conflict may expose an earlier
/// cell's first_raw even if that cell has no detail of its own.
/// limit bounds the total number of detail records, not the size of strings
/// or the cost of validation. Nonpositive limits keep only counts and metadata.
/// InputError always describes a single failed parse and has no detail arrays.
pub fn report_json(report : Report, limit~ : Int = 100) -> String {
  let budget = limit.max(0)
  let document : Json = match report {
    Validation(issues) => {
      let count = budget.min(issues.length())
      {
        "version": 1,
        "kind": "validation",
        "issue_count": Json(issues.length()),
        "truncated": Json(count < issues.length()),
        "issues": Json::array(issues[:count].map(diagnostic_value)),
      }
    }
    IntegerKey(audit) => audit_value(audit, budget)
    InputError(error) => input_error_value(error)
  }
  document.stringify()
}

///|
/// The standard Option encoding wraps Some in an array. The report uses
/// a scalar or explicit null, including for a present empty string.
fn[T : ToJson] nullable(value : T?) -> Json {
  match value {
    None => @json.null
    Some(x) => Json(x)
  }
}

///|
fn diagnostic_value(d : Diagnostic) -> Json {
  {
    "row": nullable(d.row),
    "column": Json(d.column),
    "column_index": nullable(d.column_index),
    "rule": Json(d.rule),
    "reason": Json(d.reason),
    "actual": nullable(d.actual),
    "first_row": nullable(d.first_row),
  }
}

///|
fn conflict_value(c : IntegerConflict) -> Json {
  {
    "row": Json(c.row),
    "raw": Json(c.raw),
    "value": Json(c.value),
    "first_row": Json(c.first_row),
    "first_raw": Json(c.first_raw),
    "first_exact_row": nullable(c.first_exact_row),
    "is_new": Json(c.is_new()),
  }
}

///|
/// Spend one shared budget in source order. Both source arrays are already
/// ordered. Only visit the requested prefix and keep the two categories apart.
fn audit_value(audit : IntegerKeyAudit, budget : Int) -> Json {
  let issues : Array[Json] = []
  let conflicts : Array[Json] = []
  for _ in 0..<budget {
    let issue = audit.issues.get(issues.length())
    let conflict = audit.conflicts.get(conflicts.length())
    match (issue, conflict) {
      (None, None) => break
      (Some(d), None) => issues.push(diagnostic_value(d))
      (None, Some(c)) => conflicts.push(conflict_value(c))
      (Some(d), Some(c)) =>
        if d.row.unwrap_or(0) <= c.row {
          issues.push(diagnostic_value(d))
        } else {
          conflicts.push(conflict_value(c))
        }
    }
  }
  let truncated = issues.length() < audit.issues.length() ||
    conflicts.length() < audit.conflicts.length()
  {
    "version": 1,
    "kind": "integer_key",
    "column": Json(audit.column),
    "column_index": nullable(audit.column_index),
    "issue_count": Json(audit.issues.length()),
    "conflict_count": Json(audit.conflicts.length()),
    "truncated": Json(truncated),
    "issues": Json::array(issues),
    "conflicts": Json::array(conflicts),
  }
}

///|
/// JSON input paths are zero-based. Never infer a table row from parser prose.
fn input_error_value(error : JsonTableError) -> Json {
  let (code, path, field) = match error {
    InvalidJson(_) => ("invalid_json", None, None)
    ExpectedObject => ("expected_object", Some("$"), None)
    MissingField(name) => ("missing_field", Some("$"), Some(name))
    UnexpectedField(name) => ("unexpected_field", Some("$"), Some(name))
    ExpectedArray(path) => ("expected_array", Some(path), None)
    ExpectedString(path) => ("expected_string", Some(path), None)
  }
  {
    "version": 1,
    "kind": "input_error",
    "code": Json(code),
    "path": nullable(path),
    "field": nullable(field),
    "reason": Json(error.describe()),
  }
}
