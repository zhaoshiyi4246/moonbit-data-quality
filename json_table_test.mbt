///|
test "JSON strings flow unchanged into literal and integer key checks" {
  let text =
    #|{
    #|  "rows": [["  A ", "01"], ["", "1"], ["null", "\u0030\u0031"], ["B", "+1"]],
    #|  "headers": ["tag", "id"]
    #|}
  let table = @cellcheck.parse_json_table(text)
  assert_eq(table.headers, ["tag", "id"])
  assert_eq(table.rows, [
    ["  A ", "01"], ["", "1"], ["null", "01"], ["B", "+1"],
  ])
  let issues = @cellcheck.validate(table.headers, table.rows, [
    @cellcheck.column("id", Text, unique=true),
  ])
  assert_eq(issues.map(d => (d.rule, d.row, d.first_row)), [
    ("unique", Some(3), Some(1)),
  ])
  let audit = @cellcheck.audit_integer_key(table.headers, table.rows, "id")
  assert_eq(audit.issues.length(), 0)
  assert_eq(audit.conflicts.map(c => (c.raw, c.first_raw, c.is_new())), [
    ("1", "01", true), ("01", "01", false), ("+1", "01", true),
  ])
}

///|
test "empty tables allow zero columns or a header without data" {
  let empty = @cellcheck.parse_json_table("{\"headers\":[],\"rows\":[]}")
  assert_eq(empty.headers, [])
  assert_eq(empty.rows, [])
  let named = @cellcheck.parse_json_table("{\"headers\":[\"id\"],\"rows\":[]}")
  assert_eq(named.headers, ["id"])
  assert_eq(named.rows, [])
}

///|
test "decode JSON escapes once without trimming or normalizing Unicode" {
  let text =
    #|{"headers":["a\"b","\u540d"],"rows":[["x\\y\/z\n\t\r","中\uD83D\uDE00"],["\\n","e\u0301"]]}
  let table = @cellcheck.parse_json_table(text)
  assert_eq(table.headers, ["a\"b", "名"])
  assert_eq(table.rows, [["x\\y/z\n\t\r", "中😀"], ["\\n", "e\u0301"]])
}

///|
test "leave duplicate headers, absent cells, blanks and surplus values to validate" {
  let text =
    #|{"headers":["id","id","qty"],"rows":[[],["a","b",""],["c","d","2","extra"]]}
  let table = @cellcheck.parse_json_table(text)
  assert_eq(table.headers, ["id", "id", "qty"])
  assert_eq(table.rows, [[], ["a", "b", ""], ["c", "d", "2", "extra"]])
  let issues = @cellcheck.validate(table.headers, table.rows, [
    @cellcheck.column("id", Text),
    @cellcheck.column("qty", Integer, required=true),
  ])
  assert_eq(issues.map(d => (d.rule, d.actual)), [
    ("ambiguous_column", None), ("missing_cell", None), ("required", Some("")),
  ])
}

///|
fn input_error(text : String) -> @cellcheck.JsonTableError raise Failure {
  ignore(@cellcheck.parse_json_table(text)) catch {
    err => return err
  }
  fail("unexpectedly accepted JSON table")
}

///|
test "reject malformed or trailing JSON and duplicate decoded object keys" {
  for text in [
    "", "{", "{\"headers\":[],\"rows\":[],}", "{\"headers\":[],\"rows\":[]} []",
    "{\"headers\":[],\"rows\":[[\"\\q\"]]}",
    "{\"headers\":[],\"rows\":[[\"\\uD800\"]]}",
    "{\"headers\":[],\"rows\":[[1]],\"rows\":[]}",
    "{\"headers\":[],\"he\\u0061ders\":[],\"rows\":[]}",
  ] {
    let error = input_error(text)
    guard error is InvalidJson(reason) else {
      fail("expected parser error")
    }
    assert_eq(reason.is_empty(), false)
    assert_eq(error.describe(), "invalid JSON: \{reason}")
  }
}

///|
test "require exactly the two named fields in an object" {
  for text in ["null", "[]", "\"table\"", "42", "false"] {
    assert_eq(input_error(text), ExpectedObject)
  }
  assert_eq(input_error("{}"), MissingField("headers"))
  assert_eq(input_error("{\"Headers\":[],\"rows\":[]}"), MissingField("headers"))
  assert_eq(input_error("{\"headers\":[]}"), MissingField("rows"))
  let extra =
    #|{"headers":[],"rows":[],"schema":{}}
  assert_eq(input_error(extra), UnexpectedField("schema"))
}

///|
test "locate non-array fields and non-array rows" {
  let headers =
    #|{"headers":null,"rows":[]}
  let rows =
    #|{"headers":[],"rows":{}}
  assert_eq(input_error(headers), ExpectedArray("$.headers"))
  assert_eq(input_error(rows), ExpectedArray("$.rows"))
  for row in ["null", "\"x\"", "1", "true", "{\"id\":\"1\"}"] {
    let text =
      $|{"headers":["id"],"rows":[[],\{row}]}
    assert_eq(input_error(text), ExpectedArray("$.rows[1]"))
  }
}

///|
test "reject every non-string type in headers and cells, even beyond the header" {
  for token in [
    "0", "-1.5", "1e3", "9007199254740993", "true", "false", "null", "[]", "{}",
  ] {
    let header =
      $|{"headers":["id",\{token}],"rows":[]}
    assert_eq(input_error(header), ExpectedString("$.headers[1]"))
    let cell =
      $|{"headers":["id"],"rows":[[\{token}]]}
    assert_eq(input_error(cell), ExpectedString("$.rows[0][0]"))
    let surplus =
      $|{"headers":["id"],"rows":[["ok"],["a","b",\{token}]]}
    assert_eq(input_error(surplus), ExpectedString("$.rows[1][2]"))
  }
}
