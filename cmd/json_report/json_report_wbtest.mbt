///|
test "one JSON report per input, including a failed parse" {
  let report = @json.parse(id_report(sample), reject_duplicate_keys=true)
  assert_true(report is {
    "version": 1,
    "kind": "integer_key",
    "issue_count": 2,
    "conflict_count": 2,
    "truncated": True,
    "issues": [{ "row": 3, "rule": "required", .. }],
    "conflicts": [
      { "row": 2, "is_new": True, "first_exact_row": Null, .. },
      { "row": 4, "is_new": False, "first_exact_row": 2, "first_row": 1, .. },
    ],
    ..
  })
  let bad =
    #|{"headers":["id"],"rows":[[1]]}
  let error = @json.parse(id_report(bad), reject_duplicate_keys=true)
  assert_true(error is {
    "kind": "input_error", "code": "expected_string", "path": "$.rows[0][0]", ..
  })
}
