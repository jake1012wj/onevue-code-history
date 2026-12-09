# 2026-12-09 第二轮并行推进：Admin E2E 诊断 PR、Backend 验收与 Ops 配额

## Admin 当前主干与失败证据

- main：`acd38e9ee7ffc7919cca549dc2d265f8c39784c2`
- 主干 Run：`48280197524`
- Typecheck/build/lint、管理页规范检查、规范单测 PASS。
- Authenticated AI Studio/video E2E FAIL。
- AI Dev isolation E2E FAIL。

### AI Chat 的已知失败

- Job：`148233075491`
- 测试文件：`e2e/ai-chat-per-conversation-model-picker.spec.ts`
- 第120行等待 `Local Ollama · qwen3.5:latest` option 超过120秒。
- 已确认 picker 可见，但目标动态模型 option 不存在。
- 当前生产加载链路为 Provider list -> Promise.all(provider model catalog) -> providerModelOptions -> Ant Select options。
- 失败日志没有 Provider API 命中计数、响应状态、浏览器错误和 options DOM，无法可靠区分 route 未命中、接口请求未触发、catalog envelope 解析失败或 options 未渲染。

### 本轮新建诊断 PR

- PR #423：<https://github.com/jake1012wj/onevue-admin/pull/423>
- Draft，未合并。
- Head SHA：`4697f6476e6cb75ad48ba232aacc91e1acc196e4`
- 文件 Blob：`4e3fdb553789c680db18089400d3fd7c714184b5`
- 改动只在 E2E spec：
  - Provider inventory/list/model catalog route hit counters。
  - pageerror、console error、requestfailed diagnostics。
  - 等待 Provider list 和模型目录请求命中，再检查 qwen option 实际进入 DOM。
  - 失败输出 catalog counters、picker text、options DOM、浏览器错误。
- 该 PR 是诊断性测试改进，不是生产代码修复。
- PR Run #48306151795 已生成，链接：https://github.com/jake1012wj/onevue-admin/actions/runs/48306151795
- 当前三个 Job 均 QUEUED：Admin page standard unit tests、Changed admin page standard、Typecheck and build。
- 该 workflow 当前配置没有在 PR 阶段执行完整 authenticated E2E；因此即使这三个 Job PASS，也不能替代 onevue-mac 上的 AI Chat authenticated E2E。
- PR Run 当前仍为 QUEUED，三个Job尚未启动；未验证 TypeScript/Playwright 语法，不得标 PASS。
- 最新复核 PR #423 无评论，Draft 状态未变。

## Backend 当前状态

- main：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- Run #9638：`48301381578`
- Unit tests：PASS
- Alert adapter security smoke：PASS
- PostgreSQL integration tests：IN_PROGRESS；最新步骤已推进到 `AI Studio workflow persistence IT`（之前依次经过 Job setup、Auth persistence and MFA concurrency IT）。
- 尚未全部结束，不可宣布 Backend Run 整体 PASS。
- MFA Reset 完整持久化恢复状态机仍是独立遗留项。
- 额外核对 Admin 前端 API 与 Backend controller 契约：前端 `src/api/ai.ts` 读取 `/ai/v1/chat/providers` 和 `/{providerKey}/models`，期待标准 ApiEnvelope；Backend `AiChatProviderCatalogController` 对应返回 Flux<ChatProviderView> / Mono<ChatModelCatalogView>，DTO 字段与前端契约吻合（providerKey/displayName/adapterType/defaultModel；providerKey/models/fetchedAt）。这排除了明显的字段命名不一致，但不能代替真实HTTP封装/路由命中验证。

## Ops：CI 基础设施与 Artifact 配额是两个问题

- main：`b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`
- Run #1524 attempt 2：四个 Job 在约两秒内结束。
- Job runner_id=0、runner_name 空、steps=[]，labels 为 ubuntu-latest。
- 日志返回 BlobNotFound；代码步骤没有执行。
- 因而归类为 GitHub Actions job allocation/log infrastructure failure，不归因 Python/Bash/JSON schema。

## 新增发现：GitHub Actions Artifact storage quota

Admin AI Dev E2E 日志显示：
`Failed to CreateArtifact: Artifact storage quota has been hit. Unable to upload any new artifacts.`

- 这发生在测试执行失败之后的证据上传阶段。
- 它不会解释授权按钮缺失或任务列表缺失，但会导致 trace/report 不能上传。
- 后续需要在 GitHub Actions Artifacts/Billing 中清理过期或无用 artifacts，或调整 artifact 保留与上传策略。
- 本轮没有删除任何 artifact，避免未经授权清除用户验收证据。
- 应优先保留失败 trace，清理时需明确保留策略；仅降低 retention days 不会立即释放当前已占用配额。

## 状态纪律

- Admin PR #423 是诊断改动，不是产品缺陷修复；未执行的测试标 NOT_RUN。
- Backend 只有两个 Job PASS，PostgreSQL Job 仍 IN_PROGRESS。
- Ops Job 没有实际 runner/steps，归类 NOT_EXECUTED。
- Artifact quota 是证据存储问题，不是产品代码失败。
- 不合并、不部署、不删除 artifacts，除非得到明确授权。


## 第三轮复核补充（2026-12-09）

### Admin PR #423 / workflow

- PR #423 仍 OPEN Draft，head `4697f6476e6cb75ad48ba232aacc91e1acc196e4`，无合并。
- Run #48306151795 仍 QUEUED；三个 Job：Admin page standard unit tests、Changed admin page standard、Typecheck and build 均未启动（runner/steps均无）。
- 当前没有 PR 检查 PASS 或 FAIL，状态是 QUEUED/NOT_RUN。
- 检查了 PR patch，改动仅限 `e2e/ai-chat-per-conversation-model-picker.spec.ts`，新增 route hit counters、pageerror/console/requestfailed和picker DOM失败快照；没有生产代码改动。

### Backend PostgreSQL IT 进度

- Run #48301381578：
  - Unit tests PASS
  - Alert adapter security smoke PASS
  - PostgreSQL integration tests IN_PROGRESS
- 最新步骤由 AI Studio workflow persistence IT 继续推进到 AI Redis shared-state IT。
- 未出现失败结论；仍不能把Job标为PASS。

### AI Dev 任务创建/列表路径代码复核

- `src/pages/admin/AiDevWorkbenchPage.tsx` Blob `6d608f4fdc810c9147a99e3ea2982ce18ea9f4dd`。
- `submitTask` 顺序为 POST create -> `refreshTasks(projectId, sessionId)`。
- `refreshTasks` 会先清空旧列表，再发 GET，使用递增 requestId 丢弃过期响应；项目/会话变化也会递增 requestId 并清空列表，防止旧上下文覆盖。
- 该实现具备基本竞态防护；仅凭旧 E2E 的列表超时，不能断定是 React 刷新竞态。下一步应采集 POST response task id、紧随其后的 GET list response中的task id集合、project/session id及页面实际行文本，区分后端租户/会话隔离、列表查询结果与渲染问题。
- `e2e/ai-dev-workbench-api-flow.spec.ts` Blob `7f9879daabe9e28179476838f59c65a2fe54d3c9` 已在 POST 成功后直接等待表格行；但没有显式断言随后 GET list 响应包含刚创建的 task id。该点适合补充诊断断言，不应盲目改业务逻辑。
- `AiDevWorkbenchPage.tsx` 中授权入口使用 `usePermission` 与 `has(...)`；需要用失败账号的 permission payload、授权API response、按钮DOM状态进一步确认，不能仅根据按钮超时认定权限系统故障。

### Artifact 配额复核

- 查询 Admin repo artifacts 当前第一页共 22 条。
- 可见最大artifact约 2.29 MB、1.44 MB，其余多为约 5.5 KB diagnostics。
- 该列表不足以证明配额消耗来源，也没有发现可安全删除的“无价值”artifact。
- 本轮未删除 artifacts；必须保留失败trace/报告直到有明确保留策略与用户授权。


## 第四轮复核与新增诊断 PR（2026-12-09）

### Backend Run #9638 最终结果

- Run：`48301381578`
- main SHA：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- Run status：completed / success。
- Unit tests：PASS。
- PostgreSQL integration tests：PASS。
- Alert adapter security smoke：PASS。
- 这是当前已核实的 Backend CI 全绿基线。仍不代表 MFA Reset 完整操作恢复状态机已实现；该项是未覆盖的产品能力遗留，不应被CI全绿掩盖。

### 新增 Admin PR #424：AI Dev 任务列表刷新诊断

- PR：https://github.com/jake1012wj/onevue-admin/pull/424
- Draft，未合并。
- 分支：`test/ai-dev-task-list-refresh-diagnostics`
- HEAD：`4980df78ea789f47205708a532c0bf3e26a73716`
- 文件 Blob：`ba2f04db8a52e753f7710db84c52e1b4581ce022`
- 在任务创建按钮点击前监听后续 GET tasks，校验 POST 返回task id存在，且随后的列表GET包含该id。
- 若列表缺少任务，失败信息包含接口URL、新task id和列表ID集合；若列表含ID但页面无行，则可继续定位React渲染层。
- Run #48307663317：https://github.com/jake1012wj/onevue-admin/actions/runs/48307663317
- 当前 Run QUEUED；PR E2E未执行，不能标PASS。

### Admin PR #423 仍排队

- PR #423 head：`4697f6476e6cb75ad48ba232aacc91e1acc196e4`
- Run #48306151795仍 QUEUED，三个基础Job均无runner/steps。
- 两个Draft PR均未合并；不要把诊断性改动记作生产修复。

### Artifact 配额

- Admin repo当前可见22个Artifacts，最大约2.29MB与1.44MB，其他大多为小型diagnostics。
- 列表数据不足以证明当前配额使用全貌；没有删除证据文件。
