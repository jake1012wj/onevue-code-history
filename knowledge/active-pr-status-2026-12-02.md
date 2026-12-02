# Active PR status reconciliation — 2026-12-02

This page is a point-in-time status snapshot. Refresh exact PR metadata and compare refs before every subsequent action.

## AI Studio paired navigation change

- Frontend PR #310: `ba8bd8826457d8403b330bdffbb64539c2394977`, Draft, open, mergeable=true.
- Backend PR #1117: `15729aa19101e4eb9a99e3e9d3833f4775e24b42`, Draft, open, mergeable=false.
- These are one coordinated change: frontend legacy hash/component/nav consolidation + backend V249 menu hide/asset rename.
- Acceptance: local frontend build/ESLint/Playwright and local Flyway/PostgreSQL acceptance NOT_RUN. Do not merge either side alone. Backend mergeability=false is a blocking condition; refresh/reconcile its base before review.

## AI Dev pagination and scrolling

- Frontend PR #311: `f7a5c055c9aa64fed2c2e0693792306f9d36e77a`, Draft, open, mergeable=true.
- Scope: the final unpaginated TEST_DESIGN detail table now uses shared pagination; E2E covers pagination and vertical scroll on eight canonical AI Dev routes.
- Acceptance: exact-head typecheck/build/ESLint/Playwright and local acceptance NOT_RUN in this session. Keep Draft until exact-head evidence is recorded.

## AI Dev reviewer selector API

- Backend PR #1116 is CLOSED and MERGED at merge commit `2459b703bf0eeff6c4a3a3b8ad9a1d38e331dec4`; PR metadata currently reports source head `f6d9bd10945d10634ba06ff7d56efc101c35f9b4`.
- The PR body contains earlier exact-head notes (including `842785c...`) that do not match the current PR metadata head. Treat the merge commit as the integration reference; do not use the stale body SHA as the merged code SHA.
- Local focused JUnit/full Maven and PostgreSQL transactional acceptance remain NOT_RUN. Merged means integrated, not accepted.

## Documentation / Agent rules PR

- Code-history PR #1: head `2a33744530db0992b6e00587e81f90d9457a1a77`; main observed at `004cb1c559c2d5a1dbff12f87d423c1be5a1940c`.
- PR is Draft, open, mergeable=false; compare previously showed 36 ahead / 9 behind and a diverged merge base.
- No safe dedicated rebase/update-branch action is exposed by the available GitHub connector tools. Do not synthesize a one-parent merge or force-move the branch as a substitute for a real reconciliation.
- Markdown lint/link validation and local documentation acceptance NOT_RUN. Backend parent-level AGENTS and referenced agent-v2 rules still require full reconciliation; stricter existing rules must be preserved.

## Reusable acceptance rule

A merged PR, green remote workflow, historical PASS, or file-presence check is not equivalent to local exact-HEAD acceptance. Every status record must distinguish:
- **INTEGRATED**: code is present on target main.
- **CI_PASS**: remote workflow passed on the exact recorded SHA.
- **LOCAL_PASS**: local acceptance runner passed on the exact recorded SHA with raw evidence.
- **NOT_RUN / STALE**: no exact current-head evidence, or evidence belongs to another SHA.

Do not promote a feature to accepted until its required local acceptance suites and paired cross-repository contracts have evidence.