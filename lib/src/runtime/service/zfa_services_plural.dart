part of 'zfa_services.dart';

/// A BCP-47 script subtag: exactly four ASCII letters.
final RegExp _scriptSubtag = RegExp(r'^[a-z]{4}$', caseSensitive: false);

/// A BCP-47 region subtag: two ASCII letters or three ASCII digits.
final RegExp _regionSubtag = RegExp(
  r'^(?:[a-z]{2}|\d{3})$',
  caseSensitive: false,
);

bool _isScriptSubtag(String subtag) => _scriptSubtag.hasMatch(subtag);

bool _isRegionSubtag(String subtag) => _regionSubtag.hasMatch(subtag);

/// The CLDR plural operands of a count: the absolute number [n], its exact
/// integer part [i] (a BigInt), the visible fraction digits [v] and the
/// fraction [f].
///
/// A count with no fractional part (`2` and `2.0` alike) carries `v = 0`, so a
/// caller passing a `double` for a whole number is classified like the `int`.
/// The integer part is a BigInt because `int.truncate` saturates past 2^63 and
/// `int.abs` overflows on minInt64, so a whole double at or past 2^53 (every
/// representable double there is an integer) or minInt64 must not be truncated
/// through int.
final class _PluralOperands {
  const _PluralOperands._(this.n, this.i, this.v, this.f);

  factory _PluralOperands.of(num count) {
    final bool isWhole = count is int || count == count.truncateToDouble();
    if (isWhole) {
      final BigInt magnitude = BigInt.from(count).abs();
      // [n] mirrors the magnitude for the `== 0/1/2` and `> 10` checks; when
      // it exceeds int64 (minInt64, or a double past 2^63) it widens to
      // double rather than letting `int.abs` overflow or `truncate` saturate,
      // since 2^63 and up are exactly representable as doubles.
      final num n = magnitude <= BigInt.parse('9223372036854775807')
          ? magnitude.toInt()
          : magnitude.toDouble();
      return _PluralOperands._(n, magnitude, 0, 0);
    }
    // A fraction: the integer part as a BigInt and the visible digits read
    // from the plain decimal. The caller only passes a fractional double,
    // which is below 2^53, so its exponential form (if any) has its point
    // left of every significant digit and the integer part fits int64.
    final num n = count.abs();
    final String text = _plainDecimal(n);
    final int dot = text.indexOf('.');
    final String digits = dot < 0 ? '' : text.substring(dot + 1);
    final int v = digits.length;
    final BigInt i = BigInt.from(n.truncateToDouble()).abs();
    return _PluralOperands._(n, i, v, int.parse(digits));
  }

  final num n;
  final BigInt i;
  final int v;
  final int f;
}

/// [value]'s plain decimal text: exponent notation expanded, so the visible
/// fraction digits can be read directly (`1.5e-10` → `0.00000000015`).
String _plainDecimal(num value) {
  final String text = value.toString();
  final int exponentAt = text.indexOf('e');
  if (exponentAt < 0) return text;
  final String mantissa = text.substring(0, exponentAt);
  final int exponent = int.parse(text.substring(exponentAt + 1));
  final int dot = mantissa.indexOf('.');
  final String digits = dot < 0
      ? mantissa
      : mantissa.substring(0, dot) + mantissa.substring(dot + 1);
  final int point = (dot < 0 ? mantissa.length : dot) + exponent;
  // The caller only passes a fractional num, and every such double is below
  // 2^53: its exponential form appears only below 1e-6, where the point sits
  // left of every significant digit.
  assert(point <= 0, 'exponential form with point $point: $value');
  return '0.${'0' * -point}$digits';
}

/// Arabic: zero / one / two / few (3-10 mod 100) / many (11-99 mod 100).
String _pluralArabic(_PluralOperands o) {
  if (o.n == 0) return 'zero';
  if (o.n == 1) return 'one';
  if (o.n == 2) return 'two';
  // The 3-10 / 11-99 rules are integer ranges; a fraction is `other`.
  if (o.v != 0) return 'other';
  final int mod100 = (o.i % BigInt.from(100)).toInt();
  if (mod100 >= 3 && mod100 <= 10) return 'few';
  if (mod100 >= 11 && mod100 <= 99) return 'many';
  return 'other';
}

/// Hebrew: one (1) / two (2) / many (multiples of ten above ten).
String _pluralHebrew(_PluralOperands o) {
  if (o.v == 0 && o.i == BigInt.one) return 'one';
  if (o.v == 0 && o.i == BigInt.from(2)) return 'two';
  if (o.v == 0 && o.n > 10 && o.i % BigInt.from(10) == BigInt.zero) {
    return 'many';
  }
  return 'other';
}

/// The East Slavic rule, shared by ru/uk/be: one (1, 21, ... but not 11) /
/// few (2-4 but not 12-14) / many / other (fractions).
String _pluralEastSlavic(_PluralOperands o) {
  if (o.v != 0) return 'other';
  final int mod10 = (o.i % BigInt.from(10)).toInt();
  final int mod100 = (o.i % BigInt.from(100)).toInt();
  if (mod10 == 1 && mod100 != 11) return 'one';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return 'few';
  return 'many';
}

/// Serbian, Croatian and Bosnian: one (1 mod 10, not 11 mod 100) / few
/// (2-4 mod 10, not 12-14 mod 100) / other. Unlike Russian there is no `many`
/// category, and a fraction is classified by its fraction digits.
String _pluralSerbianCroatian(_PluralOperands o) {
  final int mod10 = (o.v == 0 ? (o.i % BigInt.from(10)).toInt() : o.f % 10);
  final int mod100 = (o.v == 0 ? (o.i % BigInt.from(100)).toInt() : o.f % 100);
  if (mod10 == 1 && mod100 != 11) return 'one';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return 'few';
  return 'other';
}

/// Polish: one (exactly 1) / few (2-4 but not 12-14) / many / other
/// (fractions).
String _pluralPolish(_PluralOperands o) {
  if (o.v != 0) return 'other';
  if (o.i == BigInt.one) return 'one';
  final int mod10 = (o.i % BigInt.from(10)).toInt();
  final int mod100 = (o.i % BigInt.from(100)).toInt();
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return 'few';
  return 'many';
}

/// Czech and Slovak: one (1) / few (2-4) / many (fractions) / other.
String _pluralCzechSlovak(_PluralOperands o) {
  if (o.v != 0) return 'many';
  if (o.i == BigInt.one) return 'one';
  if (o.i >= BigInt.from(2) && o.i <= BigInt.from(4)) return 'few';
  return 'other';
}

/// Slovenian: one (1 mod 100) / two (2 mod 100) / few (3-4 mod 100, and every
/// fraction) / other.
String _pluralSlovenian(_PluralOperands o) {
  if (o.v != 0) return 'few';
  final int mod100 = (o.i % BigInt.from(100)).toInt();
  if (mod100 == 1) return 'one';
  if (mod100 == 2) return 'two';
  if (mod100 >= 3 && mod100 <= 4) return 'few';
  return 'other';
}

/// Lithuanian: one (ends in 1, not 11-19) / few (ends in 2-9, not 11-19) /
/// many (fractions) / other.
String _pluralLithuanian(_PluralOperands o) {
  // `one`/`few` are integer ranges; a visible fraction is `many`.
  if (o.v == 0) {
    final int mod10 = (o.i % BigInt.from(10)).toInt();
    final int mod100 = (o.i % BigInt.from(100)).toInt();
    if (mod10 == 1 && (mod100 < 11 || mod100 > 19)) return 'one';
    if (mod10 >= 2 && mod10 <= 9 && (mod100 < 11 || mod100 > 19)) return 'few';
  }
  if (o.f != 0) return 'many';
  return 'other';
}

/// Latvian: zero (ends in 0 or is 11-19 mod 100) / one (ends in 1, not 11) /
/// other.
String _pluralLatvian(_PluralOperands o) {
  // `zero`/`one` are integer ranges; a fraction is `other`.
  if (o.v == 0) {
    final int mod10 = (o.i % BigInt.from(10)).toInt();
    final int mod100 = (o.i % BigInt.from(100)).toInt();
    if (mod10 == 0 || (mod100 >= 11 && mod100 <= 19)) return 'zero';
    // 11-19 mod 100 already answered zero above, so ending in 1 here is
    // enough.
    if (mod10 == 1) return 'one';
  }
  return 'other';
}

/// Irish: one / two / few (3-6) / many (7-10) / other.
String _pluralIrish(_PluralOperands o) {
  // The CLDR ranges are integer-only; a fraction is `other`.
  if (o.v != 0) return 'other';
  if (o.i == BigInt.one) return 'one';
  if (o.i == BigInt.from(2)) return 'two';
  if (o.i >= BigInt.from(3) && o.i <= BigInt.from(6)) return 'few';
  if (o.i >= BigInt.from(7) && o.i <= BigInt.from(10)) return 'many';
  return 'other';
}

/// Welsh: zero / one / two / few (3) / many (6) / other.
String _pluralWelsh(_PluralOperands o) {
  // The CLDR equalities are integer-only; a fraction is `other`.
  if (o.v != 0) return 'other';
  if (o.i == BigInt.zero) return 'zero';
  if (o.i == BigInt.one) return 'one';
  if (o.i == BigInt.from(2)) return 'two';
  if (o.i == BigInt.from(3)) return 'few';
  if (o.i == BigInt.from(6)) return 'many';
  return 'other';
}

/// French: one (integer part 0 or 1) / many (whole millions) / other.
String _pluralFrench(_PluralOperands o) {
  if (o.i == BigInt.zero || o.i == BigInt.one) return 'one';
  if (o.v == 0 && o.i % BigInt.from(1000000) == BigInt.zero) return 'many';
  return 'other';
}

/// Romanian: one (exactly 1) / few (fractions, zero, 2-19 mod 100) / other.
String _pluralRomanian(_PluralOperands o) {
  if (o.i == BigInt.one && o.v == 0) return 'one';
  // Every fraction is `few`; the 2-19 range is integer-only.
  if (o.v != 0) return 'few';
  final int mod100 = (o.i % BigInt.from(100)).toInt();
  if (o.n == 0 || (mod100 >= 2 && mod100 <= 19)) return 'few';
  return 'other';
}

/// Spanish: one (exactly 1) / many (whole millions) / other.
String _pluralSpanish(_PluralOperands o) {
  if (o.n == 1) return 'one';
  if (o.v == 0 &&
      o.i != BigInt.zero &&
      o.i % BigInt.from(1000000) == BigInt.zero) {
    return 'many';
  }
  return 'other';
}

/// Portuguese: one (integer part 0-1 in Brazil, exactly 1 in Portugal) /
/// many (whole millions) / other.
String _pluralPortuguese(_PluralOperands o, {required bool european}) {
  if (european) {
    if (o.v == 0 && o.i == BigInt.one) return 'one';
  } else if (o.i == BigInt.zero || o.i == BigInt.one) {
    return 'one';
  }
  if (o.v == 0 &&
      o.i != BigInt.zero &&
      o.i % BigInt.from(1000000) == BigInt.zero) {
    return 'many';
  }
  return 'other';
}

/// Hindi-Urdu: one (integer part 0, or exactly 1) / other.
String _pluralHindi(_PluralOperands o) {
  if (o.i == BigInt.zero || o.n == 1) return 'one';
  return 'other';
}

/// The English-shaped default: one for exactly one, other otherwise.
String _pluralOneOther(_PluralOperands o) =>
    o.i == BigInt.one && o.v == 0 ? 'one' : 'other';
