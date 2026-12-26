///|
let sample : String =
  #|{"headers":["id","qty"],"rows":[["01","3"],["1","2.5"],["01"]]}

///|
fn check_orders(text : String) -> Array[String] {
  let table = @cellcheck.parse_json_table(text) catch {
    err => return ["input | \{err.describe()}"]
  }
  let issues = @cellcheck.validate(table.headers, table.rows, [
    @cellcheck.column("id", Text, required=true, unique=true),
    @cellcheck.column("qty", IntRange(1, 10), required=true),
  ])
  issues.map(issue => issue.describe())
}

///|
fn main {
  for line in check_orders(sample) {
    println(line)
  }
}
