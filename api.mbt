///|
/// Non-empty cell constraints. IntRange includes both endpoints.
pub(all) enum Kind {
  Text
  Integer
  IntRange(Int, Int)
  OneOf(Array[String])
}

///|
pub struct Column {
  name : String
  kind : Kind
  required : Bool
  unique : Bool
}

///|
/// The header must exist even when empty cells are permitted.
pub fn column(
  name : String,
  kind : Kind,
  required~ : Bool = false,
  unique~ : Bool = false,
) -> Column {
  { name, kind, required, unique }
}

///|
/// Data rows and physical column positions start at 1.
/// No row denotes a schema/header issue. No actual denotes an absent cell
/// or a table issue. Some("") preserves a present, empty string.
pub struct Diagnostic {
  row : Int?
  column : String
  column_index : Int?
  rule : String
  reason : String
  actual : String?
  first_row : Int?
}

///|
/// A human-readable summary. Cell contents are available separately in actual.
pub fn Diagnostic::describe(self : Diagnostic) -> String {
  let location = match self.row {
    None => "table"
    Some(n) => "row \{n}"
  }
  let label = match self.column_index {
    None => self.column
    Some(i) => "\{self.column} (#\{i})"
  }
  "\{location} | \{label} | \{self.rule} | \{self.reason}"
}

///|
/// Validate decoded strings without changing the inputs. Table issues come
/// first, then cell issues in data-row order and schema declaration order.
pub fn validate(
  headers : Array[String],
  rows : Array[Array[String]],
  schema : Array[Column],
) -> Array[Diagnostic] {
  let issues : Array[Diagnostic] = []
  let fields = bind_schema(headers, schema, issues)
  for i, row in rows {
    for field in fields {
      ignore(check_cell(field, i + 1, row.get(field.offset), issues))
    }
  }
  issues
}
