///|
/// One accepted key whose spelling differs from its signed decimal form.
/// Both positions are one-based. The original string is never replaced.
pub struct IntegerTextDifference {
  row : Int
  column : String
  column_index : Int
  raw : String
  value : Int
  canonical : String
}

///|
/// The audit is complete. Only the differences array is limited.
pub struct IntegerRoundtripPreview {
  audit : IntegerKeyAudit
  difference_count : Int
  differences_truncated : Bool
  differences : Array[IntegerTextDifference]
}

///|
/// Compare every accepted cell with its decimal spelling, independently
/// of conflicts. Keep the first limit differences in input order. A
/// nonpositive limit still counts all differences and returns the full audit.
/// Even at limit=0, issues may include actual text and conflicts retain raw
/// and first_raw. Do not log the whole preview as a redacted summary.
pub fn preview_integer_roundtrip(
  headers : Array[String],
  rows : Array[Array[String]],
  name : String,
  limit~ : Int = 100,
) -> IntegerRoundtripPreview {
  let differences : Array[IntegerTextDifference] = []
  let mut difference_count = 0
  fn record(row : Int, column_index : Int, raw : String, value : Int) -> Unit {
    let canonical = value.to_string(radix=10)
    if raw != canonical {
      difference_count += 1
      if differences.length() < limit {
        differences.push({
          row, column: name, column_index, raw, value, canonical,
        })
      }
    }
  }
  let audit = scan_integer_key(headers, rows, name, on_accepted=record)
  {
    audit,
    difference_count,
    differences_truncated: differences.length() < difference_count,
    differences,
  }
}
