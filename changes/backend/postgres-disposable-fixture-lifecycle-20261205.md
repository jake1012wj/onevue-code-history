# PostgreSQL Disposable Fixture Lifecycle — 2026-12-05

## Backend change
- Repository: `jake1012wj/onevue-webflux`
- Documentation PR: [#1372](https://github.com/jake1012wj/onevue-webflux/pull/1372)
- Branch: `docs/postgres-disposable-fixture-lifecycle-20261205`
- Commit: `a3d5d3558abe4739e2faed712125867dec3866d4`
- File: `doc/acceptance/POSTGRES_DISPOSABLE_DATABASE_LIFECYCLE_20261205.md`

## Findings
1. CI already creates a unique Compose project per workflow attempt and runs PostgreSQL in a dedicated `onevue_it_ci` database.
2. `PostgresIntegrationTestEnvironment` requires explicit disposable opt-in, the CI Compose project naming convention, and the dedicated database name.
3. CI cleanup runs with `if: always()` and executes Compose `down --volumes --remove-orphans`.
4. MCP grant audit events are append-only and protected by database triggers. Disabling USER triggers to delete tenant-wide audit records is unsafe for parallel tests and bypasses the invariant.
5. The safer default is per-run Disposable DB teardown for immutable audit rows, while ordinary fixture rows use exact tenant/resource-scoped cleanup through `IntegrationTestFixtureScope`. Per-test schema/search_path isolation is not justified without proving R2DBC pool connection initialization semantics.

## Current acceptance
- PR #1371 ordinary fixture cleanup migration: open Draft; exact-head backend-ci Run #8441 / 47485015009 is PENDING; Jobs API currently returns no jobs.
- PR #1372: documentation-only architecture/acceptance record, open Draft.
- Maven/JUnit/PostgreSQL local execution: NOT_RUN.
- MCP Registry and TestExecutionGrantIssuer trigger-disable removal: NOT_STARTED; next implementation batch.
- AI Studio: unchanged in this round; remains an independent delivery track.

## Next work
- Remove trigger disable/enable and tenant-wide audit cleanup from MCP Registry tests.
- Remove trigger disable/enable from TestExecutionGrantIssuer tests.
- Keep immutable audit fixtures isolated by unique tenant/resource IDs and retain them until the per-run Disposable DB is destroyed.
- Verify CI success/failure/cancellation all tear down volumes, then run real PostgreSQL trigger/immutability/concurrency tests.
