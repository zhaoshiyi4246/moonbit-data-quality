///|
test "report conversion conflicts before excluded cells with both origins" {
  assert_eq(audit_lines(), [
    "row 2 | '1' -> 1 | new | first integer at row 1 '01'",
    "row 3 | '01' -> 1 | existing (same text as row 1) | first integer at row 1 '01'",
    "row 6 | '+1' -> 1 | new | first integer at row 1 '01'",
    "row 7 | '+1' -> 1 | existing (same text as row 6) | first integer at row 1 '01'",
    "row 4 | id (#1) | required | empty string",
    "row 8 | id (#1) | integer | expected [+-]?[0-9]+",
    "row 9 | id (#1) | overflow | outside signed 32-bit range",
  ])
}
