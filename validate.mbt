///|
priv struct BoundColumn {
  spec : Column
  offset : Int
  seen : Map[String, Int]
}

///|
fn schema_error(spec : Column) -> String? {
  if spec.name == "" {
    return Some("empty column name")
  }
  match spec.kind {
    IntRange(lo, hi) =>
      if lo > hi { Some("lower bound \{lo} exceeds \{hi}") } else { None }
    OneOf(values) =>
      if values.length() == 0 || values.contains("") {
        Some("expected at least one choice and no empty choice")
      } else {
        None
      }
    _ => None
  }
}

///|
fn bind_schema(
  headers : Array[String],
  schema : Array[Column],
  issues : Array[Diagnostic],
) -> Array[BoundColumn] {
  // An offset of -1 marks an ambiguous name and is never used for indexing.
  let offsets : Map[String, Int] = Map([])
  for i, name in headers {
    offsets[name] = if offsets.get(name) is Some(_) { -1 } else { i }
  }
  let declared : Map[String, Bool] = Map([])
  let fields : Array[BoundColumn] = []
  for spec in schema {
    let name = spec.name
    fn reject(rule : String, reason : String) -> Unit {
      issues.push({
        row: None, column: name, column_index: None, rule, reason,
        actual: None, first_row: None,
      })
    }
    if declared.get(name) is Some(_) {
      reject("schema", "duplicate declaration, first declaration retained")
      continue
    }
    declared[name] = true
    if schema_error(spec) is Some(reason) {
      reject("schema", reason)
      continue
    }
    match offsets.get(name) {
      None => reject("missing_column", "header not found")
      Some(offset) =>
        if offset < 0 {
          reject("ambiguous_column", "multiple headers with this name")
        } else {
          fields.push({ spec, offset, seen: Map([]) })
        }
    }
  }
  fields
}

///|
/// Return the parsed integer when available so the key audit can reuse it.
/// Parsing success is independent of range and uniqueness diagnostics.
fn check_cell(
  field : BoundColumn,
  row : Int,
  actual : String?,
  issues : Array[Diagnostic],
) -> Int? {
  let spec = field.spec
  let mut parsed : Int? = None
  fn report(rule : String, reason : String, first_row : Int?) -> Unit {
    issues.push({
      row: Some(row), column: spec.name, column_index: Some(field.offset + 1),
      rule, reason, actual, first_row,
    })
  }
  match actual {
    None => report("missing_cell", "row ends before this column", None)
    Some("") =>
      if spec.required {
        report("required", "empty string", None)
      }
    Some(raw) => {
      match spec.kind {
        Text => ()
        OneOf(values) =>
          if !values.contains(raw) {
            let choices = values.join(", ")
            report("enum", "expected one of [\{choices}]", None)
          }
        Integer | IntRange(_, _) =>
          match decimal(raw) {
            Malformed => report("integer", "expected [+-]?[0-9]+", None)
            Overflow => report("overflow", "outside signed 32-bit range", None)
            Parsed(n) => {
              parsed = Some(n)
              if spec.kind is IntRange(lo, hi) {
                if n < lo || n > hi {
                  report("range", "expected \{lo} <= value <= \{hi}", None)
                }
              }
            }
          }
      }
      // Uniqueness is independent of validity and uses the original spelling.
      if spec.unique {
        match field.seen.get(raw) {
          None => { field.seen[raw] = row }
          Some(first) => report("unique", "first seen at row \{first}", Some(first))
        }
      }
    }
  }
  parsed
}
