///|
test "a lone 06073 is valid and has no conflict in the original audit or JSON" {
  let audit = @cellcheck.audit_integer_key(["id"], [["06073"]], "id")
  assert_eq(audit.column_index, Some(1))
  assert_eq(audit.issues.length(), 0)
  assert_eq(audit.conflicts.length(), 0)
  let json = @cellcheck.report_json(IntegerKey(audit), limit=0)
  let expected : Json = {
    "version": 1, "kind": "integer_key", "column": "id", "column_index": 1,
    "issue_count": 0, "conflict_count": 0, "truncated": false,
    "issues": [], "conflicts": [],
  }
  assert_eq(@json.parse(json, reject_duplicate_keys=true), expected)
  let preview = @cellcheck.preview_integer_roundtrip(["id"], [["06073"]], "id", limit=0)
  assert_eq(preview.difference_count, 1)
  assert_eq(preview.differences_truncated, true)
  let report = @cellcheck.report_json(IntegerKey(preview.audit), limit=0)
  assert_eq(@json.parse(report, reject_duplicate_keys=true), expected)
}

///|
test "one unique key can change spelling without a collision" {
  let headers = ["tag", "id"]
  let rows = [["a", "06073"]]
  let preview = @cellcheck.preview_integer_roundtrip(headers, rows, "id")
  assert_eq(preview.audit.issues.length(), 0)
  assert_eq(preview.audit.conflicts.length(), 0)
  assert_eq(preview.difference_count, 1)
  assert_eq(preview.differences_truncated, false)
  let d = preview.differences[0]
  assert_eq((d.row, d.column, d.column_index), (1, "id", 2))
  assert_eq((d.raw, d.value, d.canonical), ("06073", 6073, "6073"))
  assert_eq(headers, ["tag", "id"])
  assert_eq(rows, [["a", "06073"]])
}

///|
test "signed decimal spellings use one zero and preserve both int32 endpoints" {
  let padded = "0".repeat(256) + "42"
  let samples : Array[(String, Int, String)] = [
    ("0", 0, "0"), ("-0", 0, "0"), ("+0", 0, "0"), ("000", 0, "0"),
    ("-000", 0, "0"), ("+000", 0, "0"), ("7", 7, "7"), ("+7", 7, "7"),
    ("-7", -7, "-7"), ("+007", 7, "7"), ("-007", -7, "-7"), (padded, 42, "42"),
    ("2147483647", 2147483647, "2147483647"),
    ("+02147483647", 2147483647, "2147483647"),
    ("-2147483648", -2147483648, "-2147483648"),
    ("-02147483648", -2147483648, "-2147483648"),
  ]
  for (raw, value, canonical) in samples {
    let result = @cellcheck.preview_integer_roundtrip(["id"], [[raw]], "id")
    assert_eq(result.audit.issues.length(), 0)
    assert_eq(result.audit.conflicts.length(), 0)
    if raw == canonical {
      assert_eq(result.difference_count, 0)
      assert_eq(result.differences.length(), 0)
    } else {
      assert_eq(result.difference_count, 1)
      let d = result.differences[0]
      assert_eq((d.raw, d.value, d.canonical), (raw, value, canonical))
    }
  }
}

///|
test "missing, blank, whitespace, malformed and overflowing cells stay issues only" {
  let rows = [
    [], [""], [" "], [" 01"], ["1 "], ["\t2"], ["3\n"], ["\u00a04"],
    ["+"], ["-"], ["++1"], ["１"], ["−1"], ["1.0"], ["1e3"],
    ["2147483648"], ["-2147483649"], ["+002147483648"], ["99999999999x"],
    ["05"],
  ]
  let result = @cellcheck.preview_integer_roundtrip(["id"], rows, "id")
  let issues = result.audit.issues
  assert_eq(issues.map(d => d.rule), [
    "missing_cell", "required", "integer", "integer", "integer", "integer",
    "integer", "integer", "integer", "integer", "integer", "integer",
    "integer", "integer", "integer", "overflow", "overflow", "overflow", "integer",
  ])
  for i, issue in issues {
    assert_eq((issue.row, issue.actual), (Some(i + 1), rows[i].get(0)))
  }
  assert_eq(result.audit.conflicts.length(), 0)
  assert_eq(result.differences.map(d => (d.row, d.raw, d.canonical)), [
    (20, "05", "5"),
  ])
}

///|
test "differences are per occurrence and independent of both conflict origins" {
  let rows = [["06073"], ["6073"], ["06073"], ["+6073"], ["+6073"], ["8"]]
  let result = @cellcheck.preview_integer_roundtrip(["id"], rows, "id")
  assert_eq(result.differences.map(d => d.row), [1, 3, 4, 5])
  for d in result.differences {
    assert_eq(d.raw, rows[d.row - 1][0])
    assert_eq(d.canonical, "6073")
  }
  let conflicts = result.audit.conflicts
  assert_eq(conflicts.map(c => (c.row, c.is_new(), c.first_exact_row)), [
    (2, true, None), (3, false, Some(1)), (4, true, None), (5, false, Some(4)),
  ])
  for c in conflicts {
    assert_eq((c.first_row, c.first_raw, c.value), (1, "06073", 6073))
  }
  assert_eq(rows, [["06073"], ["6073"], ["06073"], ["+6073"], ["+6073"], ["8"]])
}

///|
test "binding failures never scan cells and empty data produces no differences" {
  for (headers, name, rule) in [
    (["ID"], "id", "missing_column"),
    (["id", "id"], "id", "ambiguous_column"),
    ([""], "", "schema"),
  ] {
    let result = @cellcheck.preview_integer_roundtrip(headers, [["01"], ["?"]], name)
    assert_eq(result.audit.column_index, None)
    assert_eq(result.audit.issues.map(d => (d.rule, d.row)), [(rule, None)])
    assert_eq(result.difference_count, 0)
    assert_eq(result.differences.length(), 0)
    assert_eq(result.differences_truncated, false)
  }
  let empty = @cellcheck.preview_integer_roundtrip(["id"], [], "id", limit=0)
  assert_eq(empty.audit.column_index, Some(1))
  assert_eq(empty.audit.issues.length(), 0)
  assert_eq(empty.difference_count, 0)
  assert_eq(empty.differences_truncated, false)
}

///|
test "only the difference details are capped by default, even for repeated text" {
  let rows = Array::make(101, ["+1"])
  let result = @cellcheck.preview_integer_roundtrip(["id"], rows, "id")
  assert_eq(result.difference_count, 101)
  assert_eq(result.differences.length(), 100)
  assert_eq(result.differences[99].row, 100)
  assert_eq(result.differences_truncated, true)
  assert_eq(result.audit.conflicts.length(), 100)
  assert_eq(result.audit.conflicts[99].row, 101)
  assert_eq(result.audit.conflicts[99].first_exact_row, Some(1))
}

///|
test "both scan paths retain the complete mixed audit even at zero preview limit" {
  let headers = ["tag", "id"]
  let rows = [
    ["a", "06073"], ["b", "private-note"], ["c", "+6073"], ["d"],
    ["e", "-0"], ["f", "2147483648"], ["g", "+6073"], ["h", ""],
    ["i", "0"], ["j", "06073"], ["k", "7"],
  ]
  // Both APIs share a scan. Check all public fields against hand-labelled
  // rows without using either API or the JSON encoder to compute expectations.
  fn check_mixed(audit : @cellcheck.IntegerKeyAudit) -> Unit raise {
    assert_eq((audit.column, audit.column_index), ("id", Some(2)))
    assert_eq(audit.issues.map(d => (
      d.row, d.column, d.column_index, d.rule, d.reason, d.actual, d.first_row,
    )), [
      (Some(2), "id", Some(2), "integer", "expected [+-]?[0-9]+", Some("private-note"), None),
      (Some(4), "id", Some(2), "missing_cell", "row ends before this column", None, None),
      (Some(6), "id", Some(2), "overflow", "outside signed 32-bit range", Some("2147483648"), None),
      (Some(8), "id", Some(2), "required", "empty string", Some(""), None),
    ])
    assert_eq(audit.conflicts.map(c => (
      c.row, c.raw, c.value, c.first_row, c.first_raw, c.first_exact_row, c.is_new(),
    )), [
      (3, "+6073", 6073, 1, "06073", None, true),
      (7, "+6073", 6073, 1, "06073", Some(3), false),
      (9, "0", 0, 5, "-0", None, true),
      (10, "06073", 6073, 1, "06073", Some(1), false),
    ])
  }
  check_mixed(@cellcheck.audit_integer_key(headers, rows, "id"))
  for limit in [0, 2, 5] {
    let preview = @cellcheck.preview_integer_roundtrip(headers, rows, "id", limit~)
    check_mixed(preview.audit)
    assert_eq(preview.difference_count, 5)
    assert_eq(preview.differences_truncated, limit < 5)
    let changed_rows = [1, 3, 5, 7, 10]
    assert_eq(preview.differences.map(d => d.row), changed_rows[:limit].to_owned())
  }
}

///|
test "preview truncation and the version 1 JSON record budget are independent" {
  let rows = [["01"], ["?"], ["1"], [""], ["+1"], ["+1"], ["02"]]
  let original = @cellcheck.audit_integer_key(["id"], rows, "id")
  for limit in [-2147483648, 0, 1, 2, 3, 4, 2147483647] {
    let result = @cellcheck.preview_integer_roundtrip(["id"], rows, "id", limit~)
    let expected = [1, 5, 6, 7]
    let kept = limit.max(0).min(expected.length())
    assert_eq(result.difference_count, 4)
    assert_eq(result.differences_truncated, limit < 4)
    assert_eq(result.differences.map(d => d.row), expected[:kept].to_owned())
    assert_eq(result.audit.issues.map(d => d.row), [Some(2), Some(4)])
    assert_eq(result.audit.conflicts.map(c => c.row), [3, 5, 6])
    for budget in [0, 1, 2, 3, 5] {
      let before = @cellcheck.report_json(IntegerKey(original), limit=budget)
      let after = @cellcheck.report_json(IntegerKey(result.audit), limit=budget)
      let report = @json.parse(after, reject_duplicate_keys=true)
      assert_eq(report, @json.parse(before))
      if budget == 2 {
        assert_true(report is {
          "version": 1, "kind": "integer_key", "truncated": True,
          "issue_count": 2, "conflict_count": 3,
          "issues": [{ "row": 2, "rule": "integer", .. }],
          "conflicts": [{ "row": 3, "first_row": 1, "first_raw": "01", .. }],
          ..
        })
      }
    }
  }
}
