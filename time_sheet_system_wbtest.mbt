// Whitebox tests run within the package scope.
// Use them to validate internal helpers or invariants.
// Keep them focused; public behavior belongs in `_test.mbt`.

///|
test "parse rest hours" {
  assert_eq(parse_rest_hours("2"), Some(2.0))
  assert_eq(parse_rest_hours("2.5"), Some(2.5))
  assert_eq(parse_rest_hours("1.75h"), Some(1.75))
  assert_eq(parse_rest_hours("2H"), Some(2.0))
  assert_eq(parse_rest_hours(" 2 "), Some(2.0))
  assert_eq(parse_rest_hours("0.5"), Some(0.5))
  assert_eq(parse_rest_hours(""), None)
  assert_eq(parse_rest_hours("abc"), None)
  assert_eq(parse_rest_hours("2..5"), None)
  assert_eq(parse_rest_hours("."), None)
}
