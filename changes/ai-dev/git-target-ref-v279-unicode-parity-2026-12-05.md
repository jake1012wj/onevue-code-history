# AI Dev Git target-ref constraint repair rebuilt on current main (2026-12-05 21:20 +0800)

## Critical stale-base discovery

The earlier Backend PR #1400 branch was based on merge-base `15de93e206a05bc5b43c984d1ba2e5488029b6f9`. A fresh compare against current main showed:
- Current main commit at review time: `61e0058ce60da23decd0d45970edfb304f629b00`.
- Old #1400 branch: 9 commits ahead / 8 behind.
- Current main already contains V278 and migration baseline 180.
- Therefore old #1400's attempt to add V278 again would create a migration version collision. It was commented as superseded and closed without merge.
- Old #1400 exact-head Run #8559 remained pending with Jobs=[] / Artifacts=[]; no local migration acceptance had run.

## Additional Java/PostgreSQL semantic mismatch discovered

Static comparison of Java `CanonicalGitTargetRef` and PostgreSQL `length(target_ref)` found:
- Java `String.length()` counts UTF-16 code units.
- PostgreSQL `length()` counts characters/code points for the UTF-8 database.
- Supplementary-plane characters (for example emoji) therefore could be rejected by Java at a lower effective Unicode character count while accepted by the database, violating parity.
- Java String can also contain unpaired surrogate code units that cannot be represented as valid UTF-8 text for PostgreSQL persistence.

## Replacement PR #1401

Created a clean branch from current main:
- Branch: `fix/ai-dev-target-ref-v279-unicode-parity-20261205`
- Base: `61e0058ce60da23decd0d45970edfb304f629b00`
- PR: https://github.com/jake1012wj/onevue-webflux/pull/1401
- PR HEAD: `c150ebdf3febccdc6b95cfe401f364a1e568e06c`
- Compare: 5 commits ahead / 0 behind, no stale-main delta.
- OPEN / Draft.

Changes:
1. Add V279 `V279__ai_dev_repository_target_ref_dot_prefix_parity.sql` instead of attempting to recreate V278.
2. V279 replaces the existing provenance CHECK and adds `target_ref !~ '(^|/)[.]'`, rejecting every dot-prefixed path segment such as `.hidden`, matching Java's `segment.startsWith(".")`.
3. Advance AI-domain migration baseline from 180 to 181.
4. Java `CanonicalGitTargetRef` now bounds `codePointCount(0, ref.length())` at 512 to match PostgreSQL `length()`.
5. Reject unpaired high/low UTF-16 surrogates before a ref can be persisted.
6. Add Java tests for the exact 512/513 Unicode code-point boundary (supplementary-plane characters) and malformed surrogate inputs.
7. Add migration source contract coverage for V279's dot-prefix predicate and preserved 12..512 character bound.

Static re-read confirmed:
- Java backslash exclusion remains a valid escaped character literal after a follow-up correction.
- V279 SQL, Java production source, Java test source, migration contract test and baseline are all present on the replacement branch.
- Main V278 remains untouched; V279 is additive and version-safe.

## Exact-head acceptance

- PR #1401 HEAD `c150ebdf3febccdc6b95cfe401f364a1e568e06c`.
- Run #8561 / ID `47522174412`: QUEUED.
- Jobs materialized: PostgreSQL integration tests, Unit tests, Alert adapter security smoke; all still QUEUED with steps=null.
- Artifacts=0.
- Local Maven/JUnit, Flyway full replay, PostgreSQL positive/negative constraint checks, and migration boundary guard: NOT_RUN.
- PR #1401 remains Draft; no merge.
- TEST_EXECUTION remains disabled.

## Conclusion

The stale V278 branch was safely retired before merge. The replacement is based on current main and addresses both the V278 dot-prefix gap and Java/PostgreSQL Unicode length mismatch. This is a static implementation/review milestone only; runtime acceptance remains pending.
