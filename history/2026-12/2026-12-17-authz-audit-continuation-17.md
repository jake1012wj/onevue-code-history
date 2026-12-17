# 2026-12-17 权限治理与菜单快照继续推进（第 17 轮）

## 1. 前端 main 最新 workflow #3472

- main SHA：`067a197a6e70666758eca1030a2691eddb156f86`。
- commit message：`ci: 明确 onevue-mac 本地 E2E 配置入口 (#555)`。
- 已复核 main `.github/workflows/frontend-ci.yml`：主认证 E2E 与 AI Dev isolation E2E 的 resolver 均支持 `ONEVUE_OPS_ROOT`、`ONEVUE_E2E_ENV_FILE)、onevue-ops 实际键名映射和脱敏来源诊断。
- Workflow `49916817415`（frontend-ci #3472）：
  - Typecheck and build：SUCCESS。
  - Changed admin page standard：SUCCESS。
  - Admin page standard unit tests：QUEUED。
  - Authenticated AI Dev isolation E2E：QUEUED。
  - Authenticated AI Studio and video E2E：QUEUED。
- E2E 下游仍需等待单测/门禁后实际启动，当前 NOT_VERIFIED。

### 本机 E2E 配置入口

main 已支持从本机文件读取，但 self-hosted Runner 服务仍必须设置以下任一变量：
- `ONEVUE_OPS_ROOT)：onevue-ops 本机根目录；或
- `ONEVUE_E2E_ENV_FILE)：私有 env 文件绝对路径。

不需要发送真实路径或凭据。新 workflow 只输出入口是否设置、代理值来源类别及解析到的键名。

此前 PR #552 workflow #3464 的两组 E2E 均在代理预检失败，业务用例全部 SKIPPED；这不属于业务测试失败或通过。

## 2. 前端 #554 快照身份门禁已进入 main

- PR #554 merge commit：`491e022ff893688b57800713df65c9a0664c47c1)。
- main 后续 commit `6b2ead16d8a7b39e4172528a053f67a50bb6ce0c) 将 identity 字段统一为 `identityComplete)，与测试断言一致。
- 当前 main `067a197a6e70666758eca1030a2691eddb156f86` 包含此修正。
- 旧 workflow #3468 的单测 131 项中 130 pass / 1 fail，唯一失败为 identity 字段命名不一致；当前 main SHA 尚未取得新的单测 PASS。
- 对账器要求 tenantId + revision，扁平快照按 parentId 查直接子 BUTTON；CLI finding 非零退出。

## 3. 后端 PR #2011：可信租户菜单快照 API 与 PostgreSQL 回归

- URL：https://github.com/jake1012wj/onevue-webflux/pull/2011
- 最新 HEAD：`60442e57c732590ae7faa34e261c8b738bf35774`
- Base：`65a0101a3fbf39d68130fe948d9d1f7681c71771`
- 新增只读 `GET /system/audit/menu-catalog/snapshot)，仅需 `system:audit:menu)。
- tenantId 从服务端 TenantContext 获取，不接受客户端参数。
- revision 是菜单核验字段的确定性 SHA-256 内容哈希，不是数据库事务版本号。
- nodes 包含当前租户与 GLOBAL 作用域的所有未删除菜单和 BUTTON 节点，字段包含 parentId、type、permission、status、scopeType、tenantId 等；保留孤儿节点。
- 不返回角色 grants 或数据策略，不执行写操作。
- 新增 PostgreSQL 测试 `fullTenantCatalogIncludesOrphansButExcludesForeignTenantAndSoftDeletedRows`：
  - 应包含 GLOBAL 节点；
  - 应包含当前租户正常节点和父级缺失孤儿节点；
  - 应排除其他租户节点；
  - 应排除软删除节点。
- Workflow `49917765452`（backend-ci #11448）已派发，当前 run pending，Jobs API 尚未返回 jobs；新 SHA 验收 NOT_VERIFIED。
- PR 保持 Draft，未合并。

## 4. 后端 PR #2010 PostgreSQL 结果

Workflow `49908549927`（backend-ci #11443）：
- Unit tests：SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration：SUCCESS，758 tests / 0 failures / 0 errors / 1 skipped。
- OnevueMenuRepositoryPostgresIT：14 tests / 0 failures。
- MenuPermissionMountServicePostgresIT：23 tests / 0 failures。
- MenuTreeWriteLockPostgresIT：2 tests / 0 failures。
- MenuDataPolicyRepositoryPostgresIT：3 tests / 0 failures。
- Alert adapter security smoke 仍 QUEUED。

这些是测试环境结果，不等于生产租户真实菜单快照已完成 BUTTON 对账。

## 5. 其他已合并项

- Backend PR #2009 已合并；方法级响应式授权测试不等于 HTTP WebTestClient 验收，相关旧 workflow jobs 仍 QUEUED。
- Ops PR #135 已合并；main 包含 E2E gateway / tenantAdmin 字段映射。CI 执行日志不可用，本地 Python 测试 NOT_RUN。

## 6. MenuPage 挂载状态

源码清单仍有 10 个 MENU_BUTTON 写操作，manifest 的 menuId 全部 null；8 个刷新、视图、导航、取消操作分类为 NOT_MENU_BUTTON。
后续需在 #2011 新接口通过后导出真实快照，逐条确定 menuId，核验 BUTTON type=3、parentId 直接指向 MENU type=2、permission、scope、status，并做反向孤儿与页面漏挂载检查。多个操作共享 system:menu:edit 可对应同一 BUTTON，不重复造节点。

## 总体结论

前端 main 的两组 E2E resolver 统一改造已落地，Typecheck/build 和页面标准检查已通过；单测与认证 E2E 仍在排队。后端 #2010 的 3122 项单测和 758 项 PostgreSQL 集成均通过；#2011 正在增加真实 tenant-scoped 快照 API 及孤儿/跨租户/软删除 PostgreSQL 回归，最新 SHA 的 CI 仍待执行。MenuPage 10 个写操作的真实 MENU/BUTTON 绑定仍未验证，必须等快照导出后逐条确认。


---

# 2026-12-17 权限治理继续推进（第 18 轮）

## 1. 前端 main workflow #3472：已结束，E2E 实际失败

- 仓库：`jake1012wj/onevue-admin`
- Branch：`main`
- SHA：`067a197a6e70666758eca1030a2691eddb156f86`
- Workflow：`49916817415`（frontend-ci #3472），整体 `failure`。
- Job 结果：
  - Typecheck and build：SUCCESS。
  - Changed admin page standard：SUCCESS。
  - Admin page standard unit tests：SUCCESS。
  - Authenticated AI Development Workbench isolation E2E：FAILURE。
  - Authenticated AI Studio and video E2E：FAILURE。
- 两组 E2E 的本地配置加载、代理预检、凭据校验、依赖安装、Chromium安装、PR前端启动和登录页预检均成功；因此这次不是此前的 Runner 配置入口问题。

### AI Dev E2E 失败事实

- `ai-dev-workbench-api-flow.spec.ts:88`：配置快照接口响应不成功，`snapshotResponse.ok() === false`。
- `ai-dev-workbench-menu.spec.ts:72`：AI 配置目录子节点集合与预期不一致，多出一个节点。
- `ai-dev-requirement-analysis-flow.spec.ts:157`：初始需求分析模型阶段返回 HTTP 500（通用系统异常）。
- 提案/请求竞态用例步骤成功。
- 日志中 Playwright 业务测试有失败项；测试报告 artifact 上传因 GitHub Actions storage quota 已满而失败，导致无可下载 artifact。Job 日志本身仍可读取。

### AI Studio / 菜单权限 E2E 失败事实

- `authz-menu-tree-policy-single-load.spec.ts:81`：等待聚合资源树响应超时 120 秒；触发页面刷新后未观察到预期请求。
- `authz-menu-candidate-truncation.spec.ts`：未找到“展开历史权限”按钮，测试停在历史权限 UI 入口。
- `ai-menu-route-guard.spec.ts`：菜单路由授权用例登录/菜单响应前置条件失败。
- `ai-studio-menu-http-health.spec.ts`、`ai-studio-menu-layout.spec.ts`：模型中心页面/导航项未出现；旧测试仍要求“统一模型中心”及 Ollama 页面入口。
- `ai-studio-model-center-menu-dedup.spec.ts`：模型中心菜单去重用例未找到预期导航节点。
- `ai-studio-permission-isolation.spec.ts`：非管理员登录或菜单响应断言失败。
- `ai-top-navigation-root-compat.spec.ts`：测试要求真实菜单响应包含可剥离的 `/ai` 根节点，但前置条件不成立。
- `video-range-e2e.spec.ts`：Runner 未提供有效 MP4 fixture（文件大小为 0）。
- `ai-studio-version-restore.spec.ts`：历史工作流恢复与校验错误提示断言失败。
- `ai-studio-image-editor-roundtrip.spec.ts`：包含 fixture 文件不存在（`/tmp/e2e_ref.png`、`/tmp/e2e_inpaint.png`）、依赖未就绪错误码不符、请求响应超时等失败。
- `ai-studio-quick-video-base-precision.spec.ts`：无可用精度值时控件仍可用。
- `ai-studio-quick-video-scheduler.spec.ts`：独立批次按钮状态与素材选择超时。
- 同一 Job 内也有部分菜单、模型配置、刷新恢复、失败重试用例通过；不能将整个 Job 归为全部业务失败。
- artifact 上传因 Actions storage quota 已满失败；当前该 workflow 没有可用 artifact。不得把 artifact 上传失败误判为业务测试失败。

### 权限治理优先的具体待修

1. 先核实 `/permissions` 当前产品页面与旧 E2E 历史权限面板测试是否已经发生产品迁移；不应为了让旧用例通过而恢复孤儿权限独立列表。当前源码 `authz-menu-unified-historical-permissions.spec.ts` 已明确要求旧列表不再展示、扫描未接入时显示“尚未扫描”、且不发起旧列表/挂载写请求；但本轮日志的旧候选测试仍期待“展开历史权限”按钮，存在测试契约冲突。
2. 对菜单资源树单次加载测试，检查登录后的刷新、hash 路由和聚合接口监听顺序，区分页面没有请求与测试监听器挂载时序错误；不能直接修改为放宽断言。
3. 逐项确认菜单树、权限候选、MENU/BUTTON 真实业务逻辑，不以过时的 UI 断言覆盖当前统一治理方向。
4. AI Dev 配置快照 HTTP失败、模型阶段 500 应追踪后端响应和服务日志；不能归为纯前端问题。
5. 补齐视频/图像 fixture 的 runner 初始化与可用性检查；fixture 缺失应在测试前明确失败原因，不应让大量后续断言产生级联噪声。
6. 模型中心菜单旧契约需要与当前菜单数据及 AI 配置/AI Studio 页面设计核对后再决定修复页面还是更新测试。

## 2. 后端 PR #2011：最新 SHA 全部 CI Job SUCCESS

- 仓库：`jake1012wj/onevue-webflux`
- PR：#2011（Draft / open / 未合并）
- Branch：`feat/authz-menu-catalog-snapshot-20261217`
- HEAD：`60442e57c732590ae7faa34e261c8b738bf35774`
- Workflow：`49917765452`（backend-ci #11448），整体 SUCCESS。
- PostgreSQL integration Job：SUCCESS，`TOTAL: tests=759 failures=0 errors=0 skipped=1`；其中 AI Dev PostgreSQL suite：123 tests / 0 failures / 0 errors / 1 skipped。
- Unit tests Job：SUCCESS，`TOTAL: tests=3131 failures=0 errors=0 skipped=5`。
- Alert adapter security smoke：SUCCESS。
- 新 SHA 的三个 Job 均已结束成功；PR 继续保持 Draft，不自动合并。
- CI 结果只证明该 SHA 在测试环境通过；尚未导出真实租户快照，尚未完成生产 MENU/BUTTON 挂载核验。
- integration summary 的 `OnevueMenuRepositoryPostgresIT` 为 15 tests / 0 failures；`MenuPermissionMountServicePostgresIT` 为 23 tests / 0 failures；`MenuTreeWriteLockPostgresIT` 为 2 tests / 0 failures；`MenuDataPolicyRepositoryPostgresIT` 为 3 tests / 0 failures。

## 3. 真实菜单快照与 MenuPage 对账状态

- 后端 #2011 的 `GET /system/audit/menu-catalog/snapshot` 通过本轮 CI。
- tenantId 来自服务端 TenantContext，revision 是快照内容哈希；客户端不能指定租户。
- 下一步应在具备 `system:audit:menu` 权限的真实租户会话中调用接口，保留完整响应中的 tenantId、revision、tenantContextSource、nodes。
- 再使用前端 main 的快照扫描器对账 MenuPage 10 个 MENU_BUTTON 操作；按直接 parentId、type=3、permission、scope/status 逐项核验，并反向扫描孤儿节点。
- 当前仍没有可用真实快照文件，10 项 menuId 均不可从证据中确定，状态继续为 `SNAPSHOT_NOT_PROVIDED / NOT_VERIFIED`。不得猜测 menuId，也不得声称生产挂载成功。

## 4. Runner 证据与资源治理

- 前端两个 E2E Job 均成功解析本地配置入口，代理和账号预检通过，说明 resolver 修复有效。
- 两个 E2E Job 的 Playwright 报告/trace 上传都遇到 GitHub Actions storage quota 已满；artifact 上传失败不是业务测试失败，但会损失可下载 trace 证据。
- 需要清理已过期/无用 artifacts 或压缩/筛选上传内容，并将 JSON摘要/失败日志保留在 runner diagnostics；不得通过打印凭据或扩大日志暴露来补证据。

## 总体进度（第 18 轮）

- 后端菜单快照接口：代码级 CI 全部 SUCCESS；真实租户快照导出与菜单树对账待完成。
- 前端 main：编译、页面规范和页面规范单测 SUCCESS；两组认证 E2E FAILURE，已定位到菜单/权限测试契约、接口响应、模型服务、fixture和工作流恢复等多类问题。
- 菜单权限：旧孤儿权限UI与当前统一治理UI存在测试契约冲突，需先统一产品行为与测试预期；不能恢复独立孤儿列表。
- 证据完整性：GitHub Actions artifact quota 已满，trace/artifact 暂不可下载。
- 总体：权限治理主链路持续推进；生产 BUTTON 挂载状态仍 NOT_VERIFIED。验收修复与功能开发继续并行，未把 queued/跳过/未执行标记为 PASS。


---

# 2026-12-17 权限治理继续推进（第 19 轮）

## 1. 定位并修正历史权限 E2E 过期契约

- 直接核对前端 main：`067a197a6e70666758eca1030a2691eddb156f86`。
- `src/pages/admin/AdminLayout.tsx` 中 `permissions` 路由明确渲染 `PermissionGovernancePage`，不再渲染旧 `PermissionPage`。
- `PermissionGovernancePage.tsx` 明确说明旧未关联权限分页表格已从主视图移除；扫描和运行时对账未接入前显示“尚未扫描”，不展示伪造统计或修复入口。
- 但 `e2e/authz-menu-candidate-truncation.spec.ts` 仍期待旧“展开历史权限”按钮、旧未关联权限分页表格、旧候选推荐和旧挂载交互。这是过期测试与当前产品路由不一致，不应通过恢复旧 UI 来满足。
- 当前 main 的 `e2e/authz-menu-unified-historical-permissions.spec.ts` 已覆盖新契约：治理工作台可见、权限溯源和页面操作覆盖均未扫描、旧列表不展示、不请求旧列表接口、不发挂载写请求。

## 2. 前端 Draft PR #556

- PR：https://github.com/jake1012wj/onevue-admin/pull/556
- Branch：`test/authz-retire-stale-history-permission-e2e-20261217`
- Base：main `067a197a6e70666758eca1030a2691eddb156f86`
- HEAD：`07ba068d7c93e48710bb7a29b11dfba6ef241ee0`
- Commit：`07ba068d7c93e48710bb7a29b11dfba6ef241ee0`
- 变更：删除过期的 `e2e/authz-menu-candidate-truncation.spec.ts`（165 行）；保留新统一工作台契约测试。
- 候选截断能力本身并未实现；未来接入新扫描/候选推荐后，需按新工作台交互补回候选截断测试，不能误报功能已完成。
- PR 状态 Draft / open / 未合并。
- Workflow：`49989556867`（frontend-ci #3473），head SHA 与 PR 一致；查询时 Unit tests `in_progress`，Changed admin page standard 与 Typecheck/build `queued`。尚未有最终结论。
- 本地 Playwright / lint：`NOT_RUN`；等待 exact-head CI。
- 已在前端 issue #544（双向扫描器）和 #520（权限管理信息架构）追加 PR 链接与处理依据。

## 3. 当前权限治理扫描器的真实能力边界

- main `tools/menu-button-reconciliation.mjs` 当前要求调用方显式提供 `menuId`，不从 route、permission code 或名称相似度猜测。
- 快照必须提供 `tenantId` 与 `revision`，否则返回 `NOT_VERIFIED`。
- 能核验：MENU type=2、BUTTON type=3、BUTTON 直接 parentId、权限码匹配、重复码、禁用按钮、作用域/租户差异、无引用 BUTTON 候选。
- 但 main `tools/authz-frontend-source-inventory.mjs` 与菜单对账核心之间尚未完成稳定 action→MENU 显式绑定；扫描器也尚未通过真实租户快照完成全量集成核验。
- MenuPage 的 10 项写操作不能因源码回调存在就视为数据库挂载完成；仍须保留 `SNAPSHOT_NOT_PROVIDED / NOT_VERIFIED`，直到取得可信快照并建立显式 menuId 绑定。
- 后端 PR #2011 的快照 API HEAD `60442e57c732590ae7faa34e261c8b738bf35774` 已通过 workflow #11448 的三个 Job；PR 仍 Draft，未合并。真实租户接口调用与快照导出尚未完成。

## 4. 前端 main #3472 的 E2E 根因分类修正

- main workflow #3472 / run `49916817415` 的认证 E2E 代理、凭据和登录页预检成功，已经运行真实 Playwright 用例；两组 Job FAILURE。
- 历史权限候选截断用例属于旧页面契约，应退役（由 PR #556 处理），不是恢复旧页面。
- 资源树单次加载测试超时仍需单独查明接口请求是否未发出、路由切换/刷新行为或监听时序，不应与旧测试契约冲突混为一谈。
- AI Dev 配置快照失败和需求分析阶段 HTTP 500 仍需后端服务响应证据。
- 视频/图像 E2E fixture 缺失仍需单独修复。
- artifact 上传失败原因是 GitHub Actions storage quota hit；这影响报告/trace留存，不是业务用例本身失败的原因。

## 总体进度（第 19 轮）

- 后端可信快照接口：最新 SHA CI 全部 SUCCESS；真实租户快照尚未取得。
- 前端权限页面：旧历史权限测试与新工作台契约冲突已定位，修正 Draft PR #556 已建立；exact-head CI 尚未结束。
- 权限扫描：快照身份 fail-closed 已具备；action→MENU 显式映射和真实快照双向核验仍未完成。
- MenuPage 10 项写操作：真实 menuId / BUTTON 挂载继续 `NOT_VERIFIED`。
- 验收纪律：PR #556 本地测试 NOT_RUN，workflow 未完成，不宣称 PASS；不恢复旧孤儿权限列表，不自动修改生产权限数据。


---

# 2026-12-17 权限治理继续推进（第 20 轮）

## 1. 前端菜单资源树超时根因：页面请求与 E2E 聚合契约不一致

- main：`jake1012wj/onevue-admin` SHA `067a197a6e70666758eca1030a2691eddb156f86`。
- E2E：`e2e/authz-menu-tree-policy-single-load.spec.ts` 等待 GET `/system/authorization/resource-tree/menus-with-policies`，并断言聚合接口只调用一次、旧 `/menus` 与独立 `/system/menu/data-policy/summaries` 不调用、字符串大主键精确保留、策略摘要显示。
- 但 main 的 `src/pages/admin/MenuPage.tsx` 实际调用 `fetchAuthorizationMenuTree()`，请求 `/system/authorization/resource-tree/menus`；聚合接口根本不会从菜单页面发出。故 120 秒超时是产品代码/API契约回退，不是简单的 Playwright listener timing 问题。
- `menuResourceCatalog.d.mts` 和 `menuResourceCatalog.mjs` 已支持 `dataPolicySummary` 字段及 `updateMenuDataPolicySummary`，但 MenuPage 未加载/显示策略摘要。
- 这也不符合菜单首屏随菜单返回数据策略摘要的既定方向。

## 2. 前端 Draft PR #557：恢复菜单与数据策略摘要聚合加载

- PR：https://github.com/jake1012wj/onevue-admin/pull/557
- Branch：`fix/menu-page-embed-policy-summary-20261217`
- Base：main `067a197a6e70666758eca1030a2691eddb156f86`
- HEAD：`dba111e84fe6277927b242100e4b706d03fd8e50`
- Commit 1：`d40f1290c60ace6f0a5c186edd6402a9e7f32e3d`，MenuPage 改为 `fetchAuthorizationMenuTreeCatalog()`，用聚合响应的 menuDataPolicySummaries 按字符串 menuId 通过 `updateMenuDataPolicySummary` 回挂到节点，并展示 `SCHEMA · vREVISION`。
- Commit 2 / HEAD：`dba111e84fe6277927b242100e4b706d03fd8e50`，更新 `menu-tree-policy-summary-contract.test.mjs`，约束菜单首屏单次聚合加载和策略编辑职责分离。
- 数据策略配置编辑仍由独立数据权限页面负责；菜单管理展示其随菜单返回的摘要，不把策略编辑写操作移回菜单页面。
- 原有 E2E 不放宽，继续验证单次请求、旧接口零调用、字符串大主键和摘要展示。
- PR Draft / open / 未合并；本地 typecheck、lint、Playwright 均 `NOT_RUN`。
- Workflow：`49989948481`（frontend-ci #3474），head SHA 与 PR 一致。查询时三个 Job 均 queued，尚未运行。

## 3. 前端 Draft PR #556：exact-head 单测成功，其他 Job 仍排队

- PR #556 HEAD：`07ba068d7c93e48710bb7a29b11dfba6ef241ee0`。
- Workflow：`49989556867`（frontend-ci #3473）。
- Admin page standard unit tests Job `154089633603`：SUCCESS，guard unit tests 与页面 inventory migration report 完成。
- Changed admin page standard Job `154089633921`：查询时仍 in_progress，但只到 Set up job。
- Typecheck and build Job `154089634122`：仍 queued。
- 因此 workflow 未结束，PR 保持 Draft；只记录单测 Job 成功，不扩展成整条验收通过。
- 已在 PR #556 追加 exact-head 状态说明。

## 4. 后端可信菜单快照 PR #2011 状态

- HEAD：`60442e57c732590ae7faa34e261c8b738bf35774`。
- PR 仍 Draft / open / 未合并；最新 workflow #11448 三个 Job 均 SUCCESS（PostgreSQL integration 759/0/0/1 skipped，unit tests 3131/0/0/5 skipped，security smoke SUCCESS）。
- 真实租户快照尚未导出；MenuPage 10 个 MENU_BUTTON 写操作的 menuId 及真实 BUTTON parentId 挂载仍 `NOT_VERIFIED`。

## 5. 当前执行约束与下一步

1. 前端 #556、#557 workflow 均使用 self-hosted onevue-mac Runner；#556 已有 Job 只运行到 Set up job，#557 尚全部 queued。不要再重复触发同类 workflow，先释放/确认 Runner 队列，再跟踪 exact-head 结果。
2. #557 首先检查 TypeScript、菜单页规范与 `menu-tree-policy-summary-contract`；若失败，按具体错误修复，不放宽现有 E2E。
3. #556 只有全部 Job 完成后才能判断 PR 验收状态。
4. 对后端 #2011 的真实快照调用，需要具备 `system:audit:menu` 的可信租户会话；不能通过猜测或普通菜单权限代替。
5. 扫描器必须继续 fail-closed；未提供 tenantId/revision 的快照不得产出孤儿/未挂载结论。
6. 继续保持菜单操作→MENU/BUTTON 与 MENU/BUTTON→页面操作双向核验，历史角色授权/审计证据保留。

## 总体进度（第 20 轮）

- 真实根因：MenuPage 使用旧 `/menus` 接口，导致 E2E 等待的 `/menus-with-policies` 从未发出；已用 Draft PR #557 恢复聚合数据契约。
- 历史权限旧 E2E：Draft PR #556 已删除退役页面契约；其单测 Job SUCCESS，其他 Job 未结束。
- 后端快照 API：CI 全部 SUCCESS，真实租户快照未导出。
- MenuPage 10 项写操作真实 BUTTON 挂载：`NOT_VERIFIED`。
- 本地测试未运行；PR #556/#557 均未合并；未把 queued/in_progress 视为 PASS。


---

# 2026-12-17 权限治理继续推进（第 21 轮：CI 状态复核）

## 前端 PR #556（exact HEAD）

- PR：https://github.com/jake1012wj/onevue-admin/pull/556
- Workflow：`49989556867`，HEAD `07ba068d7c93e48710bb7a29b11dfba6ef241ee0`。
- Admin page standard unit tests Job `154089633603`：SUCCESS。
- Changed admin page standard Job `154089633921`：SUCCESS。
- Typecheck and build Job `154089634122`：`in_progress`，但仅停留在 `Set up job`，尚无构建日志或结果。
- Workflow 整体仍 `in_progress`，结论为空。已在 PR #556 评论中更新，继续 Draft，不把两个 Job 的成功扩大为整体验收通过。

## 前端 PR #557（exact HEAD）

- PR：https://github.com/jake1012wj/onevue-admin/pull/557
- Workflow：`49989948481`，HEAD `dba111e84fe6277927b242100e4b706d03fd8e50`。
- Typecheck and build Job `154090909873`、Admin page standard unit tests Job `154090910315`、Changed admin page standard Job `154090910415` 均仍 `queued`。
- 尚无任何 Job 运行结果；已在 PR #557 评论中记录。未重复触发相同 workflow，避免挤占 self-hosted Runner 队列。

## 附加检查

- 核对中文和英文 i18n：`system.field.dataPolicy`、`system.field.dataPolicyRevision` 均已存在；本次 PR #557 新增列标题使用已有数据策略翻译键，不需要引入新的 locale key。
- 核对现有 E2E `authz-menu-tree-policy-single-load.spec.ts`：明确断言聚合接口只请求一次、旧菜单树和旧摘要接口不请求、长字符串主键精确关联，并期待显示 `ORG_SCOPE · v3`；PR #557 保持该断言不变。
- 后端 PR #2011 的快照 API仍只证明代码级结构与 CI，不代表已取得真实租户数据；没有可信会话和快照证据前，10项MenuPage写操作挂载核验继续 `NOT_VERIFIED`。

## 总体进度（第 21 轮）

- #556：2/3 Job SUCCESS，Typecheck/build 启动阶段未完成；Workflow `in_progress`。
- #557：3/3 Job QUEUED，未运行。
- 后端 #2011：CI已通过；真实租户快照待导出。
- MenuPage 10项写操作与BUTTON直接父级挂载：`NOT_VERIFIED`。
- 没有合并 PR，没有把 queued/in_progress 当 PASS。


---

# 2026-12-17 权限治理继续推进（第 22 轮：后端快照主线合并）

## 1. 后端可信菜单快照 PR #2011 已合并

- Repo：`jake1012wj/onevue-webflux`
- PR #2011：closed / merged。
- Head：`60442e57c732590ae7faa34e261c8b738bf35774`
- Merge commit：`95714da0afdbdcaf0f33c74d2287435d1e693038`
- main 已包含 `GET /system/audit/menu-catalog/snapshot`，Controller 文件 SHA `7045c22299784992753db5e56b6e4eb6f84f34aa`。
- 端点无客户端 tenantId 参数，`system:audit:menu` 授权；租户来自 `TenantContext.requireTenantId()`；输出节点包含 id/parentId/name/path/component/type/permission/status/scopeType/tenantId/hidden，保留当前租户及GLOBAL未删除节点；revision 为内容 SHA-256。
- Merge 后 main workflow `49990266200`：
  - Alert adapter security smoke Job `154091962215`：SUCCESS。
  - Unit tests Job `154091962672`：IN_PROGRESS。
  - PostgreSQL integration tests Job `154091962683`：QUEUED。
- 所以 PR 已合并，但合并后 main workflow 仍未完成；不能把原 PR workflow SUCCESS 或 merge 本身等同于 main 全部验收完成。
- 已在前端 Issue #544 和 #520 追加主线合并与待验证状态。

## 2. 前端 PR #556 基础验收 Job 全部完成

- PR：https://github.com/jake1012wj/onevue-admin/pull/556
- HEAD：`07ba068d7c93e48710bb7a29b11dfba6ef241ee0`
- Workflow：`49989556867` / frontend-ci #3473。
- Admin page standard unit tests Job `154089633603`：SUCCESS。
- Changed admin page standard Job `154089633921`：SUCCESS。
- Typecheck and build Job `154089634122`：SUCCESS。
- Authenticated AI Studio and video E2E Job `154092490650`：QUEUED。
- Authenticated AI Development Workbench isolation E2E Job `154092490790`：QUEUED。
- 基础三 Job 全成功，但两个认证 E2E 未运行，整条 workflow 仍未完成；PR 保持 Draft。已在 PR #556 评论追加状态。

## 3. 前端 PR #557 继续等待

- PR：https://github.com/jake1012wj/onevue-admin/pull/557
- HEAD：`dba111e84fe6277927b242100e4b706d03fd8e50`
- Workflow：`49989948481` / frontend-ci #3474。
- Typecheck and build Job `154090909873`：IN_PROGRESS，Runner `onevue-mac-admin`。
- Admin page standard unit tests Job `154090910315`：QUEUED。
- Changed admin page standard Job `154090910415`：QUEUED。
- PR 仍 Draft，不重复触发同类 workflow。

## 4. 双向审计工具与证据边界复核

- `tools/authz-menu-button-audit.mjs` 的菜单绑定采用 `EXACT_ROUTE_FILE_LINE_CONTROL_EVENT_MATCH_ONLY`，只接受显式 `menuId`；缺失绑定产生 REVIEW，不按路由、名称或权限码猜测。
- `tools/authz-frontend-source-inventory.mjs` 当前可采集页面路由/组件、事件与部分 API endpoint 证据，但文档已说明封装 API、跨文件动态 URL 仍需索引关联。
- `tools/menu-button-reconciliation.mjs` 需要 menuSnapshot.nodes、tenantId、revision；缺任何身份字段时 fail-closed 为 `NOT_VERIFIED`。
- MenuPage 10 个写操作清单仍全是 `menuId: null`。不能仅凭 MenuPage 源码推导真实菜单主键；需先导出真实可信快照，再建立有来源证据的显式绑定。
- 当前没有取得真实租户快照，因此10项操作的 MENU/BUTTON 挂载及反向孤儿结论继续 `NOT_VERIFIED`。

## 5. 本轮已执行评论更新

- PR #556：记录三个基础 Job SUCCESS、两个认证 E2E QUEUED。
- Issue #544：记录后端快照 API 合并、main workflow 未完成、真实挂载未验证。
- Issue #520：记录 #556/#557 及后端快照主线状态。

## 总体进度（第 22 轮）

- 后端可信快照 API：已合并至 main；merge commit `95714da0afdbdcaf0f33c74d2287435d1e693038)。
- 后端合并后 main CI：1 Job SUCCESS、1 IN_PROGRESS、1 QUEUED。
- 前端 #556：基础三 Job SUCCESS；2 个认证 E2E QUEUED。
- 前端 #557：typecheck/build IN_PROGRESS；2 个 Job QUEUED。
- 真实租户快照及10项 MENU_BUTTON挂载：`NOT_VERIFIED`。
- 没有把 queued/in_progress 当 PASS；#556/#557 继续 Draft，未自动合并。


---

# 2026-12-17 权限治理继续推进（第 23 轮：修复 #557 CI 确定性语法错误）

## 1. #557 exact-head CI 失败根因

- Repo：`jake1012wj/onevue-admin`
- PR #557：`fix/menu-page-embed-policy-summary-20261217`，保持 Draft/open。
- 失败提交：`dba111e84fe6277927b242100e4b706d03fd8e50`。
- Workflow #3474 / run `49989948481`。
- Typecheck and build Job `154090909873`：FAILURE，exit code 1。
- 日志精确定位 `tools/menu-tree-policy-summary-contract.test.mjs:15`：正则 `/fetchMenuDataPolicy\(|saveMenuDataPolicy\()/` 多出未转义右括号，ESLint 报 `Invalid regular expression: Unmatched ')'`。
- 同Job还报告 GitHub Actions artifact storage quota 已满，诊断日志上传失败；这是独立的工件存储问题，不是 TypeScript/构建根因。
- 原 run 的两个 E2E 因依赖 Job 失败而 SKIPPED；不能计为通过。Changed admin page standard 被取消。

## 2. 已修复并触发新 exact-head workflow

- 修复提交：`7c78fe4ff44e211e13b52d6d8db1978be117953b`。
- 文件：`tools/menu-tree-policy-summary-contract.test.mjs`，blob `07b00c29ebe7df092d3f50e3e931edc148dc02a4`。
- 修复只移除正则表达式中多余的右括号，使其匹配旧API函数调用前缀；未改菜单聚合接口、策略摘要行为或放宽断言。
- 自动触发新 workflow #3475 / run `49990856871`，head SHA 精确等于修复提交；截至本轮查询仍为 PENDING，jobs 尚未生成。新提交尚未验收。
- 已在 PR #557 评论记录根因、修复SHA和新 workflow 状态。

## 3. 其他验收状态复核

### 前端 PR #556

- HEAD `07ba068d7c93e48710bb7a29b11dfba6ef241ee0)。
- Workflow #3473 / run `49989556867` 状态回到 QUEUED，两个认证 E2E Job `154092490650` 与 `154092490790` 仍 QUEUED。
- 三个基础 Job（单测、changed admin page、typecheck/build）均 SUCCESS；整条 workflow 未完成。

### 后端主线

- PR #2011 已合并，merge commit `95714da0afdbdcaf0f33c74d2287435d1e693038`。
- 合并后 main workflow `49990266200)：Alert adapter security smoke Job `154091962215` SUCCESS；Unit tests Job `154091962672` IN_PROGRESS；PostgreSQL integration Job `154091962683` QUEUED。
- 真实租户菜单快照尚未导出，MenuPage 10项写操作的 menuId 和数据库实际 BUTTON 挂载仍 NOT_VERIFIED。

## 4. 本轮外部记录

- PR #557 已追加 CI 根因修复评论，comment id `7797163441`。
- 本轮未重复触发旧 workflow，修复提交通过push自动触发新 run。

## 总体进度（第 23 轮）

- 后端可信菜单快照 API：已合并；合并后 main CI 仍 1 SUCCESS / 1 IN_PROGRESS / 1 QUEUED。
- 前端 #556：基础 3 Job SUCCESS；2 个认证 E2E QUEUED。
- 前端 #557：原 Typecheck/build 失败已定位并修复；新 exact-head workflow #3475 PENDING，未验收。
- 真实租户快照及逐条 MENU/BUTTON 挂载：NOT_VERIFIED。
- Artifact storage quota：仍满，工件上传失败为独立运维问题。


### #557 新 workflow Job 已生成（补充状态）

- Workflow #3475 / run `49990856871`，exact HEAD `7c78fe4ff44e211e13b52d6d8db1978be117953b`。
- Changed admin page standard Job `154094121511`：QUEUED。
- Admin page standard unit tests Job `154094121817`：QUEUED。
- Typecheck and build Job `154094122123`：QUEUED。
- PR #557 保持 Draft/open。三个Job尚未启动，未产生新的测试结果。


---

# 2026-12-17 权限治理继续推进（第 24 轮：并行验收状态复核）

## 1. 前端 PR #557：修复提交 exact-head workflow 尚未启动

- Repo：`jake1012wj/onevue-admin`
- PR：https://github.com/jake1012wj/onevue-admin/pull/557
- Branch：`fix/menu-page-embed-policy-summary-20261217`
- 修复 HEAD：`7c78fe4ff44e211e13b52d6d8db1978be117953b`
- Workflow #3475 / run `49990856871`。
- Changed admin page standard Job `154094121511`：QUEUED。
- Admin page standard unit tests Job `154094121817`：QUEUED。
- Typecheck and build Job `154094122123`：QUEUED。
- 本轮两次查询均确认三个 Job 仍 QUEUED，未见任何步骤启动；不将排队视为测试结果，不重复触发相同 workflow。
- PR 继续 Draft/open/未合并。聚合加载、数据策略摘要、长字符串 menuId 关联等变更尚未取得该 SHA 的 CI 验收。

## 2. 前端 PR #556：基础检查通过，认证 E2E 尚未完成

- PR：https://github.com/jake1012wj/onevue-admin/pull/556
- HEAD：`07ba068d7c93e48710bb7a29b11dfba6ef241ee0`
- Workflow #3473 / run `49989556867`。
- Admin page standard unit tests Job `154089633603`：SUCCESS。
- Changed admin page standard Job `154089633921`：SUCCESS。
- Typecheck and build Job `154089634122`：SUCCESS；步骤包括 typecheck、全仓 lint audit、菜单资源树单次加载契约测试、BFF session expiry contract、Vite build，均成功。
- Authenticated AI Studio and video E2E Job `154092490650`：IN_PROGRESS，但当前仅到 Set up job。
- Authenticated AI Development Workbench isolation E2E Job `154092490790`：QUEUED。
- 基础检查 3/3 SUCCESS；认证 E2E 仍未完成，workflow整体不能标 PASS，PR继续Draft。

## 3. 后端 main：单测与安全 smoke 已完成，PostgreSQL 集成仍运行

- Repo：`jake1012wj/onevue-webflux`
- main workflow / run `49990266200`。
- Alert adapter security smoke Job `154091962215`：SUCCESS。
- Unit tests Job `154091962672`：SUCCESS。步骤确认授权源码清单回归、AI domain/database boundary、AI domain boundary regression、Maven模块引用检查、unit tests、OneVue model Agent tests、WAL retention regression均成功。
- PostgreSQL integration tests Job `154091962683`：IN_PROGRESS，但本轮查询仅显示 Set up job。
- 因PostgreSQL集成尚未结束，main workflow仍未完成；不能把后端主线整体标为PASS。

## 4. Runner 队列与执行策略

- #557 三个 Job 两次轮询仍QUEUED；#556 两个认证E2E有一个停留在Set up job、另一个排队；后端PostgreSQL集成Job也停留在Set up job。
- 当前证据显示多个仓库的 self-hosted Runner 任务存在排队/启动延迟，但本轮没有Runner诊断日志，不能断言具体是Runner离线、并发上限还是队列阻塞。
- 不重复触发相同workflow，不以重新运行制造虚假的进展；优先等待既有队列并持续轮询具体Job。

## 5. 真实租户菜单快照和双向挂载审计

- 后端可信接口已合并至main：`GET /system/audit/menu-catalog/snapshot`，需要 `system:audit:menu`，租户从服务端TenantContext取得。
- 本轮没有获得具备该权限的真实租户会话，也没有导出快照；因此tenantId、revision、tenantContextSource、nodes尚不可用于扫描。
- MenuPage 10个写操作的menuId显式绑定、真实BUTTON type=3及直接parentId挂载、permission/scope/status核验，以及反向孤儿BUTTON核验，全部继续 `NOT_VERIFIED`。
- 不按路由、权限码前缀、按钮名称相似度推断menuId；不修改生产权限数据。
- 下一步在真实租户授权会话中导出快照，再将每项页面操作关联到route/page/component/control/event/API/controller/service/permission/MENU/BUTTON证据，执行页面操作→菜单节点与菜单BUTTON→页面操作双向审计。

## 总体进度（第 24 轮）

- 前端 #557：修复SHA `7c78fe4ff44e211e13b52d6d8db1978be117953b`，3 Job QUEUED，未验收。
- 前端 #556：基础3 Job SUCCESS；认证E2E 1 IN_PROGRESS（仅Set up job）、1 QUEUED；整体验收未完成。
- 后端 main：安全smoke与单测SUCCESS；PostgreSQL integration IN_PROGRESS（仅Set up job）；整体验收未完成。
- 真实租户菜单快照与MenuPage 10项MENU/BUTTON挂载：NOT_VERIFIED。
- 未重复触发队列任务；未把QUEUED/IN_PROGRESS/SKIPPED/NOT_RUN标记为PASS；PR #556/#557保持Draft。


---

# 2026-12-17 权限治理继续推进（第 25 轮：主线代码复核与双向审计缺口收敛）

## 1. 当前前端 main 内容核验

- 以 GitHub compare 对比旧基线 `067a197a6e70666758eca1030a2691eddb156f86` 与当前 `main`，main 已前进 9 个提交，未落后该基线。
- compare 文件清单显示主线包含：
  - `src/pages/admin/MenuPage.tsx` 菜单聚合读取修改；
  - `tools/fixtures/menu-page-action-classification.example.json` MenuPage 操作分类样例；
  - `tools/menu-tree-policy-summary-contract.test.mjs` 聚合契约测试；
  - `e2e/authz-menu-candidate-truncation.spec.ts` 退役旧历史权限列表 E2E；
  - `.github/workflows/frontend-ci.yml` 相关门禁调整。
- 当前 main `MenuPage.tsx` 实际调用 `fetchAuthorizationMenuTreeCatalog()`，从聚合响应读取 menus 与 menuDataPolicySummaries，并用字符串 menuId 回挂摘要；这证明代码内容已进入当前 main 文件，不等于所有相关 E2E 已通过。
- 当前文件 blob：
  - MenuPage：`99860000c8c70acd1e1523aeac583b47830e4aa1`
  - 操作分类 fixture：`87e7b6825e0c5809414c86792da5974259f60c01`
  - 双向审计入口：`5b96e74ead50cbd0d0db94b54d5ef9bbf9c9fa58`
  - 对账核心：`52b83e12733c9c2c360170e40f7bde6f68c80736`

## 2. 双向扫描器直接源码复核结果

- `authz-frontend-source-inventory.mjs` 仍定位为静态源码清单；源码明确声明跨文件封装API、动态URL、复杂动态组件/回调仍有待追踪限制。
- `authz-menu-button-audit.mjs` 通过 route/file/line/control/events 精确连接分类记录；缺失、重复或扫描不到的绑定都进入 REVIEW，不猜归属。
- MenuPage 分类 fixture 当前含 10 个 MENU_BUTTON 操作和 8 个 NOT_MENU_BUTTON 操作分类；10 个 MENU_BUTTON 的 `menuId` 仍全部为 null。
- 10项操作涵盖行内排序、行编辑、禁用、启用、删除、创建子菜单、创建BUTTON、保存排序、工具栏创建、表单提交。非业务写操作包含刷新、展开/收起、查询切换、列设置、数据权限导航、取消。
- 对账核心只在快照具备 tenantId、revision、nodes 后执行；检查 type=2 MENU、type=3 BUTTON、直接 parentId、permission 完全匹配、禁用状态、scope/tenant差异、重复码，并反向生成 BUTTON_NODE_ORPHAN 候选。
- 当前 fixture 仍是示例分类，不是真实 menuId 绑定或数据库对账结果。未获得真实租户快照和 route→MENU 显式证据映射，生产挂载继续 NOT_VERIFIED。

## 3. 本轮发现并记录的信息架构契约冲突

- Issue #520 原描述要求“菜单树/按钮树与数据策略摘要分开请求”，但当前 main MenuPage 已使用聚合接口一次读取菜单和策略摘要，并仅在菜单页展示摘要，不承载策略编辑。
- 已在 Issue #520 新增评论 `7797238925`，建议同步为：菜单管理展示菜单/BUTTON树及随菜单返回的数据策略摘要；数据权限页面独立负责策略编辑/保存/审计；读取可聚合，写入与编辑职责保持分离。
- 不因契约修订声称生产策略数据已验证。

## 4. Issue #544 双向扫描器后续要求已补充

- 已在 Issue #544 新增第25轮复核评论 `7797238390`。
- 明确后续需将示例 fixture 升级为可审计 manifest，增加稳定 operationId、handler/API证据、人工确认人/原因/证据引用；行号只作定位，不作为唯一身份。
- 增加 route→MENU 显式映射证据，不使用路径/权限码前缀猜测。
- 要求 manifest 与 AST inventory 双向覆盖校验；接入后端可信快照导出元数据；逐项执行 action→MENU/BUTTON 和 BUTTON→页面操作/endpoint 反向核验。
- 补充动态组件、回调工厂、Toolbar转发、表格行操作、跨文件API wrapper fixture，并在 exact-main 运行Node tests，记录命令、exit code、测试数与报告摘要。
- 本轮没有真实租户快照，没有运行本地 scanner/Node tests，也没有修改生产权限记录；相关状态仍 NOT_VERIFIED/NOT_RUN。

## 5. 并行验收状态复核

- 前端 #557 run `49990856871`：三个Job `154094121511`、`154094121817`、`154094122123` 均 QUEUED；workflow run 状态 PENDING。
- 前端 #556 run `49989556867`：基础单测、页面规范、typecheck/build 三项 SUCCESS；认证 AI Studio/video Job `154092490650` IN_PROGRESS；AI Dev isolation Job `154092490790` QUEUED；workflow仍未完成。
- 后端 main run `49990266200`：安全 smoke `154091962215` SUCCESS，unit tests `154091962672` SUCCESS，PostgreSQL integration `154091962683` IN_PROGRESS。
- 当前尝试下载两个进行中Job日志时 GitHub 返回 BlobNotFound；无可读日志不能推断测试失败或成功。
- 不重复触发相同workflow；不把 queued/in_progress/pending/skipped 视为 PASS。

## 总体进度（第 25 轮）

- 菜单页聚合数据策略摘要：当前 main 文件已包含实现；相关exact-head CI仍待完整结束。
- 旧历史权限 E2E：当前 main 文件清单显示旧候选截断用例已移除；新治理工作台测试仍需认证 E2E结果。
- 双向扫描器：源码静态清单、显式绑定、快照对账核心存在；但真实route→MENU manifest、可信快照导出和完整反向审计尚未完成。
- MenuPage 10项写操作：menuId全部null，真实BUTTON挂载 NOT_VERIFIED。
- 真实租户快照：未取得；生产权限记录未改动。
- Issue #544/#520 已补充本轮具体实现要求与契约冲突，评论ID分别 `7797238390`、`7797238925`。


---

# 2026-12-17 权限治理继续推进（第 26 轮：认证 E2E 步骤级取证与工作流修复）

## 1. 前端 #556 认证 E2E 步骤级结果

- Repo：`jake1012wj/onevue-admin`
- Workflow #3473 / run `49989556867`。
- AI Studio/video Job `154092490650` 当前仍 IN_PROGRESS。
- 已完成步骤：Runner setup、checkout、Node setup、本地 E2E 配置加载、代理配置检查、认证凭据预检、依赖安装、Playwright Chromium安装、PR前端启动、FFmpeg H.264 检查、登录页预检，均 SUCCESS。
- 已完成 E2E：
  - `authz-menu-tree-policy-single-load.spec.ts)：FAILURE；
  - `authz-menu-candidate-truncation.spec.ts)：FAILURE；
  - `authz-menu-unified-historical-permissions.spec.ts)：SUCCESS；
  - `video last-frame continuation E2E`：FAILURE。
- 后续步骤仍有运行/等待项，Job 尚未完成。
- 当前 GitHub 日志下载返回 `BlobNotFound`，无法取得断言细节和 Playwright trace；不能将视频续接失败归因于具体业务代码。

## 2. 已确认的 workflow/test inventory 不一致并修复

- 直接读取 #556 exact HEAD `07ba068d7c93e48710bb7a29b11dfba6ef241ee0` 的 `.github/workflows/frontend-ci.yml`，发现仍有步骤 `Run historical permission candidate truncation E2E` 调用 `e2e/authz-menu-candidate-truncation.spec.ts`。
- #556 已删除该测试文件，但未同步删除工作流步骤，形成明确的工作流与测试文件不一致。
- 同时 #556 分支尚未包含 #557 MenuPage 聚合读取修复；因此其 single-load E2E 失败不能作为 #557 修复的验收结果。
- 已在 #557 分支 `fix/menu-page-embed-policy-summary-20261217` 同步修复：
  - 修改 `.github/workflows/frontend-ci.yml`，移除已退役的历史候选截断 E2E 步骤，提交 `d6b6f5ba914f6c90af3501a1f170b3486cd20ff2`。
  - 删除旧测试文件 `e2e/authz-menu-candidate-truncation.spec.ts`，提交 `78e74487916c12f6a329ac447b28cfb261018260`。
- 保留 `authz-menu-unified-historical-permissions.spec.ts`，其步骤在 #556 当前 run 中 SUCCESS；保留严格的菜单 single-load 测试，不恢复旧历史孤儿权限列表。
- 已在 PR #557 评论记录变更，comment `7797279492`；在 Issue #544 记录步骤证据与边界，comment `7797282996`。
- 本轮查询尚未观察到新提交对应的 workflow run；不得宣称上述修复已通过 CI。

## 3. #557、#556 与后端 PostgreSQL 验收状态

- #557 原 run `49990856871` 的三个 Job `154094121511`、`154094121817`、`154094122123` 仍 QUEUED；这是旧 HEAD `7c78fe4ff44e211e13b52d6d8db1978be117953b` 的 run，不代表新提交验收。
- 新提交 `78e74487916c12f6a329ac447b28cfb261018260` 尚未在本轮查询中返回可确认的 PR workflow run。
- #556 基础三个 Job仍SUCCESS；认证 E2E 仍 IN_PROGRESS，AI Dev isolation E2E仍 QUEUED。
- 后端 main run `49990266200`：安全 smoke、unit tests SUCCESS；PostgreSQL integration Job `154091962683` IN_PROGRESS。
- PostgreSQL 集成步骤中，Mobile Refresh Token rotation Redis IT、AI Studio workflow persistence IT、ComfyUI runtime summary PostgreSQL IT 均 SUCCESS；AI Studio model resource estimate review IT 当前 IN_PROGRESS。此前 Flyway、租户角色隔离、RBAC菜单/数据适配器、Scoped授权策略、授权版本Outbox、Auth Redis多实例、Gateway JWT过滤器等集成步骤均 SUCCESS。
- 后端 Job 整体尚未完成，仍不能标记为 PASS。

## 4. 当前阻塞和下一步

1. 轮询 #557 最新提交对应的 workflow；旧 run 不可替代新 HEAD 验收。
2. 确认新的 #557 E2E 只执行当前统一工作台历史权限测试，不再调用已删除旧测试。
3. 以 #557 exact-head 运行菜单 single-load，确认聚合接口一次请求、旧接口零请求、大字符串 menuId、策略摘要展示。
4. 获取视频末帧续接失败的可读日志/trace后再归因；若 artifact storage quota 导致无法取证，优先恢复最小必要测试报告上传。
5. 轮询 #556 AI Dev isolation E2E 和后端 PostgreSQL integration，保留已成功步骤，不重复触发整个workflow。
6. 真实租户快照仍未取得，MenuPage 10项写操作menuId均未完成可信绑定；真实BUTTON挂载/孤儿反查继续 NOT_VERIFIED。

## 总体进度（第 26 轮）

- #556 基础检查3/3 SUCCESS；认证 E2E 中统一工作台懒加载 SUCCESS，菜单 single-load、旧候选截断、视频末帧续接步骤 FAILURE；Job仍运行，后两类失败缺少日志细节。
- #557 菜单聚合修复与旧E2E工作流同步删除已提交到分支，最新提交 `78e74487916c12f6a329ac447b28cfb261018260`；尚无可确认的新 exact-head workflow。
- 后端 main PostgreSQL 集成大量RBAC/Auth/AI Studio测试步骤 SUCCESS，当前仍运行 model resource estimate review 等步骤。
- 真实租户快照与10项页面操作的真实 MENU/BUTTON挂载仍 NOT_VERIFIED。
- 没有重跑已有队列；没有修改生产权限数据；PR #557 保持 Draft。


---

# 第 26 轮补充：前端 PR 合并状态与主线验收切换（2026-12-17）

## 合并状态校正（以 GitHub 最新 PR 元数据为准）

- PR #556 已合并，`merged_at=2026-12-17T06:18:57Z`。
- PR #557 已合并，`merged_at=2026-12-17T06:21:46Z`。
- 当前 main `MenuPage.tsx` blob `99860000c8c70acd1e1523aeac583b47830e4aa1` 与 #557 修复分支文件一致，聚合读取与策略摘要回挂实现已进入主线。
- 当前 main `.github/workflows/frontend-ci.yml` blob `da6ce06d3d9e9b3a25164872fd341b2c4a01a4a0` 已不包含旧历史权限候选截断 E2E 步骤；旧文件 `e2e/authz-menu-candidate-truncation.spec.ts` 在 main 不存在。
- main 仍保留 `authz-menu-unified-historical-permissions.spec.ts`，旧 PR run 中该测试步骤 SUCCESS。
- 第26轮中先前观察到 #557 分支上的 workflow-step/test deletion commits，后续核验发现这些变更已由当前 main 包含；以当前 main 文件内容为准，不再另建重复PR。尝试创建的临时分支 `fix/retire-obsolete-authz-candidate-e2e-20261217` 与 main 比较无差异（ahead 0 / behind 0），未创建PR。

## 合并后 main workflow

- 合并后 main push run `49991295033` 已建立。
- Admin page standard unit tests Job `154095332020`：QUEUED。
- Changed admin page standard Job `154095332379`：QUEUED。
- Typecheck and build Job `154095332504`：QUEUED。
- 三个Job尚未启动，不能标记为PASS；以合并后main workflow作为下一轮主线验收依据。
- #556旧PR run `49989556867` 的认证E2E Job `154092490650` 仍 IN_PROGRESS，AI Dev isolation Job `154092490790` QUEUED；旧run中的single-load/旧候选/视频末帧失败不替代合并后main验收结果。
- Issue #544 已补充本次状态校正与main workflow Job ID，评论 `7797308325`。

## 状态说明

- #556/#557 均已合并，先前将其描述为仍 open/Draft 的状态已过时，以上述 merged_at 为准。
- 菜单聚合读取、策略摘要展示、旧候选截断测试退役和工作流同步均已进入main代码。
- 真实租户快照、MenuPage 10项写操作的显式 menuId 绑定、真实 BUTTON 挂载与反向孤儿核验仍 NOT_VERIFIED。
- 后端 PostgreSQL integration run `49990266200` 仍 IN_PROGRESS；当前最后观察到 AI Studio model resource estimate review IT IN_PROGRESS。


## 第 26 轮末次轮询补充

- 前端 PR #556 merged_at `2026-12-17T06:18:57Z`；PR #557 merged_at `2026-12-17T06:21:46Z`。
- 合并后 main push workflow run `49991295033` 的三个Job `154095332020`、`154095332379`、`154095332504` 仍 QUEUED，未启动。
- 后端 main run `49990266200`：PostgreSQL integration Job `154091962683` 仍 IN_PROGRESS；步骤级最新统计为44个SUCCESS、`AI Dev patch approval and grant lifecycle PostgreSQL IT` IN_PROGRESS、12个PENDING。
- #556 旧认证 E2E Job `154092490650` 仍记录三项失败步骤（single-load、已退役旧候选截断、视频末帧续接），但合并后 main 已含 MenuPage 聚合修复和旧测试退役；该旧run不能代替新main验收。
- Issue #544 末次轮询评论 `7797318641`。
- 真实租户快照、MenuPage 10项写操作的显式menuId绑定、真实BUTTON挂载与反向孤儿核验继续 NOT_VERIFIED。


---

# 2026-12-17 权限治理继续推进（第 27 轮：Runner 排队与步骤级回归复核）

## 1. 合并后 main 验收排队

- 前端 main push workflow run：`49991295033`。
- Job `154095332020` Admin page standard unit tests：QUEUED。
- Job `154095332379` Changed admin page standard：QUEUED。
- Job `154095332504` Typecheck and build：QUEUED。
- 本轮再次轮询仍未启动，尚无步骤执行记录，不能标记为 PASS。

检查当前 main workflow 文件 `.github/workflows/frontend-ci.yml`（blob `da6ce06d3d9e9b3a25164872fd341b2c4a01a4a0`）发现 build、认证 E2E、AI Dev isolation E2E、管理页单测与 changed-admin 标准任务均使用同一自托管 Runner 标签 `[self-hosted, macOS, ARM64, onevue-mac]`。#556 旧认证 E2E Job 仍有执行中的步骤，且 AI Dev isolation Job 排队；与共享 Runner 忙碌/排队相符，但没有 runner 在线/忙碌指标，因此原因只标记 LIKELY，不声称已证实。

## 2. 后端 PostgreSQL 集成进展

- Workflow run `49990266200`，PostgreSQL integration Job `154091962683`：IN_PROGRESS。
- 本轮步骤统计：47 SUCCESS、0 FAILURE、`File object staging and cleanup IT` IN_PROGRESS、9 PENDING。
- 该Job未结束，不能将整体验收标记为 PASS。

## 3. #556 旧认证 E2E 后续失败步骤

- Job `154092490650`：累计13个步骤SUCCESS、5个步骤FAILURE、12个步骤PENDING。
- 失败步骤目前包括：
  - 菜单资源树 single-load E2E；
  - 已退役历史权限候选截断 E2E；
  - 视频末帧续接 E2E；
  - authenticated AI Studio and video E2E；
  - authenticated AI Configuration menu and page isolation E2E。
- `Run AI Studio historical workflow restore E2E` 当前 IN_PROGRESS。
- 旧 Job 日志仍无法下载，具体断言、测试计数与 trace 根因 NOT_VERIFIED。旧 PR run 不代替合并后 main 验收；不可凭步骤名推断失败原因。

## 4. 代码与流程边界

- #556/#557 已合并；main 已包含 MenuPage 聚合读取和策略摘要回挂。
- main workflow 已不再调用已退役的旧候选截断测试；统一工作台历史权限懒加载测试保留。
- 不重复启动新 workflow，避免在同一 onevue-mac Runner 上增加排队；继续轮询现有 main run。
- 不修改生产菜单、BUTTON、角色授权或数据权限记录。
- 真实租户可信快照、MenuPage 10项写操作的显式 menuId、MENU/BUTTON 双向生产核验仍 NOT_VERIFIED。

## 5. 记录

- Issue #544 新增第27轮排队和失败步骤说明：comment `7797344973`。
- 历史文件持续追加，不覆盖先前第24至26轮记录。


### 第27轮末次复核增量

- 后端 PostgreSQL integration Job `154091962683`：51 SUCCESS、0 FAILURE；`Publish per-suite test summaries` IN_PROGRESS，5 PENDING；Job仍未结束。
- 前端 main run `49991295033` 三个Job仍 QUEUED。
- #556旧认证 E2E Job `154092490650`：13 SUCCESS、5 FAILURE；`Run AI Studio historical workflow restore E2E` IN_PROGRESS，12 PENDING。日志详情仍 NOT_VERIFIED。
- Issue #544 末次评论：`7797353896`。


---

# 2026-12-17 权限治理继续推进（第 28 轮：后端 main 集成验收完整通过）

## 1. 后端 main workflow 最终状态

- Repository：`jake1012wj/onevue-webflux`
- main commit：`95714da0afdbdcaf0f33c74d2287435d1e693038`
- Workflow：`backend-ci`，run `49990266200`（push）。
- Alert adapter security smoke Job `154091962215`：SUCCESS。
- Unit tests Job `154091962672`：SUCCESS。
- PostgreSQL integration Job `154091962683`：SUCCESS。
- 三个 Job 全部 completed/conclusion success。

## 2. 原始日志测试计数

PostgreSQL 集成日志原文汇总：
- `TOTAL: tests=759 failures=0 errors=0 skipped=1`。
- AI Dev 专项汇总：`AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`。
- 其中 AI Dev 专项汇总独立记录，不与759重复相加。
- 唯一 skipped 1 来自 `AiDevPatchApprovalLifecyclePostgresIT`：tests=25、failures=0、errors=0、skipped=1。
- 权限与菜单相关测试均为0失败/0错误：
  - `OnevueMenuRepositoryPostgresIT`：15 tests；
  - `MenuPermissionMountServicePostgresIT`：23 tests；
  - `PermissionRepositoryUnmappedPagePostgresIT`：5 tests；
  - `AdminServiceRoleIsolationIT`：41 tests；
  - `MenuDataPolicyRepositoryPostgresIT`：3 tests。
- Scoped Authorization Policy、权限菜单同步适配器、角色作用域、数据库隔离门禁、授权版本 Outbox 等步骤均 SUCCESS。

## 3. Artifact 存储问题

- 原始 Job 日志明确记录：GitHub Actions artifact storage quota reached，`postgres-integration-diagnostics` 上传失败。
- 此上传失败没有改变 PostgreSQL integration Job 最终 conclusion SUCCESS。
- 本轮 artifacts 查询无可用 artifact；使用 Job 原始日志中的 XML summary 进行计数。
- 后续需治理 GitHub Actions artifact 保留/配额；不能将 artifact upload error 误报为测试失败，也不能声称 diagnostics artifact 已成功保存。

## 4. 前端 main 验收状态

- Frontend main push run `49991295033`：
  - Admin page standard unit tests Job `154095332020`：QUEUED；
  - Changed admin page standard Job `154095332379`：QUEUED；
  - Typecheck and build Job `154095332504`：QUEUED。
- 前端仍需等待主线验收，不以已通过的后端验收替代。

## 5. 权限治理剩余关键项

- 当前源码 fixture 的 MenuPage 10项写操作全部 `menuId:null`；测试明确要求不按 route/permissionCode 猜测。
- 尚无真实租户可信菜单快照，因此无法判断实际生产 MENU/BUTTON 挂载或孤儿情况。
- 下一步必须获取 snapshot API 返回的 tenantId、revision、tenantContextSource、exportedAt、raw nodes，并将 10项操作逐条绑定到可信 MENU id；无法证明者保持 REVIEW。
- 然后执行操作→直接子 BUTTON、BUTTON→源码/API操作双向审计；孤儿仅候选，不自动删除。
- 不修改生产权限数据。

## 6. Issue 与历史

- Issue #544 第28轮评论：`7797383628`。
- 本轮通过 backend-ci 原始日志核验了最终 SUCCESS、759/123 测试计数与 artifact quota 问题。


### 第28轮末次前端队列状态

- main push run `49991295033` 三个Job仍 QUEUED：`154095332020`、`154095332379`、`154095332504`，本轮没有新执行步骤。
- #556旧PR run `49989556867`：基础三项检查SUCCESS；认证AI Studio/video Job `154092490650`仍IN_PROGRESS；AI Dev isolation Job `154092490790`仍QUEUED，尚无执行步骤；旧run artifacts为空。
- 旧PR run不替代合并后main验收；不重复触发workflow。
- Issue #544 末次评论：`7797391983`。


---

# 第29轮：MenuPage 操作→权限→API 调用链追踪

## 1. 源码调用链证据

- 表单保存：`MenuPage.tsx` 将 `onSave` 传给 `useCrudForm`；`useCrudForm.ts` 的 `submit()` 执行 `options.onSave(values, editing)`；MenuPage 的 `onSave` 调用 `saveMenu(...)`；`src/api/admin.ts:1089-1090` 最终执行 `POST /system/menu/save`。
- 行启停：`toggleStatus(row)` 检查 `system:menu:edit` 后调用 `saveMenu`。
- 排序保存：`saveSort()` 检查 `system:menu:edit` 后对变更行循环调用 `saveMenu`。
- 行删除：`handleDelete(row)` 检查 `system:menu:delete` 后调用 `deleteMenu`；`src/api/admin.ts:1099` 对应 `DELETE /system/menu/{id}`。
- 工具栏新增：MenuPage 传入 `canCreate={has('system:menu:edit')}` 与 `onCreate={() => openCreate()}`；`AdminTableToolbar.tsx` 仅在 `canCreate && onCreate` 时渲染新增按钮，并将回调转给 `I18nButton`。此按钮是新增工作流入口，真正写入发生于表单提交。

## 2. 扫描器待补能力

- 当前 AST 扫描器对 `menuCrud.submit` 这种 hook 返回对象属性的回调追踪不足；需增加 `MenuPage -> useCrudForm options.onSave -> saveMenu -> /system/menu/save` 的自动化测试和通用/明确的跨 hook callback 关联能力。
- `menu.toolbar-create` 的权限保护位于组件 prop `canCreate`，需要组件实现中条件渲染与回调转发证据；不能只依赖页面 JSX 祖先 `Can`。
- 已有扫描器函数具备 component-prop guard contract 追踪能力，但需要确认真实 inventory 输出完整记录了本页候选与 API endpoint。
- route `menus`、权限码 `system:menu:edit/delete` 均不能代替可信 DB menuId。

## 3. 权限治理结论

- 已从源码确认表单保存、行启停、排序保存、行删除四条真实写入路径；创建/编辑/新增按钮节点属于工作流入口，仍需纳入菜单按钮资源核对。
- 10项 MENU_BUTTON fixture 的 `menuId` 仍全部 null；维持 REVIEW / NOT_VERIFIED，不伪造挂载。
- main frontend run `49991295033` 三个 Job仍 QUEUED；旧 #556 E2E继续运行并有多个失败，不能替代 main 验收。
- 本轮没有生产权限写入，没有重复触发 CI。

## 4. 记录

- Issue #544 第29轮评论：`7797454227`。
- 源码依据：`MenuPage.tsx`、`src/pages/admin/components/useCrudForm.ts`、`src/pages/admin/components/AdminTableToolbar.tsx`、`src/api/admin.ts`。


### 第29轮补充：CI 队列与制品配额

- Frontend main run `49991295033` 三个 Job `154095332020`、`154095332379`、`154095332504` 仍 QUEUED，无新步骤执行。
- #556旧PR认证 E2E `154092490650`仍IN_PROGRESS，AI Dev isolation `154092490790`仍QUEUED；旧run不能替代main验收。
- Backend workflow `.github/workflows/backend-ci.yml` 已设置成功Job artifact保留2天、失败Job保留7天；本轮不重复缩短 retention。Artifact quota已满需要进一步清理历史占用或核对组织级配额。
- 当前可用GitHub工具未提供删除artifact或runner状态查询能力；不声称已清理，也不把Runner忙碌写成已证实原因。
- Issue #544 补充评论：`7797460252`。


---

# 第30轮：菜单操作扫描器能力复核与前端队列再次核验

## 1. 修正上一轮扫描器缺口判断

本轮直接核对 main 当前源码及自动化测试后，修正第29轮“hook callback 追踪能力不足”的概括性判断：

- `tools/authz-frontend-source-inventory.mjs` 已实现 `collectHookSubmitEvidence()`：识别 `hookVariable.submit()`，定位 `useCrudForm({...})`，解析对象字面量 `onSave` 回调，追踪回调内导入 API 函数，并调用 `verifyCrudHookSubmitDelegation()` 核对 hook 实现是否执行 `options.onSave(...)`。
- `tools/authz-frontend-source-inventory.test.mjs` 已有真实 MenuPage 自动化测试，断言 `menuCrud.submit`、`useCrudForm.onSave`、`saveMenu` 及 endpoint evidence，并核对局部权限守卫 `system:menu:edit`。
- `src/pages/admin/components/useCrudForm.ts` 当前实现确认：默认提交路径执行 `options.onSave(values, editing)`；存在 actions 时则转交 `runAction()`，该分支需分别按 action.onSubmit / options.onSave 分析。
- 因此，“MenuPage 的 useCrudForm submit 完全未被扫描”不成立；现有 scanner 已覆盖该具体调用链。仍需补足的是对 `options.actions` 分支、非对象字面量/间接引用回调、跨模块动态导入等复杂情况的边界测试，不能把现有静态证据泛化为完整调用图。

## 2. 工具栏新增按钮的组件契约复核

- `MenuPage.tsx` 将 `canCreate={has('system:menu:edit')}` 和 `onCreate={() => openCreate()}` 传入 AdminTableToolbar。
- `src/pages/admin/components/AdminTableToolbar.tsx` 明确通过 `onCreate && canCreate` 条件决定是否渲染 create I18nButton，并将 `onCreate` 传入按钮 click handler。
- `openCreate()` 只负责进入表单工作流；真实写入仍由表单提交链调用 `saveMenu`。因此新增入口和表单提交是两个不同阶段，必须分别记录，不能将 openCreate 误判为写 API。
- 组件守卫源码和扫描器的组件属性契约测试均存在；但这只证明静态 UI 守卫与回调转发，不证明后端 endpoint 鉴权或数据库 BUTTON 挂载。

## 3. 当前证据边界

- 当前菜单扫描/对账工具仍只接受显式 menuId、可信 tenantId、revision 与精确 route/file/line/control/event 绑定；没有真实租户快照及绑定清单时，禁止推断 MENU/BUTTON 归属。
- MenuPage 的10项写操作 fixture menuId 仍全部为 null；生产菜单挂载状态和孤儿反向核验继续 NOT_VERIFIED。
- 未对生产权限目录执行写入；未自动创建、移动或删除 BUTTON。

## 4. CI 状态（本轮再次核验）

- Frontend main run `49991295033`：Job `154095332020`、`154095332379`、`154095332504` 仍全部 QUEUED，无执行步骤；不得标记 PASS。
- 旧 #556 run `49989556867`：基础单测 `154089633603`、changed-admin `154089633921`、typecheck/build `154089634122` 为 SUCCESS；认证 E2E `154092490650` 仍 IN_PROGRESS，已执行的若干 E2E 步骤存在 FAILURE；AI Dev isolation `154092490790` 仍 QUEUED。
- 旧认证 E2E Job 日志接口本轮返回 BlobNotFound，无法读取失败断言详情；保留 FAILURE 状态，不臆测根因。
- 不重复触发 workflow，不把旧 PR 结果替代合并后 main 验收。

## 5. 本轮结论与后续

- 已更正扫描器能力判断：基础 useCrudForm submit → onSave → imported API 追踪及真实 MenuPage 测试已经存在。
- 后续应围绕 action-specific submit、间接 callback 引用和组件属性守卫的负向/边界场景补测；真实租户快照与精确 menuId 仍是生产双向对账的前置条件。
- 后端 main 权限/集成验收此前已 SUCCESS；前端 main 仍 QUEUED。整体验收状态按模块分别记录，不合并推断。


---

# 第31轮：区分 useCrudForm.submit 与 runAction 的权限证据

## 1. 发现并修正误判风险

- 当前扫描器 `collectHookSubmitEvidence()` 同时收集 hook 的 `submit()` 与 `runAction()`，此前对两者都进入 `options.onSave` 静态委托核验，可能把配置动作分派误报为直接 onSave 调用。
- `useCrudForm.ts` 的真实逻辑是：`submit()` 在存在 actions 时选择 submit/primary/首个 action 并调用 `runAction(key)`；`runAction()` 再选择 `action.onSubmit` 或 fallback `options.onSave`。仅凭 `runAction(key)` 不能确定实际执行的回调和 endpoint。
- 新增分支：`HOOK_RUN_ACTION_CONFIGURED_ACTION_DISPATCH_REVIEW`，不为 runAction 直接生成 endpointEvidence；要求后续解析 action 配置及其回调后再提升证据等级。
- 新增负向自动化测试：`runAction 配置动作分派不得误报为直接 onSave/API 调用`，断言 runAction 保持 REVIEW、endpointEvidence 为空。
- 原有真实 MenuPage `menuCrud.submit → onSave → saveMenu` 正向测试不变，保留已验证的静态证据链。

## 2. 代码分支与差异

- Repo：`jake1012wj/onevue-admin`
- Base commit：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- Branch：`fix/authz-run-action-evidence-review-20261217`
- 最新 commit：`dd1c06393989046a3e24ab4187cc43f5283179ed`
- 文件：`tools/authz-frontend-source-inventory.mjs`（+9）
- 文件：`tools/authz-frontend-source-inventory.test.mjs`（+15）
- Compare：ahead 2 commits，仅上述2个文件变更。
- 本轮通过 GitHub Contents API 更新源码与测试并复核分支文件/compare；未在本地执行 Node 测试，状态 `NOT_RUN`。未创建 PR，避免在主线三个 Job 仍排队时额外触发重复 CI。

## 3. 主线验收状态

- Frontend main run `49991295033`：Jobs `154095332020`、`154095332379`、`154095332504` 仍 QUEUED，无新的步骤执行；不得记为 PASS。
- 后端 main 权限/集成验收此前已 SUCCESS（run `49990266200`；PostgreSQL integration 759 tests、0 failures、0 errors、1 skipped）。
- 生产租户快照仍未取得；10项 MenuPage 写操作 fixture 的 menuId 仍未由可信 DB 证据填充。生产 MENU/BUTTON 双向挂载核验维持 `NOT_VERIFIED`。

## 4. 安全边界与后续

- 本轮只修正扫描器证据分级与增加负向测试，没有写入生产权限数据。
- 下一步待主线 CI 队列释放后，执行该分支测试并创建 Draft PR；进一步实现 action key → options.actions 配置 → action.onSubmit/fallback onSave 的静态关联。
- 仍需取得真实租户 snapshot，逐项确认 MENU 父节点和 BUTTON 直接子节点关系；route、permissionCode、按钮名称均不能代替 menuId。


---

# 第32轮：runAction 动作配置候选解析与动态 key 防误判

## 1. 本轮代码推进

在 `fix/authz-run-action-evidence-review-20261217` 分支继续增强扫描器，对 `useCrudForm.runAction(key)` 增加配置候选解析：

- 从 `useCrudForm({...})` options 对象读取静态 `actions: []`。
- 当调用参数为字符串字面量时，按 action `key` 精确匹配配置对象。
- 若命中 action 且有 inline `onSubmit`，记录 `ACTION_ONSUBMIT` 回调候选及其导入 API endpoint 候选。
- 若命中 action 且未配置 `onSubmit`，才识别 `options.onSave` fallback 候选。
- 若 action key 动态、actions 不是静态数组、action 未匹配或 callback 非 inline，保持 `HOOK_RUN_ACTION_CONFIGURED_ACTION_DISPATCH_REVIEW`，不输出已验证 endpoint evidence。
- 即使静态 callback 中发现 API 导入，也只写入 `actionConfigEvidence.endpointCandidates`，不写入 `endpointEvidence`；仍须核验 Hook 的真实分派逻辑及运行时选中的 action 后才能升级为已验证调用链。

## 2. 自动化测试覆盖

新增/保留以下测试：
- runAction 未解析配置时保持 REVIEW，endpointEvidence 为空。
- 静态 action key 命中 `onSubmit` 时识别回调与 endpoint candidate，但不提升为已验证。
- 静态 action key 命中无 `onSubmit` 的动作时识别 `options.onSave` fallback candidate，但不提升为已验证。
- 动态 action key 不得假定匹配某个 action，也不得假定 fallback 到 `onSave`。
- 原有 MenuPage `submit → onSave → saveMenu` 正向证据测试继续保留。

## 3. 分支与变更范围

- Repo：`jake1012wj/onevue-admin`
- Branch：`fix/authz-run-action-evidence-review-20261217`
- Base：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- 最新 commit：`9a5f8ee01489e3c9b5f59fd55585684a2d67050d`
- Compare：ahead 9 commits，仅 2 个文件修改：
  - `tools/authz-frontend-source-inventory.mjs`：+62/-1
  - `tools/authz-frontend-source-inventory.test.mjs`：+69
- 分支文件已通过 GitHub 源码读取和 compare 复核；本轮未在本地运行 Node 测试，状态仍为 `NOT_RUN`。未创建 PR，避免在 main CI 三个 Job 仍排队时额外触发 runner 工作。

## 4. 验收状态

- Frontend main run `49991295033`：`154095332020`、`154095332379`、`154095332504` 仍 QUEUED。
- 后端 main run `49990266200` 的 PostgreSQL integration 759 tests、0 failures、0 errors、1 skipped，此为此前已完成的验收证据。
- 生产租户快照仍不可用；MenuPage 10 项写操作的可信 menuId 未取得；生产 MENU/BUTTON 双向挂载仍 `NOT_VERIFIED`。
- 本轮没有对生产权限数据执行任何写入。

## 5. 下一步

- 在可用本地 runner/CI 释放后，执行 `node --test tools/authz-frontend-source-inventory.test.mjs` 及相关 scanner tests。
- 增加间接 callback（变量引用、工厂函数、跨模块 action 配置）场景，明确记录 REVIEW，不扩大静态扫描器的确定性边界。
- 取得真实租户 snapshot，按显式 menuId 和直接 parentId 做 MENU→BUTTON / BUTTON→页面操作双向核对。


---

# 第33轮：核验 useCrudForm 的真实 runAction 分派实现

## 1. 本轮继续推进

在第32轮动作配置解析基础上，补齐 Hook 实现本身的静态核验。新增 `verifyCrudHookRunActionDelegation()`：

- 从页面对 `useCrudForm` 的相对导入定位 Hook 源文件。
- 定位 Hook 中 `runAction` 的 `useCallback` 实现。
- 分别检查 `options.actions.find(...)` 动作查找、`action.onSubmit(...)` 自定义动作分支和 `options.onSave(...)` fallback 分支。
- 三项均有静态证据时记录 `CRUD_HOOK_RUN_ACTION_DISPATCH_STATIC_VERIFIED`；否则明确记录 REVIEW。
- 将 Hook 分派证据与页面 action 配置证据分别保留，不将 endpoint candidate 升级为已验证 endpoint。

## 2. 新增测试

- 静态 action key 命中 onSubmit：核验 Hook 三段分派逻辑。
- 静态 action key 命中 onSave fallback：核验 Hook 分派逻辑。
- 动态 action key：不得推断具体配置动作。
- 未匹配的静态 action key：不得套用 onSave fallback。
- 保留未知配置、原 MenuPage submit 正向调用链和 endpoint candidate 不升级等断言。

## 3. 分支状态

- Repo：`jake1012wj/onevue-admin`
- Branch：`fix/authz-run-action-evidence-review-20261217`
- Base：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- 最新 commit：`df2d1cc438c1c6ac2d04ce3940b51e1ae39a0bc2`
- Compare ahead：11 commits
- 仅 2 个文件修改：
  - `tools/authz-frontend-source-inventory.mjs`：+132/-1
  - `tools/authz-frontend-source-inventory.test.mjs`：+91
- 当前 blob：
  - scanner `0ea73a491d12234fbc7d61bba5841176f229a848`
  - tests `980623073b281feefd2511b38fffe85f1d9ba6fc`
- GitHub 源文件和 compare 已复核；没有本地 Node 执行证据，测试状态仍为 `NOT_RUN`。

## 4. 验收和风险

- Frontend main run `49991295033` 三个 Job `154095332020`、`154095332379`、`154095332504` 仍 QUEUED；未重复触发 CI。
- 未创建 PR，避免在主线队列未释放时增加额外 runner 负载。
- 生产租户快照和可信 menuId 仍未取得；MENU/BUTTON 生产双向挂载保持 `NOT_VERIFIED`。
- 未对生产权限数据执行写入。

## 5. 下一步

- runner 可用后运行 `node --test tools/authz-frontend-source-inventory.test.mjs`，并执行相关 inventory/reconciliation tests。
- 将 scanner 的 Hook 静态分派核验扩展到变量引用、间接 callback 和跨模块 actions 配置；不支持的形态保持 REVIEW。
- 继续争取真实租户 snapshot，依据精确 menuId、parentId 和权限码证据完成双向核对。


---

# 第34轮：扩展 runAction 的 const 别名解析并复核主线验收队列

## 1. 本轮代码推进

在 `fix/authz-run-action-evidence-review-20261217` 继续增强 scanner：

- 新增 `createConstAliasResolver()`，只解析当前源码文件中的 `const` 声明，设置最大递归深度并防止循环引用。
- `runAction(key)` 支持解析 const 字符串别名。
- 支持 `actions` 数组通过 const 变量引用。
- 支持数组中的 action 对象通过 const 变量引用。
- 支持 action 对象的 `key` 字段通过 const 字符串别名引用。
- 支持 `action.onSubmit` / `options.onSave` 回调通过 const 函数变量引用。
- 非 const、动态表达式、未解析标识符仍不推断，保持 REVIEW。
- 保留 Hook 实际分派静态核验：actions 查找、action.onSubmit 调用、options.onSave fallback 三项分别取证。

## 2. 测试覆盖

新增测试覆盖 const action key、actions 数组、action 对象和 callback 别名同时存在的调用；保留静态 onSubmit、onSave fallback、动态 key、未知静态 key 等场景。源码和测试文件均已通过 GitHub Contents 读取复核，但没有本地执行结果，测试仍为 `NOT_RUN`。

## 3. 分支证据

- Repo：`jake1012wj/onevue-admin`
- Branch：`fix/authz-run-action-evidence-review-20261217`
- Base：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- 最新 commit：`4961a96e6d2c4a950480d8a5d75458bc5dffc761`
- Compare ahead：14 commits
- 仅 2 个文件修改：
  - scanner：+157/-1
  - tests：+111
- scanner blob：`7a6383f8283377e7d490d90b9e3d8b4e36e6360c`
- test blob：`fc27f2a508c004344d4094d39ba3f9db96aac2c8`

## 4. 前端主线验收进展

Frontend main run `49991295033` 状态发生变化：
- `154095332020` Admin page standard unit tests：IN_PROGRESS；最近步骤仅 `Set up job` IN_PROGRESS，尚无测试执行证据。
- `154095332379` Changed admin page standard：QUEUED。
- `154095332504` Typecheck and build：QUEUED。
- 当前 job logs 返回 BlobNotFound，不能据此判断测试通过或失败。
- 不重复触发 workflow；等待现有 Job 运行并继续轮询。

## 5. 权限真实数据状态

真实租户 snapshot / 可信 menuId 仍未取得；生产 MENU/BUTTON 双向挂载仍为 `NOT_VERIFIED`。本轮没有对生产权限数据执行写入。

## 6. 下一步

- 继续跟踪现有 frontend main Job，取得真实 steps/logs 和最终 conclusion。
- 在可执行 runner 环境运行 scanner tests；不得以源码存在或 GitHub 文件读取成功代替测试通过。
- 继续扩展间接回调与跨模块 action 配置；所有动态无法解析的路径保留 REVIEW。
- 继续争取真实租户快照，按显式 menuId、parentId、精确 permission 和页面操作证据双向核对。


---

# 第35轮：const 别名作用域歧义保护与主线测试步骤追踪

## 1. 本轮扫描器继续增强

在第34轮基础上增加 const 别名冲突保护：

- 同一源码文件中发现同名 const 声明时，将该标识符加入歧义集合，不再任意选取其中一个 initializer。
- 只有唯一、可解析且递归深度受限的 const 别名才参与 action key / actions 数组 / action 对象 / callback 解析。
- 同名标识符可能来自不同词法作用域时宁可 REVIEW，也不猜测闭包实际引用。
- 新增测试：顶层和函数内部同名 const action key 冲突时，actionKey 保持 null、actionMatched false、callbackKind NOT_RESOLVED。

## 2. 最新分支证据

- Repo：`jake1012wj/onevue-admin`
- Branch：`fix/authz-run-action-evidence-review-20261217`
- Base：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- 最新 commit：`5337cc846f67c44549f7ca192e974b56a52f4a95`
- Compare ahead：16 commits
- 仅 2 个文件变更：
  - scanner：+161/-1
  - tests：+130
- scanner blob：`12cedd3b0eb745205c941e28ea729f8548811999`
- test blob：`d5898d26ea7fa652de7fb178ba3be7df57235186`
- GitHub 源码及 compare 已复核；本地 Node 测试仍 NOT_RUN。

## 3. 主线验收步骤有实际推进

Frontend main run `49991295033`：
- Admin page standard unit tests Job `154095332020`：IN_PROGRESS。
- 最近步骤：Set up job SUCCESS；Checkout IN_PROGRESS；setup-node、TypeScript parser 安装、guard syntax、guard unit tests 等仍 PENDING。
- Changed admin page standard Job `154095332379`：QUEUED。
- Typecheck and build Job `154095332504`：QUEUED。
- 尚无测试步骤执行结果，不标记 PASS；不重复触发 workflow。

## 4. 权限数据核验

真实租户 snapshot / 可信 menuId 仍未取得，生产 MENU/BUTTON 双向挂载 NOT_VERIFIED。本轮无生产权限写入。

## 5. 下一步

- 继续观察现有 Job，特别是 `Validate guard syntax` 和 `Run guard unit tests` 的真实执行结果。
- 如 main Job 通过，再评估是否让独立分支进入 Draft PR 验收；如仍排队，不重复占用 runner。
- 继续支持更复杂的跨模块 actions 变量引用，但作用域/动态表达式不能静态证明时必须 REVIEW。


---

# 第36轮：前端主线权限/管理端单测实际通过，并发现框架门禁遗留项

## 1. 主线 Job 实际验收结果

Frontend workflow run `49991295033`，Job `154095332020`（Admin page standard unit tests）已 completed / SUCCESS。读取原始日志确认：

- Commit：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- Node：v22.23.5；npm：10.9.9
- `node --check tools/check-admin-page-standard.mjs`：通过。
- `npm run test:unit:admin-page-standard`：退出码 0。
- TAP：`tests=131`、`pass=131`、`fail=0`、`cancelled=0`、`skipped=0`、`todo=0`。
- 权限扫描相关测试在该套件中实际执行并通过，包括页面/路由映射、JSX 控件逐个权限证据、API wrapper 追踪、MenuPage 操作与 API 证据、菜单数据策略摘要等。

重要区分：同一 Job 随后运行 `node tools/check-admin-page-standard.mjs --all`，日志列出多个页面未采用 AdminListPage 标准入口，并返回 exit code 1；该迁移盘点步骤被 workflow 作为非阻断报告步骤处理，Job 最终仍为 SUCCESS。不能把这条框架门禁报告写成通过。

盘点输出：候选页面 92、识别列表页 63、标准入口 10、特殊例外 8；日志列出了仍需整改/解释的页面（包括 AI、BPM、基础资料、用户管理等页面）。该项应作为独立框架治理待办，逐页区分应迁移与确属特殊页，不宜机械批量改造。

## 2. 其他主线 Job

- `154095332379` Changed admin page standard：仍 QUEUED。
- `154095332504` Typecheck and build：仍 QUEUED。
- 不重复触发 workflow。

## 3. 本轮代码分支

独立分支 `fix/authz-run-action-evidence-review-20261217` 当前最新仍为 `5337cc846f67c44549f7ca192e974b56a52f4a95`，相对基线 ahead 16，仅 scanner/test 两文件。该分支新增 const alias 与作用域歧义测试没有被本次 main Job 执行；分支专属测试仍 `NOT_RUN`。

## 4. 权限真实数据状态

真实租户 snapshot / 可信 menuId 仍未取得；生产 MENU/BUTTON 双向挂载保持 `NOT_VERIFIED`。本轮没有生产权限数据写入。

## 5. 下一步

- 继续追踪两个 queued Job。
- 单独梳理 AdminListPage 门禁失败的 45 个列表页与 8 个例外的真实差异，区分权限治理相关页面与通用框架迁移，不做盲目全量替换。
- 在不增加无谓 runner 负载的前提下，为独立分支新增测试安排验收；测试未执行前保持 NOT_RUN。
- 继续争取真实租户 snapshot，完成页面操作到 MENU/BUTTON 的双向证据核验。


---

# 第37轮：主线管理端三项验收通过，认证 E2E 暴露视频续帧失败

## 1. 前端主线 workflow

Run `49991295033` 最新 Job 状态：

- `154095332020` Admin page standard unit tests：SUCCESS
- `154095332379` Changed admin page standard：SUCCESS
- `154095332504` Typecheck and build：SUCCESS

其中 Changed admin page standard Job 的步骤全部 SUCCESS，包括 Install TypeScript parser dependency、Enforce changed admin page standard。管理端单测原始日志已在第36轮记录：131/131 pass、0 fail。Typecheck/build Job 最终 SUCCESS。

## 2. 认证 E2E 进度与失败

- `154111781067` Authenticated AI Studio and video E2E：IN_PROGRESS
- `154111781276` Authenticated AI Development Workbench isolation E2E：QUEUED

读取 Job steps 确认：
- Load local runner E2E configuration：SUCCESS
- Verify E2E proxy configuration：SUCCESS
- Verify authenticated E2E credentials：SUCCESS
- Install dependencies / Playwright Chromium：SUCCESS
- Start PR frontend against integrated backend：SUCCESS
- Preflight login page：SUCCESS
- Run menu resource tree single-load E2E：SUCCESS
- Run menu unified workspace historical permission lazy-load E2E：SUCCESS
- Run AI Chat per-conversation model picker E2E：SUCCESS
- Run AI Provider model catalog configuration E2E：SUCCESS
- **Run video last-frame continuation E2E：FAILURE**
- Run authenticated AI Studio and video E2E：IN_PROGRESS；其后 AI Configuration isolation、AI Studio restore、T2I/I2I、image editor、Wan、video refresh/retry 等步骤尚 pending。

尝试读取完整 Job logs 返回 BlobNotFound / HTTP 404，失败断言细节不可用。因此该失败原因保持 `NOT_VERIFIED`，不猜测是视频后端、续帧参数或前端状态问题。需要获取 runner 新日志或可复现记录后再定位。

## 3. Scanner 分支审查

分支 `fix/authz-run-action-evidence-review-20261217` 最新 SHA `5337cc846f67c44549f7ca192e974b56a52f4a95`，与基线比较 ahead 16 / behind 0，只有：
- `tools/authz-frontend-source-inventory.mjs`
- `tools/authz-frontend-source-inventory.test.mjs`

该分支相对 main 增加了 useCrudForm 的真实 runAction 实现委派核验（定位 hook import、解析 hook 文件、检查 actions.find / action.onSubmit / options.onSave）、const action key/action array/action object/callback alias 解析及同名 const 歧义测试。主线当前尚未包含这部分变更。分支测试仍未执行，保持 `NOT_RUN`；不把源码静态复核写成测试通过。

考虑到认证 E2E 当前正在占用/排队专用 runner，本轮不创建 PR 触发额外工作流，避免增加并发负载。待当前队列释放后，再安排分支验收。

## 4. 权限治理状态

菜单资源树单次加载与统一工作台历史权限懒加载 E2E 在本次 run 中均 SUCCESS；但真实租户 snapshot / menuId 尚未取得，生产 MENU/BUTTON 双向挂载继续 `NOT_VERIFIED`。本轮无生产权限写入。

## 5. 下一步

1. 追踪视频续帧 E2E 的失败详情，取得可读日志或稳定复现，不以 BlobNotFound 作为根因。
2. 等待剩余认证 E2E 完成，避免重复触发 runner。
3. 在 runner 资源允许时，对 scanner 分支执行 `npm run test:unit:authz-source` 和完整 admin page standard 套件，再决定 Draft PR。
4. 继续获取可信租户快照，做真实 MENU/BUTTON 双向核验。


---

# 第38轮：主线基础验收通过、认证 E2E 暴露失败，并确认管理端门禁误分类

## 1. 前端主线验收

Frontend workflow run `49991295033` 最新状态：
- `154095332020` Admin page standard unit tests：SUCCESS。
- `154095332379` Changed admin page standard：SUCCESS。
- `154095332504` Typecheck and build：SUCCESS。
- `154111781067` Authenticated AI Studio and video E2E：IN_PROGRESS。
- `154111781276` Authenticated AI Development Workbench isolation E2E：QUEUED。

认证 E2E 已通过：
- 本地 runner 配置、代理配置、认证凭据校验；
- 安装依赖和 Playwright Chromium；
- 启动 PR 前端并完成登录页预检；
- 菜单资源树单次加载；
- 菜单统一工作台历史权限懒加载；
- AI Chat 会话模型选择器；
- AI Provider 模型目录配置。

认证 E2E 已失败：
- `Run video last-frame continuation E2E`；
- `Run authenticated AI Studio and video E2E`；
- `Run authenticated AI Configuration menu and page isolation E2E`；
- `Run AI Studio historical workflow restore E2E`。

`Run authenticated quick T2I and I2I sampler E2E` 当前 IN_PROGRESS；后续图像编辑器、Wan、视频刷新恢复、失败重试等步骤尚未执行。尝试读取 Job `154111781067` 日志仍返回 BlobNotFound / HTTP 404，具体失败断言和根因 NOT_VERIFIED。没有重跑 workflow，也没有把失败项标记为通过。

## 2. 管理端 AdminListPage 全量门禁误分类根因

读取 main 的 `tools/check-admin-page-standard.mjs`，blob SHA：
`980929d102c8baf28ba6aaa66d2be64b16012ede`。

源码确认：当前 `inspectPage()` 只要页面任意位置出现 `Table`、`AdminTable`、`AdminPagedTable`、`AdminDataView` 或 `AdminListPage` 就设置 `hasListComponent`；随后把页面按标准 CRUD 列表页强制检查。这没有区分独立路由列表、Modal/Drawer 内嵌表格、复合监控页、详情子表。

已读取 main 源码核验的实例：
- `BpmTraceModal.tsx`：Ant Design Table 位于 BPM 流程追踪 Modal 内。
- `AiStudioExecutionBatchesPanel.tsx`：表格位于批次管理 Modal/详情 Drawer 内，且存在展开子表。
- `McpToolGrantPanel.tsx`：表格位于 MCP 工具授权 Modal 内。
- `AiStudioExecutionsPage.tsx`：主执行列表与多个详情/资产/执行记录子表并存，不能把每个表格都当独立列表。
- `DataMonitorPage.tsx`：多 Tab 复合监控页包含多个数据表。
- `UserPage.tsx`、`AreaPage.tsx`：有独立 CRUD 列表及编辑表单，是明确的标准迁移候选示例。

因此，上一轮盘点中的“45 个列表页未采用标准入口”不能直接视为 45 个真实 CRUD 迁移任务。需要先增加页面类型分类和证据输出，再按真实 CRUD 列表逐项迁移；不得用批量例外注释掩盖问题。

## 3. Scanner 独立分支

`fix/authz-run-action-evidence-review-20261217`：
- HEAD `5337cc846f67c44549f7ca192e974b56a52f4a95`；
- 相对基线 ahead 16 / behind 0；
- 仅变更 scanner 和测试两文件；
- scanner blob `12cedd3b0eb745205c941e28ea729f8548811999`；
- tests blob `d5898d26ea7fa652de7fb178ba3be7df57235186`。

本轮重新复核了 runAction 静态分派实现及测试覆盖；分支测试仍未实际执行，状态 NOT_RUN。认证 E2E 仍占用/排队，不创建新 PR 以免叠加 runner 负载。

## 4. 真实权限数据

真实租户 snapshot 和可信 menuId 仍未取得；生产 MENU/BUTTON 双向挂载 NOT_VERIFIED。本轮无生产权限数据写入。

## 5. 下一步

1. 等待现有认证 E2E 收尾，获取可读失败证据后再定位视频续帧、AI Studio、AI 配置隔离和历史恢复问题。
2. 修正 AdminListPage 门禁的页面类型分类：区分独立 CRUD 列表、复合业务页、Modal/Drawer 内嵌表格、详情/监控子表；先输出带文件/行号/结构证据的清单。
3. 对明确 CRUD 页面逐项核对标准入口、分页、rowKey、bigint 主键和按钮权限；不对弹窗/子表机械迁移。
4. 在 runner 释放后执行 scanner 分支测试，再决定 Draft PR。
5. 继续获取真实租户菜单快照，完成页面操作→MENU/BUTTON 与 MENU/BUTTON→页面操作/API 双向核验。


---

# 第39轮：认证 E2E 继续推进并新增多项失败，失败根因仍待日志证据

## 1. 前端主线与认证 E2E 最新状态

Frontend main workflow run `49991295033`：

- `154095332020` Admin page standard unit tests：SUCCESS。
- `154095332379` Changed admin page standard：SUCCESS。
- `154095332504` Typecheck and build：SUCCESS。
- `154111781067` Authenticated AI Studio and video E2E：仍 IN_PROGRESS。
- `154111781276` Authenticated AI Development Workbench isolation E2E：仍 QUEUED。

重新读取 Job `154111781067` steps，确认新增进展：

- 菜单资源树单次加载、菜单统一工作台历史权限懒加载、AI Chat 会话模型选择器、AI Provider 模型目录配置：SUCCESS。
- Video last-frame continuation：FAILURE。
- Authenticated AI Studio and video：FAILURE。
- Authenticated AI Configuration menu/page isolation：FAILURE。
- AI Studio historical workflow restore：FAILURE。
- Quick T2I/I2I sampler：当前 IN_PROGRESS。
- Image editor、Wan scheduler、video refresh recovery、RUNNING 状态失败片段 retry 等后续步骤仍 PENDING。

再次读取 Job logs 返回 GitHub 日志存储 BlobNotFound / HTTP 404，不能取得断言输出、trace 或服务日志。以上失败原因均保持 NOT_VERIFIED，不将相关 E2E 结果概括为通过，也不臆测根因。没有重新触发 workflow。

## 2. Scanner 分支复核

分支 `fix/authz-run-action-evidence-review-20261217` 与 main 比较：

- main/base：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- 分支 HEAD：`5337cc846f67c44549f7ca192e974b56a52f4a95`
- ahead 16 / behind 0。
- 仅修改 `tools/authz-frontend-source-inventory.mjs` 与对应测试文件，分别 +161/-1、+130。

该分支新增 useCrudForm.runAction 静态分派证据、actions key/callback 别名解析和同名 const 歧义保护。源码及 compare 已复核，但本地测试没有执行证据，仍为 NOT_RUN；由于认证 E2E runner 仍 IN_PROGRESS/QUEUED，本轮没有新建 PR 或触发额外 CI。

## 3. 权限真实数据与生产写入

真实租户菜单 snapshot、可信 menuId 仍未取得。生产 MENU/BUTTON 双向挂载与孤儿反向核验保持 NOT_VERIFIED。本轮未对生产权限数据执行任何写入。

## 4. 下一步

1. 等待当前认证 E2E job 收尾；优先取得可读日志、Playwright trace 或失败报告，再按断言定位各失败项。
2. 认证 runner 未释放前不叠加 scanner PR CI；runner 可用后执行 scanner 专项测试和 admin page standard 测试。
3. 继续完善 AdminListPage 页面类型识别，按独立 CRUD 列表、复合页、Modal/Drawer 内嵌表格、详情/监控子表分类，避免错误门禁。
4. 继续获取可信租户 snapshot；没有明确 menuId / parentId / permission 证据前，不自动挂载、不写生产数据。


---

# 第40轮：认证 E2E 进一步推进，T2I/I2I 也出现失败

## 1. 最新认证 E2E 步骤

Frontend workflow run `49991295033`：

- 基础管理端三个 Job 仍为 SUCCESS：`154095332020`、`154095332379`、`154095332504`。
- 认证 E2E Job `154111781067` 仍 IN_PROGRESS。
- AI Dev isolation Job `154111781276` 仍 QUEUED。

最新重新读取步骤后新增结果：

- `Run authenticated quick T2I and I2I sampler E2E`：FAILURE。
- `Prepare AI Studio image editor upload fixtures`：SKIPPED。
- `Run authenticated AI Studio image editor round-trip E2E`：IN_PROGRESS。
- Wan scheduler、video live refresh recovery、RUNNING 状态失败片段 retry：PENDING。
- 前序视频续帧、AI Studio/video、AI Configuration 隔离、历史工作流恢复步骤仍为 FAILURE。
- 菜单资源树单次加载与统一工作台历史权限懒加载仍为 SUCCESS。

Job logs endpoint 仍返回 BlobNotFound / HTTP 404，无法读取失败断言和 Playwright trace。T2I/I2I 失败根因保持 NOT_VERIFIED；image editor fixture 被跳过的直接原因也未由日志证实，不作推断。没有重跑 workflow。

## 2. 门禁根因进一步确认

重新读取 `tools/check-admin-page-standard.mjs` 及其测试文件，确认当前门禁在 AST 遍历时只要页面任意位置出现 Table/AdminTable/AdminPagedTable/AdminDataView/AdminListPage，就将整个文件视为列表页；没有检查表格是否处于 Modal、Drawer、Tab、详情区域或独立路由主内容中。

现有测试覆盖了标准入口、底层 Table 绕行、特殊页面注释、rowKey、bigint Number 转换、React.createElement 等，但没有覆盖 Modal/Drawer 内嵌表格与独立主列表共存的结构。因此不能把全量盘点的所有命中直接解释为 CRUD 列表迁移任务。下一步应先补结构分类与 fixture tests，再调整门禁，不通过大批量 special 注释规避门禁。

## 3. Scanner 分支与生产权限数据

- Scanner 分支 `fix/authz-run-action-evidence-review-20261217` HEAD 仍为 `5337cc846f67c44549f7ca192e974b56a52f4a95`，ahead 16 / behind 0。
- 分支专项测试仍 NOT_RUN；认证 E2E runner 仍 IN_PROGRESS/QUEUED，不触发新 PR。
- 真实租户 snapshot / 可信 menuId 仍未取得；生产 MENU/BUTTON 双向挂载 NOT_VERIFIED；本轮无生产写入。

## 4. 下一步

1. 等待当前 image editor E2E 和后续步骤结束，保留当前 workflow，不重复排队。
2. 一旦 Job 完成，尝试读取失败日志及 artifact；若 BlobNotFound 继续存在，明确记录证据缺失并寻求 runner 侧日志，而不是猜测。
3. 为 AdminListPage 门禁增加 Modal/Drawer/Tab 嵌套结构测试和页面分类输出，再决定是否更改 enforcement。
4. Runner 释放后安排 scanner 专项测试；取得可信租户快照后再做真实权限挂载整改。


---

# 第41轮：认证 E2E 长时间未收尾，日志与产物不可用

## 1. 重新轮询主线工作流

Frontend workflow run `49991295033` 最新状态：

- `154095332020` Admin page standard unit tests：SUCCESS。
- `154095332379` Changed admin page standard：SUCCESS。
- `154095332504` Typecheck and build：SUCCESS。
- `154111781067` Authenticated AI Studio and video E2E：仍 IN_PROGRESS。
- `154111781276` Authenticated AI Development Workbench isolation E2E：仍 QUEUED。

重新读取 `154111781067` 的 step 状态：
- 前序视频续帧、AI Studio/video、AI Configuration 隔离、历史工作流恢复、Quick T2I/I2I：FAILURE。
- Image editor upload fixture：SKIPPED。
- Image editor round-trip：仍 IN_PROGRESS。
- Wan scheduler、video live refresh recovery、RUNNING 状态失败片段 retry：PENDING。
- 菜单资源树单次加载与统一工作台历史权限懒加载：SUCCESS。

重新请求 Job logs 返回 GitHub 日志存储 BlobNotFound / HTTP 404；重新查询 workflow artifacts 返回空列表。当前没有可用日志/trace/artifact 支持失败根因分析。Job 仍运行，因此不能将其最终结论写成 completed failure，也不重跑。

## 2. Scanner 分支基线复核

重新 compare：
- base main：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- head：`5337cc846f67c44549f7ca192e974b56a52f4a95`
- ahead 16 / behind 0。
- 仅 scanner 与 scanner tests 两个文件变化。

没有新增 main drift；scanner 测试仍 NOT_RUN。认证 E2E / AI Dev isolation 仍占用或排队，不新建 PR，不额外触发 CI。

## 3. 当前阻塞边界

- GitHub job 日志存储返回 404，artifact 列表为空；现有 GitHub API 无法提供失败断言。
- AI Dev isolation 仍 QUEUED，不能据此认定 runner 已空闲。
- 真实租户菜单 snapshot / 可信 menuId 未取得，生产 MENU/BUTTON 双向核验仍 NOT_VERIFIED。
- 本轮未对生产权限数据执行写入。

## 4. 下一步

1. 等待 image editor round-trip 和剩余 E2E steps 完成，再读取最终 Job conclusion。
2. 结束后继续尝试 Job logs 与 artifacts；若依旧不可用，需由 runner 本机日志目录/Playwright 报告提供证据，不能靠模型推断。
3. 保持 scanner branch 不变，待 runner 队列释放后执行本地专项测试和独立 CI。
4. 继续推进 AdminListPage 门禁的嵌套表格分类设计，但不在未补 fixture 的情况下扩大 enforcement。
5. 取得可信租户快照后才进行生产菜单按钮挂载整改。
