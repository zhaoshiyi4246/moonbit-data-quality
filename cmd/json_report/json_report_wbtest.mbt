///|
test "one JSON report per input, including a failed parse" {
  let report = @json.parse(id_report(sample), reject_duplicate_keys=true)
  assert_eq(report, {
    "version": 1, "kind": "integer_key", "column": "id", "column_index": 1,
    "issue_count": 2, "conflict_count": 2, "truncated": true,
    "issues": [{
      "row": 3, "column": "id", "column_index": 1, "rule": "required",
      "reason": "empty string", "actual": "", "first_row": null,
    }],
    "conflicts": [
      {
        "row": 2, "raw": "+1", "value": 1, "first_row": 1, "first_raw": "01",
        "first_exact_row": null, "is_new": true,
      },
      {
        "row": 4, "raw": "+1", "value": 1, "first_row": 1, "first_raw": "01",
        "first_exact_row": 2, "is_new": false,
      },
    ],
  })
  let bad =
    #|{"headers":["id"],"rows":[[1]]}
  let error = @json.parse(id_report(bad), reject_duplicate_keys=true)
  assert_true(error is {
    "kind": "input_error", "code": "expected_string", "path": "$.rows[0][0]", ..
  })
}
