///|
priv enum Decimal {
  Malformed
  Overflow
  Parsed(Int)
}

///|
/// Accept a single optional sign followed by ASCII digits. Accumulate a
/// negative value so that -2147483648 never needs a positive counterpart.
fn decimal(raw : String) -> Decimal {
  let mut start = true
  let mut negative = false
  let mut has_digit = false
  let mut overflow = false
  let mut acc = 0
  for ch in raw.iter() {
    if start && (ch == '+' || ch == '-') {
      negative = ch == '-'
      start = false
      continue
    }
    start = false
    if ch < '0' || ch > '9' {
      return Malformed
    }
    has_digit = true
    // Keep checking syntax after overflow, but stop doing arithmetic.
    if !overflow {
      let digit = ch.to_int() - '0'.to_int()
      let last = if negative { 8 } else { 7 }
      if acc < -214748364 || (acc == -214748364 && digit > last) {
        overflow = true
      } else {
        acc = acc * 10 - digit
      }
    }
  }
  if !has_digit {
    Malformed
  } else if overflow {
    Overflow
  } else if negative {
    Parsed(acc)
  } else {
    Parsed(-acc)
  }
}
