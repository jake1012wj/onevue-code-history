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
