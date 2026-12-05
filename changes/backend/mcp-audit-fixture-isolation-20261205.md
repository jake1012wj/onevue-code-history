# MCP Registry Audit Fixture Isolation — 2026-12-05

## Backend PR
- Repository: `jake1012wj/onevue-webflux`
- PR: [#1373](https://github.com/jake1012wj/onevue-webflux/pull/1373)
- Branch: `test/mcp-registry-disposable-db-fixtures-20261205`
- Commit: `d039eae765a5da246af6583ff7e4229aaa8a9698`
- Changed file: `onevue-ai-dev/src/test/java/com/onevue/ai/dev/mcp/McpServerRegistryPostgresIT.java`

## Change
- Added a fail-closed precondition requiring `IntegrationTestEnvironment.isDisposableCiDatabase()` before the MCP PostgreSQL test opens its R2DBC connection.
- Removed the test class's `@AfterEach` cleanup.
- Removed table-global USER trigger disable/enable operations.
- Removed tenant-wide DELETE from the append-only `ai_dev_mcp_tool_grant_event` table.
- Removed ordinary fixture deletes from grant/manifest/server/project and task/session/snapshot tables; fixtures use unique tenant/resource identities and remain inside the per-run disposable DB until CI volume teardown.
- Kept assertions proving immutable audit rows reject UPDATE and revoked grants remain denied.

## Static review
- Exact PR branch file was re-read.
- `isDisposableCiDatabase()`: present.
- `@AfterEach`: absent.
- `DISABLE TRIGGER` / `ENABLE TRIGGER`: absent.
- DELETE from `ai_dev_mcp_tool_grant_event`: absent.
- DELETE from `ai_dev_project`: absent.
- Exact-head backend-ci Run #8443 / 47485483701: QUEUED at review time; no pass claim.
- Maven/JUnit and PostgreSQL local execution: NOT_RUN.

## Related security finding: TestExecutionGrantIssuer
A separate test class, `AiDevTestExecutionGrantIssuerPostgresIT`, currently disables `trg_ai_dev_patch_apply_attempt_state_guard` to directly update a patch attempt to `APPLIED`.

Migration V255 explicitly replaces the trigger function to reject generic transitions into `APPLIED` until a trusted Worker verifier and independent repository HEAD/tree readback path exists. The test's trigger bypass therefore manufactures a state that the production database intentionally refuses to create through generic SQL.

Do not simply replace this with another trigger bypass or seed the same invalid state. The correct next step is to reconcile the test contract with the missing trusted completion capability:
1. Until trusted completion exists, tests should assert that generic SQL cannot create APPLIED and the grant issuer fails closed without issuing grants.
2. When the trusted Worker completion path is implemented, add an integration test that reaches APPLIED through that production boundary and then verifies successful grant issuance.
3. Keep database state-guard triggers enabled throughout tests; never toggle them at table scope.

This finding is a follow-up, not part of PR #1373.

## Parallel delivery
- AI Studio code was not changed in this round.
- AI Studio and AI Dev remain independent workstreams.
