///|
fn expected_lines() -> Array[String] {
  [
    "table | region | missing_column | header not found",
    "row 2 | qty (#3) | integer | expected [+-]?[0-9]+ | '2.5'",
    "row 2 | state (#2) | enum | expected one of [new, paid] | 'NEW'",
    "row 3 | id (#1) | unique | first seen at row 1 | '01'",
    "row 3 | qty (#3) | range | expected 1 <= value <= 10 | '11'",
    "row 4 | id (#1) | required | empty string | ''",
    "row 4 | qty (#3) | overflow | outside signed 32-bit range | '2147483648'",
    "row 5 | qty (#3) | missing_cell | row ends before this column",
  ]
}

///|
test "synthetic orders expose eight issues in stable order" {
  assert_eq(demo_lines(), expected_lines())
}
