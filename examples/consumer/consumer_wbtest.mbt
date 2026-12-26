///|
test "a unique padded id needs review even with an empty audit summary" {
  let lines = review_ids(sample)
  assert_eq(lines.length(), 2)
  assert_eq(lines[0], "review | changed=1")
  assert_eq(@json.parse(lines[1], reject_duplicate_keys=true), {
    "version": 1, "kind": "integer_key", "column": "id", "column_index": 1,
    "issue_count": 0, "conflict_count": 0, "truncated": false,
    "issues": [], "conflicts": [],
  })
}

///|
test "the caller blocks issues and collisions without printing source values" {
  let mixed =
    #|{"headers":["tag","id"],"rows":[["a","01"],["b","1"],["c","private-note"]]}
  let lines = review_ids(mixed)
  assert_eq(lines.length(), 2)
  assert_eq(lines[0], "blocked | changed=1")
  assert_eq(@json.parse(lines[1], reject_duplicate_keys=true), {
    "version": 1, "kind": "integer_key", "column": "id", "column_index": 2,
    "issue_count": 1, "conflict_count": 1, "truncated": true,
    "issues": [], "conflicts": [],
  })
  let invalid =
    #|{"headers":["id"],"rows":[[1]]}
  assert_eq(review_ids(invalid), ["blocked | invalid table"])
}

///|
test "only unchanged valid keys pass the example policy" {
  let valid =
    #|{"headers":["id"],"rows":[["0"],["-42"]]}
  let empty =
    #|{"headers":["id"],"rows":[]}
  let invalid_key =
    #|{"headers":["id"],"rows":[["private-note"]]}
  let duplicate =
    #|{"headers":["id"],"rows":[["7"],["7"]]}
  let missing =
    #|{"headers":["tag"],"rows":[]}
  let ambiguous =
    #|{"headers":["id","id"],"rows":[]}
  assert_eq(review_ids(valid)[0], "pass | changed=0")
  assert_eq(review_ids(empty)[0], "pass | changed=0")
  assert_eq(review_ids(invalid_key)[0], "blocked | changed=0")
  assert_eq(review_ids(duplicate)[0], "blocked | changed=0")
  assert_eq(review_ids(missing)[0], "blocked | changed=0")
  assert_eq(review_ids(ambiguous)[0], "blocked | changed=0")
}
