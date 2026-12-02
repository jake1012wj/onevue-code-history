# AI Studio creative version workspace — consolidated history

**Feature key:** `ai-studio.creative-version-workspace`

## Implemented state on current Frontend main

- Repository: `jake1012wj/onevue-admin`
- Current main observed: `531dc78e6705a449031f2a870346cf33f6ba0e5b`
- Current page exists: `src/pages/admin/AiStudioVersionsPage.tsx`
- Current API exists: `src/api/aiStudio.ts` (`fetchExecutionVersionMarkers`, marker update, restore/version APIs)
- Current E2E assets include `e2e/ai-studio-version-list-load-race.spec.ts` and creative-version workspace evidence directory.
- Do not create a second versions page or repeat the already implemented favorites/final markers, pagination, restore-to-new-workflow, or canonical checksum work.

## Historical acceptance chain

### 2026-11-18 creative-version workspace PASS

- Frontend business-code acceptance SHA: `1563480bc4cca989ae7d4a7cd96a2933f2d29560`
- Backend SHA: `f2a6a4265d4b5a4b36a45061b3475582cff23097`
- Source: Frontend `e2e/AI_STUDIO_CREATIVE_VERSION_WORKSPACE_ACCEPTANCE.md`
- Local evidence: 222 version rows, pagination across 3 pages without duplicates, favorites/final filters, user/tenant isolation, final-version uniqueness, restore checksum and create-new-workflow. TypeScript, ESLint and build PASS at that historical source SHA.
- Reuse status: historical evidence only. Current main differs substantially from that SHA; do not present the 2026-11-18 PASS as current-main PASS.

### 2026-12-01 version-list race repair

- Source: `e2e/AI_STUDIO_VERSION_RACE_REPAIR_20261201.md`
- Race implementation and 21-case E2E spec are now present in current main.
- The repair report explicitly records TypeScript / ESLint / production build / authenticated Playwright / DSH local scan as NOT_RUN for that exact branch head.
- Current main's `AiStudioVersionsPage.tsx` includes request sequence guards for list loads, latest-query callback refresh after marker mutation, synchronous per-execution mutation mutex, and restore request identity/mutex.
- Reuse status: code is present; exact current-main local acceptance remains NOT_RUN unless a newer exact-SHA local evidence record is found. Do not rerun the historical 222-row database matrix unless a changed dependency requires it.

## Current acceptance decision

- Previous workspace acceptance: PASS on historical SHA, reusable as historical evidence.
- Current-main race regression: TARGETED acceptance required on exact current main; do not repeat unrelated checksum numeric corpus unless canonicalizer changed.
- Suggested targeted suite: `e2e/ai-studio-version-list-load-race.spec.ts`, plus TypeScript, ESLint for touched files and production build when current-main verification is requested.
- Provider-level ComfyUI real workflow upload/consume/retry acceptance is a separate feature key and is not proven by this UI history.

## Repeat-acceptance policy

Use `feature_key + suite_key`. The old canonical checksum and 222-row paging tests are historical PASS; rerun only if canonicalization, version-marker APIs, pagination contract, tenant scoping, or restore flow changes. Race-specific tests are distinct suite coverage and remain NOT_RUN until exact-head local evidence exists.



## 2026-12-02 — ComfyUI live provider smoke
- Ops PR #75 merged to Ops main at `768338eb9003d01ac2e7fd4b3fe4b22ad3c4fac3`.
- Added `scripts/acceptance/comfyui_input_image_provider_smoke.py` and `docs/acceptance/COMFYUI_LIVE_PROVIDER_SMOKE.md`: bounded PNG/JPEG/WebP multipart upload, exact ComfyUI filename/subfolder/type acknowledgement, `/view?type=input` readback and byte-length/SHA-256 verification; optional bearer token, sanitized output; leaves input object because no verified stock input delete route exists.
- Local Ops acceptance evidence `docs/acceptance/evidence/20261202-ops-pr75-43243473/`: `bash scripts/local-acceptance.sh` exit 0, 213/213 PASS at source/test SHA `43243473991dba9e8638d1edf9cf610ff3160f10`.
- Exact merged-head CI run `46790754939` SUCCESS at `768338eb9003d01ac2e7fd4b3fe4b22ad3c4fac3`; only evidence files differ from locally accepted source/test SHA.
- Live ComfyUI provider smoke: NOT_RUN; I2I/Inpaint/IP-Adapter workflow consumption: NOT_RUN. This is a repeatable local provider acceptance tool, not a live provider PASS. Backend issue #982 remains OPEN.


## 2026-12-02 — Mainline source reconciliation

- AI Studio asset menu migration V249 is present in backend main `03d2e5376d7ef7549ea4993255a1ffc4e274858d`; frontend PR #310 is merged. Asset-library source implementation is present; local Flyway acceptance remains NOT_RUN.
- Creative version page on frontend main `25f149102f499036f5c44096c3239f5298bfa1b3` includes server-side pagination, table scroll and list/restore race guards. Targeted race spec exists; local targeted acceptance remains NOT_RUN. Broad main workflow run `46816504830` succeeded but is not a substitute for the local targeted race suite.


## 2026-12-02 — Current mainline reconciliation

- AI Studio V249 menu migration is present in backend main SHA `0beaadb2e69e02d1be277a216aa12cfe23293157`; it renames /ai/studio/assets to AI资产库 and hides legacy /ai/studio/ollama without deleting the row/grants.
- Frontend main `25f149102f499036f5c44096c3239f5298bfa1b3` includes the AI Studio routes and i18n aliases. Frontend #310 is merged.
- Creative version list pagination and race guards are present in current frontend main; broad workflow `46816504830` succeeded. Targeted local race acceptance and local Flyway acceptance remain NOT_RUN.
