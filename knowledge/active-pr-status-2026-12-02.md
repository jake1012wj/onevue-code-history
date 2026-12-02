# Active PR status reconciliation — 2026-12-02

Point-in-time snapshot refreshed from GitHub PR metadata and main...head comparisons. Refresh before every subsequent action.

## AI Studio paired navigation change

- Frontend PR #310: head `ba8bd8826457d8403b330bdffbb64539c2394977`; main `d977bf2677a0001c0ceed829c1afa9d32caebda9`; compare `ahead`, 12 ahead / 0 behind. Draft, open, mergeable=true.
- Backend PR #1117: head `15729aa19101e4eb9a99e3e9d3833f4775e24b42`; main `2459b703bf0eeff6c4a3a3b8ad9a1d38e331dec4`; compare `diverged`, 4 ahead / 19 behind, merge base `bcde1ca57c94334cb9d7278a689bb96657036809`. Draft, open; PR metadata currently reports mergeable=true.
- These are one coordinated change: frontend legacy hash/component/nav consolidation + backend V249 menu hide/asset rename.
- Important: GitHub's mergeable=true is not evidence that the branch is fresh. Backend #1117 must be rebased/reconciled against current main and reviewed before merge.
- Acceptance: local frontend build/ESLint/Playwright and local Flyway/PostgreSQL acceptance NOT_RUN. Do not merge either side alone.

## AI Dev pagination and scrolling

- Frontend PR #311: head `f7a5c055c9aa64fed2c2e0693792306f9d36e77a`; main `d977bf2677a0001c0ceed829c1afa9d32caebda9`; compare `ahead`, 4 ahead / 0 behind. Draft, open, mergeable=true.
- Scope: final unpaginated TEST_DESIGN detail table now uses shared pagination; E2E covers pagination and vertical scroll on eight canonical AI Dev routes.
- Acceptance: exact-head typecheck/build/ESLint/Playwright and local acceptance NOT_RUN in this session. Keep Draft until exact-head evidence is recorded.

## AI Dev reviewer selector API

- Backend PR #1116 is CLOSED and MERGED at merge commit `2459b703bf0eeff6c4a3a3b8ad9a1d38e331dec4`; current backend main resolves to that same SHA. PR metadata source head is `f6d9bd10945d10634ba06ff7d56efc101c35f9b4`.
- The PR body contains older exact-head notes that do not match current PR metadata. Use the merge commit as the integration reference.
- Compare of backend main against merge commit is identical (0 ahead / 0 behind).
- Local focused JUnit/full Maven and PostgreSQL transactional acceptance remain NOT_RUN. Merged means integrated, not accepted.

## Documentation / Agent rules PR

- Code-history PR #1: head `f1704df79edc79fc6bf4bc8cab4e904187bcfb7d`; main `004cb1c559c2d5a1dbff12f87d423c1be5a1940c`.
- Compare: diverged, 40 ahead / 9 behind, merge base `bc0ebe5b37970a69b310e10a7b77937a6856282c`. Draft, open, mergeable=false.
- No safe dedicated rebase/update-branch action is exposed by the available GitHub connector tools. Do not synthesize a one-parent merge or force-move the branch as a substitute for real reconciliation.
- Markdown lint/link validation and local documentation acceptance NOT_RUN. Backend parent-level AGENTS and referenced agent-v2 rules still require full reconciliation; stricter existing rules must be preserved.

## Reusable acceptance rule

A merged PR, green remote workflow, historical PASS, or file-presence check is not equivalent to local exact-HEAD acceptance. Distinguish:
- **INTEGRATED**: code is present on target main.
- **CI_PASS**: remote workflow passed on the exact recorded SHA.
- **LOCAL_PASS**: local acceptance runner passed on the exact recorded SHA with raw evidence.
- **NOT_RUN / STALE**: no exact current-head evidence, or evidence belongs to another SHA.

Do not promote a feature to accepted until its required local acceptance suites and paired cross-repository contracts have evidence.


## Source-diff review notes (not runtime verification)

- Frontend #310: the E2E diff removes prior assertions for the /ai/studio/ollama and /ai/studio/assets menu entries and removes the assertions for the renamed AI Asset Library labels. It adds a Modelfile-detail test, but the removed menu/label assertions should be replaced with explicit assertions for the intended hidden Ollama entry, preserved route/permission behavior, and Chinese/English AI Asset Library labels. Current diff alone does not prove these navigation contracts.
- Backend #1117: migration V249 hides the legacy Ollama menu row while retaining its row/role grant, and renames the asset label. FlywayMigrationIT adds direct DB assertions for those outcomes and adjusts visible menu count from 8 to 7. This is source-level test coverage only; fresh-database and upgrade-path Flyway/PostgreSQL suites remain NOT_RUN.
- Frontend #311: the new scroll E2E selects generic .p-6 containers on six routes and checks computed overflow/height. Review whether those selectors identify the actual scroll owner rather than a visible inner wrapper; add a scrollTop/scrollHeight assertion or a deliberate scroll action so the test proves content is scrollable. The pagination assertion is present for the TEST_DESIGN modal table; verify other canonical tables remain covered by existing tests.
- These are review observations from PR patches, not confirmed runtime defects. Do not mark the PRs failed solely from these observations; close the coverage gaps and run exact-HEAD local acceptance.
