# Feature Specification: BCP-47 normalization, CLDR plural categories, and checked ZfaMoney arithmetic

**Feature Branch**: `feat/issue-404`

**Created**: 2026-12-19

**Status**: Draft

**Input**: arrrrny/zuraffa_core issue 404 — feat(i18n,money): 100+-country CLDR plural engine, BCP-47 underscore normalization, and checked JS-safe ZfaMoney arithmetic

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Correct plural forms in every supported country (Priority: P1)

An app localized for 100+ countries asks a shared helper for the plural
category of a count in the active language. Slavic, Arabic, Hebrew, Romance,
Baltic, Celtic, CJK and Turkic users all see grammatically correct wording
instead of a hand-written `one`/`other` approximation.

**Why this priority**: wrong plurals are user-visible in every language that
has more than two categories, and the partial parser in `zik_zak_v8` only
covered `ar`, `he` and `one`/`other`.

**Independent Test**: call the plural-category helper with representative
counts for each language family and assert the expected CLDR category.

**Acceptance Scenarios**:

1. **Given** `ru` and count 1, **When** the category is resolved, **Then** it is `one`; count 2 yields `few`; count 5 yields `many`; count 1.5 yields `other`.
2. **Given** `ar` and counts 0, 1, 2, 3, 11, 100, **Then** the categories are `zero`, `one`, `two`, `few`, `many`, `other` respectively.
3. **Given** `en`, `ja`, `tr`, `fr`, `ro`, `pl`, `cs`, `he`, **Then** every count maps to a category from the CLDR set `{zero, one, two, few, many, other}` and the documented family cases match CLDR.

---

### User Story 2 - Platform locale tags resolve to a fallback chain (Priority: P1)

A platform hands the app a tag written with underscores and mixed case
(`en_TR`, `zh_Hant_TW`, `es_419`). The fallback chain and the feature-flag
language matcher must treat it exactly like its canonical BCP-47 spelling.

**Why this priority**: every lookup for such a locale currently misses the
catalog and falls through to the default locale.

**Independent Test**: `fallbackChainFor('en_TR', defaultLocale: 'en_US')`
returns `['en-TR', 'en', 'en-US']`, and a `zh-Hant` flag matches the
`zh_Hant_TW` market tag.

**Acceptance Scenarios**:

1. **Given** `en_TR`, **When** the chain is built, **Then** it is `['en-TR', 'en', <default>]` with the default normalized too.
2. **Given** `zh_Hant_TW`, **Then** the chain starts `zh-Hant-TW`, then `zh-TW`, then `zh`.
3. **Given** a feature flag restricted to `zh-Hant` and a market tag `zh_Hant_TW`, **Then** the flag matches.

---

### User Story 3 - Exact, overflow-checked money math on VM and web (Priority: P1)

A multi-currency cart adds, subtracts, multiplies and splits amounts. Every
operation either returns an exact result in minor units or an explicit
failure; no silent wrap-around on the VM and no silent clamp on the web.

**Why this priority**: a wrapped or clamped amount is a wrong charge.

**Independent Test**: add two amounts whose sum exceeds the safe integer
bound and assert an `Err`; allocate 100 minor units by `[1, 1, 1]` and assert
the split sums back to 100.

**Acceptance Scenarios**:

1. **Given** `'jpy'` and `'kwd'`, **When** minor-unit digits are read, **Then** they are `0` and `3`.
2. **Given** two amounts whose sum exceeds the JS-safe integer range, **When** added, **Then** the result is an `Err` naming overflow.
3. **Given** an amount and a factor, **When** multiplied with a rounding mode, **Then** the result is deterministic and rounded as requested.
4. **Given** an amount and a list of ratios, **When** allocated, **Then** the parts sum exactly to the original total with the remainder distributed deterministically.

---

### Edge Cases

- Empty locale string → chain is just the (normalized) default locale.
- Locale already canonical (`zh-Hant-TW`) → unchanged behavior.
- Region subtags that are three digits (`es-419`), script subtags (`Hant`, `Latn`).
- Unknown currency code → ISO default of 2 minor digits.
- Negative amounts, zero amounts, and allocation ratios containing zeros.
- Allocation with a negative total and with an empty ratio list.
- Multiplication that overflows the safe bound → `Err`, never a wrapped value.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `I18nService.fallbackChainFor` MUST normalize `_` to `-` and canonicalize subtag casing (language lowercase, script Titlecase, region uppercase) before building the chain, and MUST normalize `defaultLocale` the same way.
- **FR-002**: The feature-flag language matcher MUST normalize `_`/casing on both the flag prefix and the market tag before prefix matching, so `zh-Hant` matches `zh_Hant_TW`.
- **FR-003**: The package MUST provide a shared, documented CLDR plural-category helper returning exactly one of `zero`, `one`, `two`, `few`, `many`, `other`, across the major global language families (Arabic, Hebrew, East/West Slavic, French/Romanian/Spanish/Portuguese, CJK, Turkic, Baltic, Celtic, English).
- **FR-004**: `zfaIso4217MinorUnitDigits` MUST normalize the currency code with `toUpperCase()` before lookup.
- **FR-005**: `ZfaMoney` `add` and `subtract` MUST enforce checked bounds against the platform-safe integer range (JS-safe `2^53 - 1`) and return an `Err` on overflow instead of wrapping or clamping.
- **FR-006**: The money extension MUST provide `multiply` with deterministic rounding modes and `allocate` that splits a total proportionally while preserving the total minor units (deterministic remainder distribution).
- **FR-007**: Unit tests MUST cover underscore BCP-47 tags, Slavic/Arabic/Romance plural categories, lowercase ISO-4217 codes, and money overflow/allocation edge cases; `dart analyze --fatal-infos` and `dart test -j 2` MUST pass.

### Key Entities

- **Locale tag**: a BCP-47 string, possibly written with `_` and non-canonical casing.
- **Plural category**: one of six CLDR categories.
- **ZfaMoney**: an amount in integer minor units plus an ISO-4217 currency code.
- **ZfaFxRate**: an explicit rational conversion rate.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of the listed language-family cases resolve to the CLDR category in the test table.
- **SC-002**: Underscore-cased tags produce byte-identical chains to their canonical spellings.
- **SC-003**: Every arithmetic operation either returns an exact result that round-trips to the original total or an explicit `Err`; no test observes a wrapped or clamped value.
- **SC-004**: `dart analyze --fatal-infos` reports no issues and `dart test -j 2` passes.

## Assumptions

- The safe integer bound is `2^53 - 1` on every platform, so behavior is identical on the VM and the web.
- The CLDR plural rules needed are the cardinal ones; ordinal categories are out of scope.
- Existing public API shapes are kept; new helpers are additive.
- Allocation ratios are non-negative integers; a zero ratio receives zero.
