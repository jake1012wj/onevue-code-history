# AI Dev：工作台表格分页与内容滚动

- feature_key: `ai-dev.workbench.table-pagination-scroll`
- module: `ai-dev`
- status: IMPLEMENTED_PENDING_LOCAL_ACCEPTANCE
- menu_key: AI开发工作台 root; eight canonical pages under `/ai-dev`
- routes: `/ai-dev/overview`, `/ai-dev/project-space`, `/ai-dev/sessions`, `/ai-dev/plans`, `/ai-dev/agents`, `/ai-dev/automation`, `/ai-dev/execution`, `/ai-dev/delivery`
- canonical history: `knowledge/active-pr-status-2026-12-02.md`

## Goal

Keep every AI Dev table usable with bounded page sizes and ensure long page content scrolls inside the workbench content viewport rather than expanding or clipping the browser layout.

## UI contract

- Every data table, including nested TEST_DESIGN case tables and configuration tables, exposes pagination.
- Shared default page sizes are 10/20/50/100 where the table uses the shared workbench policy.
- Tables with server-driven histories/events retain their own current/page-size/total contract and must not silently switch to client-only pagination.
- Each of the eight canonical pages uses the shared `.admin-content` content viewport as the actual vertical scroll owner.
- Long table content can scroll horizontally within the table and vertically within the page viewport; no page should force document-wide horizontal overflow.
- Empty/loading/error states must preserve the content viewport sizing contract.

## Source baseline

- Frontend branch: `feat/ai-dev-workbench-pagination-scroll`.
- Latest source commit after E2E repair: `a4bd1434d2643ccfedb7dca071a04958c05fe17a`.
- `AiDevWorkbenchPage.tsx`: 14 Table JSX instances inspected; all expose pagination, including nested TEST_DESIGN detail table.
- `AiDevConfigurationPage.tsx`: 4 configuration tables; all expose pagination.
- `AiDevDeliveryPage.tsx`: delivery table exposes pagination.
- E2E verifies four populated configuration tables advance from 10 rows to row 11, and verifies actual `.admin-content.scrollTop` movement.
- Eight-route scroll check targets `.admin-content`, not generic inner `.p-6` elements.

## Acceptance matrix

| suite_key | Required evidence | Current status |
|---|---|---|
| `ai-dev.pagination.source-audit` | No `pagination={false}`; every table has correct client/server pagination contract | SOURCE_REVIEWED |
| `ai-dev.pagination.configuration-e2e` | Four populated configuration tables advance to row 11 | CODE_PRESENT; NOT_RUN |
| `ai-dev.scroll.eight-routes` | All eight routes use the actual shared content scroll viewport | CODE_PRESENT; NOT_RUN |
| `ai-dev.pagination.server-history` | Server page/pageSize/total and navigation remain consistent | NOT_VERIFIED |
| `ai-dev.layout.no-document-overflow` | Viewport sizes, nested table overflow and document width | NOT_RUN |

## Acceptance gates

Exact-head local typecheck, build, ESLint and Playwright are NOT_RUN in the current session. Do not mark PASS from source inspection or PR metadata. When repeated acceptance runs have identical `feature_key + suite_key + source_sha`, reuse the recorded evidence and run only after the source or relevant environment changes.
