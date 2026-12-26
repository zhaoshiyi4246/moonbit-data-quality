///|
let sample : String =
  #|{"headers":["id"],"rows":[["01"],["+1"],[""],["+1"],["?"]]}

///|
fn id_report(text : String) -> String {
  let table = @cellcheck.parse_json_table(text) catch {
    err => return @cellcheck.report_json(InputError(err))
  }
  let audit = @cellcheck.audit_integer_key(table.headers, table.rows, "id")
  @cellcheck.report_json(IntegerKey(audit), limit=3)
}

///|
fn main {
  println(id_report(sample))
}
