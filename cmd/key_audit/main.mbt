///|
/// Synthetic identifiers only. Show both origins for a repeated spelling.
fn audit_lines() -> Array[String] {
  let rows = [
    ["01"], ["1"], ["01"], [""], ["02"],
    ["+1"], ["+1"], ["?"], ["2147483648"],
  ]
  let audit = @cellcheck.audit_integer_key(["id"], rows, "id")
  let lines : Array[String] = []
  for c in audit.conflicts {
    let kind = match c.first_exact_row {
      None => "new"
      Some(n) => "existing (same text as row \{n})"
    }
    let origin = "first integer at row \{c.first_row} '\{c.first_raw}'"
    lines.push("row \{c.row} | '\{c.raw}' -> \{c.value} | \{kind} | \{origin}")
  }
  for issue in audit.issues {
    lines.push(issue.describe())
  }
  lines
}

///|
fn main {
  for line in audit_lines() {
    println(line)
  }
}
