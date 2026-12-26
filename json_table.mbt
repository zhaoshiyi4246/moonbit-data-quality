///|
/// Decoded text for validate and audit_integer_key. Row widths are preserved.
pub struct JsonTable {
  headers : Array[String]
  rows : Array[Array[String]]
}

///|
/// Field errors carry a name. Array and string errors carry a zero-based
/// JSON path. InvalidJson carries the standard parser's explanation.
#derive(Eq, Debug)
pub(all) suberror JsonTableError {
  InvalidJson(String)
  ExpectedObject
  MissingField(String)
  UnexpectedField(String)
  ExpectedArray(String)
  ExpectedString(String)
}

///|
pub fn JsonTableError::describe(self : JsonTableError) -> String {
  match self {
    InvalidJson(reason) => "invalid JSON: \{reason}"
    ExpectedObject => "$: expected an object with headers and rows"
    MissingField(name) => "$: missing field \{name.escape()}"
    UnexpectedField(name) => "$: unexpected field \{name.escape()}"
    ExpectedArray(path) => "\{path}: expected an array"
    ExpectedString(path) => "\{path}: expected a string"
  }
}

///|
/// Decode one object with exactly two fields, headers and rows. Reject
/// duplicate object keys, including equivalent spellings after unescaping.
/// Schema checks and integer conversion remain the caller's choice.
pub fn parse_json_table(text : String) -> JsonTable raise JsonTableError {
  let value = @json.parse(text, reject_duplicate_keys=true) catch {
    err => raise InvalidJson(err.to_string())
  }
  guard value is Object(fields) else { raise ExpectedObject }
  guard fields.get("headers") is Some(header) else {
    raise MissingField("headers")
  }
  guard fields.get("rows") is Some(data) else { raise MissingField("rows") }
  for name in fields.keys() {
    if name != "headers" && name != "rows" {
      raise UnexpectedField(name)
    }
  }
  let headers = json_strings(header, None)
  guard data is Array(items) else { raise ExpectedArray("$.rows") }
  let rows = items.mapi((i, item) => json_strings(item, Some(i)))
  { headers, rows }
}

///|
/// Build the path only on failure. None denotes the header array.
fn json_strings(value : Json, row : Int?) -> Array[String] raise JsonTableError {
  fn path() -> String {
    match row {
      None => "$.headers"
      Some(i) => "$.rows[\{i}]"
    }
  }
  guard value is Array(items) else { raise ExpectedArray(path()) }
  items.mapi((j, item) => {
    guard item is String(text) else { raise ExpectedString("\{path()}[\{j}]") }
    text
  })
}
