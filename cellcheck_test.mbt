///|
test "empty input is allowed, declared headers still matter" {
  assert_eq(@cellcheck.validate([], [], []).length(), 0)
  assert_eq(@cellcheck.validate(["x"], [], [@cellcheck.column("x", Integer)]).length(), 0)
  let ds = @cellcheck.validate([], [], [@cellcheck.column("x", Text)])
  assert_eq(ds.length(), 1)
  assert_eq(ds[0].rule, "missing_column")
  assert_eq(ds[0].row, None)
  assert_eq(ds[0].column, "x")
  assert_eq(ds[0].column_index, None)
  assert_eq(ds[0].actual, None)
}

///|
test "missing and ambiguous headers never cascade into cell errors" {
  let ds = @cellcheck.validate(["id", "id", "n"], [["", "", "x"], []], [
    @cellcheck.column("ID", Text, required=true),
    @cellcheck.column("id", Text, required=true),
    @cellcheck.column("n", Integer),
  ])
  assert_eq(ds.length(), 4)
  assert_eq(ds[0].rule, "missing_column")
  assert_eq(ds[1].rule, "ambiguous_column")
  assert_eq(ds[1].column_index, None)
  assert_eq(ds[2].rule, "integer")
  assert_eq(ds[2].row, Some(1))
  assert_eq(ds[2].column_index, Some(3))
  assert_eq(ds[3].rule, "missing_cell")
  assert_eq(ds[3].row, Some(2))
}

///|
test "short rows differ from empty strings even on optional columns" {
  let ds = @cellcheck.validate(["n", "flag"], [["", ""], []], [
    @cellcheck.column("n", IntRange(1, 5), required=true, unique=true),
    @cellcheck.column("flag", OneOf(["x"])),
  ])
  assert_eq(ds.length(), 3)
  assert_eq(ds[0].rule, "required")
  assert_eq(ds[0].actual, Some(""))
  assert_eq(ds[1].rule, "missing_cell")
  assert_eq(ds[1].actual, None)
  assert_eq(ds[2].rule, "missing_cell")
  assert_eq(ds[2].column, "flag")
}

///|
test "blank policy is exact, optional blanks skip all checks" {
  let ds = @cellcheck.validate(["a", "b"], [["", " "], ["", "\t"], [" ", "NA"]], [
    @cellcheck.column("a", Integer, unique=true),
    @cellcheck.column("b", Text, required=true),
  ])
  assert_eq(ds.length(), 1)
  assert_eq(ds[0].row, Some(3))
  assert_eq(ds[0].rule, "integer")
  assert_eq(ds[0].actual, Some(" "))
}

///|
test "range is inclusive and compares signed decimal values" {
  let ds = @cellcheck.validate(["n"], [["-03"], ["-2"], ["-0"], ["+02"], ["3"]], [
    @cellcheck.column("n", IntRange(-2, 2)),
  ])
  assert_eq(ds.length(), 2)
  assert_eq(ds[0].actual, Some("-03"))
  assert_eq(ds[0].reason, "expected -2 <= value <= 2")
  assert_eq(ds[1].actual, Some("3"))
  assert_eq(ds[1].rule, "range")
  assert_eq(@cellcheck.validate(["n"], [["0"]], [@cellcheck.column("n", IntRange(0, 0))]).length(), 0)
}

///|
test "reject malformed integers once without a secondary range error" {
  for raw in ["-", "+", "++1", "1.0", "1e3", " 2", "2 ", "２", "0x10", "1_0", "99999999999x"] {
    let ds = @cellcheck.validate(["n"], [[raw]], [@cellcheck.column("n", IntRange(0, 1))])
    assert_eq(ds.length(), 1)
    assert_eq(ds[0].rule, "integer")
    assert_eq(ds[0].actual, Some(raw))
  }
}

///|
test "signed 32-bit endpoints and overflow on either side" {
  let ds = @cellcheck.validate(["x"], [
    ["-2147483648"], ["+2147483647"], ["00000000000000000000000001"],
    ["-2147483649"], ["2147483648"], ["9999999999999999999999"],
  ], [@cellcheck.column("x", Integer)])
  assert_eq(ds.length(), 3)
  for i, issue in ds {
    assert_eq(issue.rule, "overflow")
    assert_eq(issue.row, Some(i + 4))
  }
}

///|
test "enum comparison is literal, including case and non-ASCII text" {
  let ds = @cellcheck.validate(["state"], [["ok"], ["通过"], ["OK"], ["ok "]], [
    @cellcheck.column("state", OneOf(["ok", "通过"])),
  ])
  assert_eq(ds.length(), 2)
  assert_eq(ds[0].rule, "enum")
  assert_eq(ds[0].reason, "expected one of [ok, 通过]")
  assert_eq(ds[0].actual, Some("OK"))
  assert_eq(ds[1].actual, Some("ok "))
}

///|
test "unique keys are raw, local to a column and reset between calls" {
  let schema = [@cellcheck.column("x", Integer, unique=true), @cellcheck.column("y", Text, unique=true)]
  let rows = [["01", "01"], ["1", "1"], ["01", "2"], ["01", "1"]]
  let ds = @cellcheck.validate(["x", "y"], rows, schema)
  assert_eq(ds.length(), 3)
  assert_eq(ds[0].row, Some(3))
  assert_eq(ds[0].first_row, Some(1))
  assert_eq(ds[1].first_row, Some(1))
  assert_eq(ds[2].column, "y")
  assert_eq(ds[2].first_row, Some(2))
  assert_eq(@cellcheck.validate(["x", "y"], [["01", "1"]], schema).length(), 0)
}

///|
test "invalid nonempty values still participate in uniqueness" {
  let ds = @cellcheck.validate(["n"], [["?"], ["?"]], [@cellcheck.column("n", Integer, unique=true)])
  assert_eq(ds.length(), 3)
  assert_eq(ds[0].rule, "integer")
  assert_eq(ds[1].rule, "integer")
  assert_eq(ds[1].first_row, None)
  assert_eq(ds[2].rule, "unique")
  assert_eq(ds[2].first_row, Some(1))
  assert_eq(ds[2].describe(), "row 2 | n (#1) | unique | first seen at row 1")
}

///|
test "schema problems precede data issues and first declaration wins" {
  let ds = @cellcheck.validate(["x"], [["oops"]], [
    @cellcheck.column("x", Integer),
    @cellcheck.column("x", Text),
    @cellcheck.column("", Text),
    @cellcheck.column("y", IntRange(10, 1)),
    @cellcheck.column("z", OneOf([])),
    @cellcheck.column("w", OneOf(["", "ok"])),
  ])
  assert_eq(ds.length(), 6)
  for i in 0..<5 {
    assert_eq(ds[i].rule, "schema")
    assert_eq(ds[i].row, None)
  }
  assert_eq(ds[2].reason, "lower bound 10 exceeds 1")
  assert_eq(ds[5].rule, "integer")
}

///|
test "validate a projection without mutating, padding or normalizing inputs" {
  let headers = ["extra", "x", "extra"]
  let rows = [["skip", "01", "skip", "surplus"], ["skip", "1"]]
  let ds = @cellcheck.validate(headers, rows, [@cellcheck.column("x", Integer, unique=true)])
  assert_eq(ds.length(), 0)
  assert_eq(headers, ["extra", "x", "extra"])
  assert_eq(rows, [["skip", "01", "skip", "surplus"], ["skip", "1"]])
}
