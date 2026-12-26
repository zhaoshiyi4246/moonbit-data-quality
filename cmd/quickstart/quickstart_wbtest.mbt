///|
test "quickstart preserves physical positions and reports in schema order" {
  assert_eq(quickstart_lines(), [
    "row 2 | qty (#2) | integer | expected [+-]?[0-9]+",
    "row 2 | state (#1) | enum | expected one of [new, paid]",
  ])
}
