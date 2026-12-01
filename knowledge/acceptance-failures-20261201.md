# Acceptance failure knowledge — 2026-12-01

Source: `onevue-ops/docs/acceptance/ACCEPTANCE_FAILURE_REPORT_20261201.md`.

## Counts

87 evidence records: 34 PASS, 46 FAIL, 5 NOT_RUN, 1 NOT_VERIFIED, 1 DOCS_VERIFIED, 1 PASS_WITH_FLAKE.

## Active blocker

Frontend #298 (`ec69554e`): 7 passed / 7 failed. Product races in pause/cancel/plan preview/revocation; do not attempt more locator-only fixes.

## Repeated themes

1. E2E spec syntax `}))` / invalid regex → `No tests found`.
2. Strict locator collisions: AntD fixed columns, tab close buttons, duplicate execution/root IDs.
3. AntD two-CN-char spacing: `收 藏`, `刷 新`, `查 询`, `确 定`.
4. Truncated IDs (`54000000…`) break exact text assertions.
5. Snapshot checksum must use canonical JSON.
6. LAN HTTP lacks `crypto.subtle` → SHA-256 fallback required.
7. Runner manifests need full 40-char SHA, correct base, matching branch.
8. React container must join `onevue-net` with `VITE_PROXY_TARGET=http://gateway:8080`.
9. Scanner must not mark repo incomplete for unrelated branch errors.
10. PR base drift after rebase: re-pin suite head/base; stale IDs cause failures.

## Retention

After PASS: keep final `report.md`, `result.json`, `commands.log` and key log. Superseded duplicate logs may be deleted. Never delete open-FAIL evidence.
