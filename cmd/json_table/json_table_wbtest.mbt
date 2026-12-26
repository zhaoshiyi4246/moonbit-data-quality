///|
test "JSON orders distinguish input errors from ordinary validation issues" {
  assert_eq(check_orders(sample), [
    "row 2 | qty (#2) | integer | expected [+-]?[0-9]+",
    "row 3 | id (#1) | unique | first seen at row 1",
    "row 3 | qty (#2) | missing_cell | row ends before this column",
  ])
  let bad =
    #|{"headers":["id","qty"],"rows":[["","bad"],["1",2]]}
  assert_eq(check_orders(bad), ["input | $.rows[1][1]: expected a string"])
}
