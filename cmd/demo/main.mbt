///|
/// Synthetic order data only. This demo deliberately prints rejected values.
fn demo_lines() -> Array[String] {
  let headers = ["id", "state", "qty"]
  let rows = [
    ["01", "new", "1"],
    ["1", "NEW", "2.5"],
    ["01", "paid", "11"],
    ["", "paid", "2147483648"],
    ["02", "new"],
  ]
  let schema = [
    @cellcheck.column("id", Integer, required=true, unique=true),
    @cellcheck.column("qty", IntRange(1, 10), required=true),
    @cellcheck.column("state", OneOf(["new", "paid"])),
    @cellcheck.column("region", Text),
  ]
  let lines : Array[String] = []
  for issue in @cellcheck.validate(headers, rows, schema) {
    let summary = issue.describe()
    match issue.actual {
      None => lines.push(summary)
      Some(value) => lines.push("\{summary} | '\{value}'")
    }
  }
  lines
}

///|
fn main {
  for line in demo_lines() {
    println(line)
  }
}
