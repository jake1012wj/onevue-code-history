# AI Studio：创作版本管理

- feature_key: `ai-studio.creative-version-workspace`
- module: `ai-studio`（现有 `onevue-ai`）
- status: PARTIAL (page/contract has historical work; current implementation and acceptance must be verified)
- menu_key / route / component: UNKNOWN
- canonical history: `knowledge/ai-studio-creative-version-workspace.md`

## 目标
为 AI Studio 创作任务提供可追溯版本、快照、差异比较和安全恢复能力。它不管理 AI Dev 的代码提交或 Git 分支。

## 功能边界
- 创作版本必须绑定对应 AI Studio 任务/资产与租户。
- 快照应有稳定 canonical JSON 与校验摘要；恢复前验证摘要和目标版本状态。
- 恢复失败不得留下永久 loading；LAN HTTP 缺少 crypto.subtle 时需使用已记录的 SHA-256 fallback。
- 版本历史、差异、恢复与当前任务/工作流的关系必须在页面与 API 中一致。

## 已知重复验收知识
- 前端 #297 历史验收记录过 21 项 version-race E2E PASS，涉及 checksum canonicalization、AntD strict locator、LAN HTTP SHA-256 fallback。
- 历史 PASS 只作为历史证据；当前 HEAD 是否受影响需按 feature_key + suite_key 比较依赖，不能直接视为当前 PASS。

## 验收
版本创建/列表/差异、canonical checksum、恢复成功/失败、并发恢复竞态、LAN HTTP fallback、权限/租户隔离、资产一致性和异常恢复。

## 待核实
当前菜单是否已显示、页面是否完整实现、菜单 ID/路由、API/数据表、最新精确 HEAD 及当前本地验收报告。

## Source reconciliation — page registration
- Current React main registers `aiStudioVersions` and maps it to `AiStudioVersionsPage`; V188 creates `创作版本管理` at `/ai/studio/versions` with component `ai/AiStudioVersionsPage`.
- Therefore the page component and menu are present in current source. Feature status should be treated as IMPLEMENTED at the route/page-registration layer, while detailed behavior and current acceptance still require evidence from the canonical creative-version history and current exact SHA.
- Do not recreate the page. Modify the existing page/API/contract only after reading `knowledge/ai-studio-creative-version-workspace.md`.
- Evidence: React main `d977bf2677a0001c0ceed829c1afa9d32caebda9`; Backend main `bcde1ca57c94334cb9d7278a689bb96657036809`, V188.
