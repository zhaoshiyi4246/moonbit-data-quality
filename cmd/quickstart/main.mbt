///|
fn quickstart_lines() -> Array[String] {
  let headers = ["state", "qty"]
  let rows = [["new", "1"], ["NEW", "2.5"]]
  let schema = [
    @cellcheck.column("qty", IntRange(1, 10), required=true),
    @cellcheck.column("state", OneOf(["new", "paid"])),
  ]
  let issues = @cellcheck.validate(headers, rows, schema)
  issues.map(issue => issue.describe())
}

///|
fn main {
  for line in quickstart_lines() {
    println(line)
  }
}
