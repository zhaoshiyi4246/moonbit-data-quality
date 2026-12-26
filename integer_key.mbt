///|
/// One later occurrence of a valid integer key. first_row and first_raw
/// identify the earliest row with this integer, even if its spelling differs.
/// first_exact_row points to the first identical string, when one exists.
pub struct IntegerConflict {
  row : Int
  raw : String
  value : Int
  first_row : Int
  first_raw : String
  first_exact_row : Int?
}

///|
/// True when this spelling was unique up to this row, but its integer was not.
pub fn IntegerConflict::is_new(self : IntegerConflict) -> Bool {
  self.first_exact_row is None
}

///|
/// A missing column_index means the requested header could not be bound.
/// issues contains binding failures or cells excluded from both key indexes.
pub struct IntegerKeyAudit {
  column : String
  column_index : Int?
  issues : Array[Diagnostic]
  conflicts : Array[IntegerConflict]
}

///|
/// Preview a required single-column key converted to signed 32-bit integers.
/// Preserve all source strings. Emit at most one conflict per later valid row,
/// not all pairs of equal keys. Both result arrays follow input order.
pub fn audit_integer_key(
  headers : Array[String],
  rows : Array[Array[String]],
  name : String,
) -> IntegerKeyAudit {
  scan_integer_key(headers, rows, name)
}

///|
/// Both entry points share binding, parsing and collision tracking. The
/// optional observer sees every accepted cell, even the first in a group.
fn scan_integer_key(
  headers : Array[String],
  rows : Array[Array[String]],
  name : String,
  on_accepted? : (Int, Int, String, Int) -> Unit,
) -> IntegerKeyAudit {
  let issues : Array[Diagnostic] = []
  let conflicts : Array[IntegerConflict] = []
  let fields = bind_schema(headers, [column(name, Integer, required=true)], issues)
  if fields.length() == 0 {
    return { column: name, column_index: None, issues, conflicts }
  }
  let field = fields[0]
  let first_integer : Map[Int, (Int, String)] = Map([])
  let first_exact : Map[String, Int] = Map([])
  for i, row in rows {
    let pos = i + 1
    let cell = row.get(field.offset)
    let parsed = check_cell(field, pos, cell, issues)
    match (cell, parsed) {
      (Some(raw), Some(value)) => {
        if on_accepted is Some(visit) {
          visit(pos, field.offset + 1, raw, value)
        }
        let first_exact_row = first_exact.get(raw)
        match first_integer.get(value) {
          None => { first_integer[value] = (pos, raw) }
          Some((first_row, first_raw)) =>
            conflicts.push({
              row: pos, raw, value, first_row, first_raw, first_exact_row,
            })
        }
        // Remember a new spelling even if its integer was already present.
        if first_exact_row is None {
          first_exact[raw] = pos
        }
      }
      _ => ()
    }
  }
  { column: name, column_index: Some(field.offset + 1), issues, conflicts }
}
