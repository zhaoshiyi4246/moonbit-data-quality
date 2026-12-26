///|
/// Compare parsed values, not key order or a particular escape spelling.
fn read_report(text : String) -> Json raise {
  @json.parse(text, reject_duplicate_keys=true)
}

///|
test "validation distinguishes table, empty, absent and literal null values" {
  let issues = @cellcheck.validate(["id", "qty"], [["null", ""], ["null"]], [
    @cellcheck.column("qty", Integer, required=true),
    @cellcheck.column("region", Text),
    @cellcheck.column("id", Text, unique=true),
  ])
  let report = read_report(@cellcheck.report_json(Validation(issues)))
  assert_eq(report, {
    "version": 1, "kind": "validation", "issue_count": 4, "truncated": false,
    "issues": [
      {
        "row": null, "column": "region", "column_index": null,
        "rule": "missing_column", "reason": "header not found",
        "actual": null, "first_row": null,
      },
      {
        "row": 1, "column": "qty", "column_index": 2, "rule": "required",
        "reason": "empty string", "actual": "", "first_row": null,
      },
      {
        "row": 2, "column": "qty", "column_index": 2, "rule": "missing_cell",
        "reason": "row ends before this column", "actual": null, "first_row": null,
      },
      {
        "row": 2, "column": "id", "column_index": 1, "rule": "unique",
        "reason": "first seen at row 1", "actual": "null", "first_row": 1,
      },
    ],
  })
}

///|
test "text in column, reason and actual survives one JSON round trip" {
  let column = "品名\"\\\n\t"
  let candidate = "新|货\r\n😀"
  let raw = "  \\n\"},\"row\":99,\u0000\b\f\t\r\n\u001fe\u0301中😀  "
  let issues = @cellcheck.validate([column], [[raw]], [
    @cellcheck.column(column, OneOf([candidate])),
  ])
  let text = @cellcheck.report_json(Validation(issues))
  assert_eq(text.contains("\n"), false)
  assert_eq(text.contains("\u0000"), false)
  guard read_report(text) is {
    "issues": [{
      "column": String(name), "actual": String(value), "reason": String(reason),
      "row": 1, "rule": "enum", ..
    }], ..
  } else { fail("expected one intact enum diagnostic") }
  assert_eq(name, column)
  assert_eq(value, raw)
  assert_eq(reason, "expected one of [\{candidate}]")
}

///|
test "a validation limit selects records in rule order without changing the source" {
  let issues = @cellcheck.validate(["id", "qty"], [["x", "3"], ["x", "4"]], [
    @cellcheck.column("qty", IntRange(0, 1)),
    @cellcheck.column("id", Integer, unique=true),
  ])
  let short = read_report(@cellcheck.report_json(Validation(issues), limit=3))
  assert_true(short is {
    "issue_count": 5, "truncated": True,
    "issues": [
      { "row": 1, "column_index": 2, "rule": "range", .. },
      { "row": 1, "column_index": 1, "rule": "integer", .. },
      { "row": 2, "column_index": 2, "rule": "range", .. },
    ], ..
  })
  for limit in [-2147483648, 0] {
    let summary = read_report(@cellcheck.report_json(Validation(issues), limit~))
    assert_true(summary is { "issue_count": 5, "issues": [], "truncated": True, .. })
  }
  let full = read_report(@cellcheck.report_json(Validation(issues), limit=5))
  assert_true(full is {
    "truncated": False, "issues": [_, _, _, _, { "rule": "unique", .. }], ..
  })
  assert_eq(issues.map(d => d.rule), [
    "range", "integer", "range", "integer", "unique",
  ])
  let empty = read_report(@cellcheck.report_json(Validation([]), limit=0))
  assert_true(empty is { "issue_count": 0, "issues": [], "truncated": False, .. })
}

///|
test "the default omits a value found only in the 101st validation detail" {
  let rows = Array::make(100, ["x"])
  rows.push(["omitted"])
  let issues = @cellcheck.validate(["n"], rows, [@cellcheck.column("n", Integer)])
  let text = @cellcheck.report_json(Validation(issues))
  assert_eq(text.contains("omitted"), false)
  guard read_report(text) is {
    "issues": Array(details), "issue_count": 101, "truncated": True, ..
  } else { fail("expected the default cap") }
  assert_eq(details.length(), 100)
  assert_true(details[99] is { "row": 100, .. })
}

///|
test "audit keeps separate numeric and exact origins and excluded values" {
  let audit = @cellcheck.audit_integer_key(["tag", "id"], [
    ["a", "-0"], ["b", "+0"], ["c", "2147483648"], ["d", "+0"],
  ], "id")
  let report = read_report(@cellcheck.report_json(IntegerKey(audit)))
  assert_eq(report, {
    "version": 1, "kind": "integer_key", "column": "id", "column_index": 2,
    "issue_count": 1, "conflict_count": 2, "truncated": false,
    "issues": [{
      "row": 3, "column": "id", "column_index": 2, "rule": "overflow",
      "reason": "outside signed 32-bit range", "actual": "2147483648", "first_row": null,
    }],
    "conflicts": [
      {
        "row": 2, "raw": "+0", "value": 0, "first_row": 1, "first_raw": "-0",
        "first_exact_row": null, "is_new": true,
      },
      {
        "row": 4, "raw": "+0", "value": 0, "first_row": 1, "first_raw": "-0",
        "first_exact_row": 2, "is_new": false,
      },
    ],
  })
}

///|
test "one audit budget covers both arrays in row order, including either tail" {
  for tail in ["?", "1"] {
    let audit = @cellcheck.audit_integer_key(["id"], [
      ["01"], ["1"], [""], ["+1"], [], [tail],
    ], "id")
    let issue_rows = if tail == "?" { [3, 5, 6] } else { [3, 5] }
    let conflict_rows = if tail == "?" { [2, 4] } else { [2, 4, 6] }
    for limit in [-1, 0, 1, 2, 3, 4, 5, 2147483647] {
      let text = @cellcheck.report_json(IntegerKey(audit), limit~)
      guard read_report(text) is {
        "issues": Array(issues), "conflicts": Array(conflicts),
        "issue_count": ni, "conflict_count": nc, "truncated": cut, ..
      } else { fail("expected audit counts and details") }
      assert_eq(ni, Json(issue_rows.length()))
      assert_eq(nc, Json(conflict_rows.length()))
      assert_eq(cut, Json(limit < 5))
      // Every row after the first contributes exactly one event in this fixture.
      let last = limit.max(0).min(5) + 1
      assert_eq(
        issues.map(report_row),
        issue_rows.filter(r => r <= last).map(r => Json(r)),
      )
      assert_eq(
        conflicts.map(report_row),
        conflict_rows.filter(r => r <= last).map(r => Json(r)),
      )
    }
    assert_eq(audit.issues.map(d => d.row), issue_rows.map(r => Some(r)))
    assert_eq(audit.conflicts.map(c => c.row), conflict_rows)
  }
}

///|
test "an empty audit detail array can hide a nonzero count, and limits do not redact" {
  let audit = @cellcheck.audit_integer_key(
    ["external_id"], [["06073"], ["6073"], ["private-note"]], "external_id",
  )
  let first = read_report(@cellcheck.report_json(IntegerKey(audit), limit=1))
  assert_true(first is {
    "issue_count": 1, "conflict_count": 1, "truncated": True,
    "issues": [],
    "conflicts": [{
      "row": 2, "raw": "6073", "first_row": 1, "first_raw": "06073", ..
    }], ..
  })
  let summary = read_report(@cellcheck.report_json(IntegerKey(audit), limit=0))
  assert_true(summary is {
    "column": "external_id", "issue_count": 1, "conflict_count": 1,
    "issues": [], "conflicts": [], "truncated": True, ..
  })
  let other = @cellcheck.audit_integer_key(
    ["id"], [["private-note"], ["06073"], ["6073"]], "id",
  )
  let issue = read_report(@cellcheck.report_json(IntegerKey(other), limit=1))
  assert_true(issue is {
    "issue_count": 1, "conflict_count": 1, "truncated": True,
    "issues": [{ "row": 1, "actual": "private-note", .. }], "conflicts": [], ..
  })
}

///|
fn report_row(item : Json) -> Json raise Failure {
  guard item is { "row": row, .. } else { fail("missing row") }
  row
}

///|
test "audit with no rows distinguishes failed binding from a valid empty key" {
  let ambiguous = @cellcheck.audit_integer_key(["id", "id"], [], "id")
  let bad = read_report(@cellcheck.report_json(IntegerKey(ambiguous)))
  assert_true(bad is {
    "column": "id", "column_index": Null, "conflict_count": 0, "conflicts": [],
    "issues": [{ "row": Null, "column_index": Null, "rule": "ambiguous_column", .. }], ..
  })
  let audit = @cellcheck.audit_integer_key(["id"], [], "id")
  let good = read_report(@cellcheck.report_json(IntegerKey(audit), limit=0))
  assert_true(good is {
    "column_index": 1, "issues": [], "conflicts": [], "truncated": False, ..
  })
}

///|
test "integer audit endpoints stay JSON numbers, identifiers stay strings" {
  let audit = @cellcheck.audit_integer_key(["id"], [
    ["-2147483648"], ["-02147483648"], ["2147483647"], ["+2147483647"],
  ], "id")
  let report = read_report(@cellcheck.report_json(IntegerKey(audit)))
  assert_true(report is {
    "issues": [], "conflicts": [
      { "row": 2, "value": -2147483648, "raw": "-02147483648", .. },
      { "row": 4, "value": 2147483647, "raw": "+2147483647", .. },
    ], ..
  })
}

///|
test "all input errors keep typed codes, zero-based paths and decoded field names" {
  let cases : Array[(String, String, Json, Json)] = [
    ("{", "invalid_json", null, null),
    ("[]", "expected_object", "$", null),
    ("{\"headers\":[]}", "missing_field", "$", "rows"),
    ("{\"headers\":[],\"rows\":[],\"a\\\"b\\n\":0}", "unexpected_field", "$", "a\"b\n"),
    ("{\"headers\":[],\"rows\":[[],{}]}", "expected_array", "$.rows[1]", null),
    ("{\"headers\":[],\"rows\":[[null]]}", "expected_string", "$.rows[0][0]", null),
  ]
  for (text, code, path, field) in cases {
    let error = input_error(text)
    let report = read_report(@cellcheck.report_json(InputError(error), limit=0))
    assert_eq(report, {
      "version": 1, "kind": "input_error", "code": Json(code),
      "path": path, "field": field, "reason": Json(error.describe()),
    })
  }
}
