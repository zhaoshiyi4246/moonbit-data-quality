///|
test "the original order IDs gain one collision and keep one exact duplicate" {
  let rows = [["01"], ["1"], ["01"], [""], ["02"]]
  let literal = @cellcheck.validate(["id"], rows, [
    @cellcheck.column("id", Integer, required=true, unique=true),
  ])
  assert_eq(literal.map(d => d.rule), ["unique", "required"])
  assert_eq(literal[0].row, Some(3))
  let audit = @cellcheck.audit_integer_key(["id"], rows, "id")
  assert_eq(audit.issues.length(), 1)
  assert_eq(audit.issues[0].row, Some(4))
  assert_eq(audit.issues[0].rule, "required")
  assert_eq(audit.conflicts.length(), 2)
  let added = audit.conflicts[0]
  assert_eq(added.is_new(), true)
  assert_eq(added.row, 2)
  assert_eq(added.raw, "1")
  assert_eq(added.value, 1)
  assert_eq(added.first_row, 1)
  assert_eq(added.first_raw, "01")
  assert_eq(added.first_exact_row, None)
  let existing = audit.conflicts[1]
  assert_eq(existing.is_new(), false)
  assert_eq(existing.row, 3)
  assert_eq(existing.first_exact_row, Some(1))
  assert_eq(rows, [["01"], ["1"], ["01"], [""], ["02"]])
}

///|
test "exact and converted origins can differ, indexes reset per audit" {
  let rows = [["x", "01"], ["x", "+1"], ["y", "+1"], ["x", "+1"]]
  let audit = @cellcheck.audit_integer_key(["tag", "id"], rows, "id")
  assert_eq(audit.column, "id")
  assert_eq(audit.column_index, Some(2))
  assert_eq(audit.issues.length(), 0)
  assert_eq(audit.conflicts.map(c => c.is_new()), [true, false, false])
  for c in audit.conflicts {
    assert_eq(c.first_row, 1)
    assert_eq(c.first_raw, "01")
    assert_eq(c.raw, "+1")
  }
  assert_eq(audit.conflicts[1].first_exact_row, Some(2))
  assert_eq(audit.conflicts[2].first_exact_row, Some(2))
  let fresh = @cellcheck.audit_integer_key(["id"], [["+1"], ["2"]], "id")
  assert_eq(fresh.conflicts.length(), 0)
}

///|
test "signs, negative zero, long leading zeros and int32 endpoints" {
  let audit = @cellcheck.audit_integer_key(["id"], [
    ["-0"], ["+0"], ["0000000000000000000"], ["0"],
    ["-01"], ["-1"], ["1"],
    ["-2147483648"], ["-02147483648"],
    ["2147483647"], ["+2147483647"],
  ], "id")
  assert_eq(audit.issues.length(), 0)
  assert_eq(audit.conflicts.map(c => c.row), [2, 3, 4, 6, 9, 11])
  assert_eq(audit.conflicts.map(c => c.first_row), [1, 1, 1, 5, 8, 10])
  assert_eq(audit.conflicts.map(c => c.value), [
    0, 0, 0, -1, -2147483648, 2147483647,
  ])
  for c in audit.conflicts {
    assert_eq(c.is_new(), true)
  }
}

///|
test "reject unusable cells without adding them to either index" {
  let rows = [
    ["?"], ["?"], [""], [""], [], [" "], ["-"], ["１"], ["2.0"],
    ["2147483648"], ["2147483648"], ["-2147483649"], ["99999999999x"],
    ["-2147483648"], ["0"], ["00"],
  ]
  let audit = @cellcheck.audit_integer_key(["id"], rows, "id")
  assert_eq(audit.issues.map(d => d.rule), [
    "integer", "integer", "required", "required", "missing_cell", "integer",
    "integer", "integer", "integer", "overflow", "overflow", "overflow", "integer",
  ])
  for i, d in audit.issues {
    assert_eq(d.row, Some(i + 1))
    assert_eq(d.column_index, Some(1))
    assert_eq(d.actual, rows[i].get(0))
  }
  assert_eq(audit.conflicts.length(), 1)
  assert_eq(audit.conflicts[0].row, 16)
  assert_eq(audit.conflicts[0].first_row, 15)
}

///|
test "binding failures are reported once, empty data with a valid header is fine" {
  let rows = [["01"], ["1"]]
  let missing = @cellcheck.audit_integer_key(["ID"], rows, "id")
  assert_eq(missing.column_index, None)
  assert_eq(missing.issues.map(d => d.rule), ["missing_column"])
  assert_eq(missing.conflicts.length(), 0)
  let duplicate = @cellcheck.audit_integer_key(["id", "id"], rows, "id")
  assert_eq(duplicate.issues.map(d => d.rule), ["ambiguous_column"])
  assert_eq(duplicate.conflicts.length(), 0)
  let invalid = @cellcheck.audit_integer_key([""], rows, "")
  assert_eq(invalid.issues.map(d => d.rule), ["schema"])
  let empty = @cellcheck.audit_integer_key(["id"], [], "id")
  assert_eq(empty.issues.length(), 0)
  assert_eq(empty.conflicts.length(), 0)
}

///|
test "512 valid triples agree with direct comparisons of hand-labelled integers" {
  let samples = [
    ("0", 0), ("-0", 0), ("+0", 0), ("01", 1),
    ("1", 1), ("+1", 1), ("-1", -1), ("-01", -1),
  ]
  let mut checked = 0
  for a in samples {
    for b in samples {
      for c in samples {
        let triplet = [a, b, c]
        let rows = triplet.map(pair => [pair.0])
        let audit = @cellcheck.audit_integer_key(["id"], rows, "id")
        assert_eq(audit.issues.length(), 0)
        let mut count = 0
        for i in 1..<3 {
          let (raw, value) = triplet[i]
          let mut earliest : Int? = None
          let mut exact : Int? = None
          for j in 0..<i {
            if earliest == None && triplet[j].1 == value {
              earliest = Some(j + 1)
            }
            if exact == None && triplet[j].0 == raw {
              exact = Some(j + 1)
            }
          }
          if earliest is Some(first) {
            assert_eq(count < audit.conflicts.length(), true)
            let result = audit.conflicts[count]
            assert_eq(result.row, i + 1)
            assert_eq(result.raw, raw)
            assert_eq(result.value, value)
            assert_eq(result.first_row, first)
            assert_eq(result.first_raw, triplet[first - 1].0)
            assert_eq(result.first_exact_row, exact)
            assert_eq(result.is_new(), exact == None)
            count = count + 1
          }
        }
        assert_eq(audit.conflicts.length(), count)
        checked = checked + 1
      }
    }
  }
  assert_eq(checked, 512)
}
