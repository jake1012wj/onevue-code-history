# 2026-12-17 菜单审计接口编译风险修复与权限测试补充

## 分支与提交

仓库：`jake1012wj/onevue-webflux`
PR：[#2008](https://github.com/jake1012wj/onevue-webflux/pull/2008)
分支：`feat/authz-audit-menu-catalog-20261217)
当前 PR HEAD：`cbaacae69d4fb4725264457556ed56773145eeed)

1. `e710add30cb21f5e0649072c91d9399665301a55)：为 `MenuAuditController.java` 补充 `java.util.List` import。此前新增返回类型使用 List 但缺少 import，存在明确编译失败风险。
2. `cbaacae69d4fb4725264457556ed56773145eeed)：新增 `MenuAuditCatalogControllerAuthzTest`。

## 测试模式依据

已检查 `onevue-system` 当前主线测试目录与现有测试类：
- `AccessLogControllerAuthzTest`
- `MenuDataPolicyControllerAuthzTest`
- `MenuDataPolicySummaryControllerAuthzTest`

它们采用 `@SpringJUnitConfig`、`@EnableReactiveMethodSecurity`、`ReactiveSecurityContextHolder`、`StepVerifier`，因此新测试沿用项目现存模式，不凭空引入不适配的 WebFlux 测试基座。

## 新增测试覆盖

`MenuAuditCatalogControllerAuthzTest` 验证：
- 只有 `system:audit:menu`：允许调用菜单目录服务；
- 缺少审计权限：`AccessDeniedException`，服务不被调用；
- 只有 `system:menu:list`：仍然拒绝，服务不被调用。

这属于响应式方法级授权测试，不是 HTTP WebTestClient E2E。服务层已有 `MenuAuditCatalogContractTest` 覆盖可信 TenantContext、最小 DTO 字段、缺少租户上下文失败关闭。

## 尚未完成的验收

- 新 HEAD 的 hosted workflow：尚未发现对应 workflow run（NOT_VERIFIED）。
- 本地 Maven 测试：NOT_RUN。
- HTTP 层 WebTestClient：NOT_RUN。
- PostgreSQL 双租户隔离：NOT_RUN。
- 原菜单目录接口权限保持：尚需额外回归验证。

PR #2008 继续 Draft，不合并。未修改生产菜单、角色授权、数据策略开关、OAuth 或核心登录。

## 下一步

1. 检查新 HEAD 的 CI 派发与 Job 状态；未派发则排查触发规则，不重复创建相同工作流。
2. 执行 `onevue-system` 模块单测并保存命令、退出码、测试数和日志。
3. 在测试环境补充旧接口授权回归及 PostgreSQL 租户隔离。


## 2026-12-17 后续复核：DTO/服务契约与 CI 派发

- 复核分支：`feat/authz-audit-menu-catalog-20261217`。
- 复核 HEAD：`cbaacae69d4fb4725264457556ed56773145eeed`。
- 逐文件核对 `MenuAuditDtos.MenuCatalogItem` record 字段为 `(Long, Long, String, String, Integer, Boolean)`；服务和控制器返回类型均为 `Mono<List<MenuCatalogItem>>`；授权测试构造参数与实际类型/顺序一致。
- `MenuAuditCatalogContractTest` 已覆盖 endpoint 注解、仅从可信 TenantContext 取租户、最小 DTO 字段、缺失租户上下文失败关闭，并验证不调用 DatabaseClient。
- 新 HEAD 关联 GitHub Actions run `49906629943`（workflow: `backend-ci`），查询状态为 `pending`；同一时点 Jobs API 返回空数组，尚无可验证测试步骤。标记为 `QUEUED/PENDING`，不是 PASS。
- 已在 PR #2008 追加验收说明，评论 ID：`7786097797`。
- 本地 Maven、HTTP WebTestClient、PostgreSQL 双租户隔离、原菜单接口权限回归均为 `NOT_RUN` 或待补。
- 结论：源码契约复核未发现 DTO 构造器或返回类型不匹配；运行时验收仍未完成，PR 保持 Draft，不合并。


## 2026-12-17 主线状态纠偏与测试 PR 拆分

- 复核确认后端 main HEAD 为 `48b15cc00cb8ee6dc8dd9603a8891254c33e7ef3`，该主线已包含最小菜单目录接口、DTO、TenantContext 服务实现及 Controller `java.util.List` 导入；Controller 与 DTO 在 main 和旧分支的 Blob SHA 相同。
- 旧 PR #2008 当前已关闭且未合并（`merged=false`）；其功能实现已在 main 的提交 `48b15cc00cb8ee6dc8dd9603a8891254c33e7ef3` 中落地。旧分支后续新增的 107 行方法授权测试尚未进入 main。
- 为避免旧分支落后、混有重复接口差异，已从当前 main 单独建立测试分支 `test/authz-menu-audit-method-authorization-20261217`，仅新增 `MenuAuditCatalogControllerAuthzTest.java`。
- 测试提交：`99fa86eb2e9386f225f2f9074f60a787508d40bd`。
- 新 Draft PR：[#2009](https://github.com/jake1012wj/onevue-webflux/pull/2009)，Compare ahead 1 / behind 0，变更仅 1 个测试文件。
- PR #2008 已恢复关闭，后续测试由 #2009 独立跟踪。
- 新 HEAD 对应 backend-ci Run `49907873812`，当前 `QUEUED`；未取得 Job 结果，不能标 PASS。
- 前端 PR #548 已合并（合并时间记录为 2026-12-16T21:17:34Z），前端 main 的 `MenuAuditPage.tsx` 当前调用 `fetchMenuAuditMenuCatalog()`；对应历史 workflow Run `49904603549` 的 E2E 预检失败，业务 E2E 未运行。
- 尚未完成：本地 Maven、HTTP WebTestClient 200/403、旧菜单目录接口权限回归、PostgreSQL 双租户隔离，以及真实菜单快照核验。
- 结论：接口已在后端 main、前端调用已在前端 main；现在剩余重点是把方法授权测试纳入主线，并补足 HTTP/数据库级安全验收。PR #2009 保持 Draft，不合并。


## 2026-12-17 追加追踪：菜单审计目录遗漏孤儿节点

### 源码证据
- 后端 main 基线：`48b15cc00cb8ee6dc8dd9603a8891254c33e7ef3`。
- `MenuAuditService.menuCatalog()` 原先调用 `OnevueMenuService.findAllList(tenantId)`。
- `OnevueMenuServiceImpl.findAllList` 委托 `OnevueMenuRepository.findAllList(tenantId)`。
- Repository 的 `findAllList` SQL 使用递归 CTE，锚点为 `parent_id = 0`，只返回从根节点可达的菜单。
- 同一 Repository 已有 `findAllForTenant(tenantId)`，SQL 直接查询全部未删除节点，并严格限制：
  - GLOBAL：`scope_type = 'GLOBAL' AND tenant_id IS NULL`
  - TENANT：`scope_type = 'TENANT' AND tenant_id = :tenantId`
- 因此旧目录会漏掉父级缺失、孤儿或未连接根节点的菜单，无法满足权限治理对历史结构异常的审计发现要求。这是查询语义缺陷，不是已证实的租户数据泄漏。

### 修复分支与 PR
- 分支：`fix/authz-menu-audit-catalog-include-orphans-20261217`
- PR：[#2010](https://github.com/jake1012wj/onevue-webflux/pull/2010)
- 精确 HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`
- 基线：`48b15cc00cb8ee6dc8dd9603a8891254c33e7ef3`
- Compare：ahead 4 / behind 0。
- 变更文件 4 个：OnevueMenuService 接口、OnevueMenuServiceImpl、MenuAuditService、MenuAuditCatalogContractTest。
- 修复为审计目录增加独立 `findAllForTenant` 服务方法，复用已有 Repository 全量作用域查询；不改变现有菜单管理接口的树遍历语义。
- 测试契约调整为确认目录查询返回包含孤儿父级关系的记录。
- PR 保持 Draft，未合并。

### 验收状态
- 本地 Maven：NOT_RUN。
- 契约测试：NOT_RUN。
- PostgreSQL 双租户隔离与孤儿节点集成测试：NOT_RUN。
- HTTP WebTestClient 授权/响应测试：NOT_RUN。
- PR HEAD combined status：空；workflow runs 查询暂未返回记录。不能标记 PASS。
- 既有 PR #2009 的三个 Job 仍 QUEUED：Alert adapter security smoke、Unit tests、PostgreSQL integration tests；不重复启动等价 CI。

### 后续门禁
1. 对 `findAllForTenant` 做 PostgreSQL 双租户测试：租户 A 返回 GLOBAL+A，不得返回 B；并确认软删除过滤。
2. 插入 parent_id 指向不存在节点的有效菜单，确认审计目录保留该节点。
3. HTTP 验证仅 `system:audit:menu` 可访问，缺少权限返回 403，客户端 tenantId 无法覆盖 TenantContext。
4. 核对前端审计树对孤儿节点的呈现方式，不得因无法构树而静默丢弃；应明确显示结构异常。


## 2026-12-17 CI 复查：PR #2010 已开始运行

- 后端 PR #2010 HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`。
- Workflow run：`49908549927`，backend-ci #11443。
- Unit tests：IN_PROGRESS；前置步骤（权限源码清单回归、AI 模块边界检查与回归、Maven 模块检查）均 SUCCESS；实际 `Run unit tests` 步骤仍运行中。
- PostgreSQL integration tests：QUEUED。
- Alert adapter security smoke：QUEUED。
- 无最终测试数/退出码，不能标 PASS。
- PR #2010 已追加 CI 跟进评论：`7786312087`。
- PR #2009 workflow `49907873812` 三个 Job 仍 QUEUED，暂不重复启动。


## 2026-12-17 前后端联动复查：前端树也会丢弃孤儿节点

### 前端缺陷
- 前端 main 基线：`87870419451817721016bd52ca9bd55664ca4eeb`。
- 文件：`src/pages/admin/MenuAuditPage.tsx`。
- 原 `buildTree(items, parentId=0)` 仅从根节点构树；后端返回但无法从根到达的节点不在 TreeDataNode 中。
- 搜索祖先链原先无 visited 防环，历史循环关系可能导致无限循环。
- 因此仅修后端目录接口不足以完成审计：前端也必须显式呈现孤儿/循环节点。

### 前端修复 PR
- PR [#549](https://github.com/jake1012wj/onevue-admin/pull/549)
- 分支：`fix/authz-menu-audit-orphan-tree-visibility-20261217`
- HEAD：`9e394dbb1815a0b1d9cb886a604628d2d20e7808`
- Compare：基于 `87870419451817721016bd52ca9bd55664ca4eeb`，ahead 3 / behind 0。
- 变更文件：`MenuAuditPage.tsx`、`zh-CN.ts`、`en-US.ts`。
- 正常树保持原层级；未被正常树遍历的 MENU 节点放入“结构异常节点”分组，孤儿与无根循环节点均显示为独立节点；搜索祖先链加 visited 防环。
- 中英文新增异常组、异常节点及 tooltip 文案。
- 不自动移动、修复或删除任何数据。
- PR 保持 Draft。HEAD 的 pull_request 与 push workflow 查询均未返回 run；CI 为 NOT_VERIFIED，不是 PASS。

## 2026-12-17 后端 PR #2010 CI 更新

- PR #2010 HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`。
- Workflow `49908549927`（backend-ci #11443）：
  - Unit tests：SUCCESS；Run unit tests、OneVue model Agent tests、WAL retention regression 均完成成功。
  - PostgreSQL integration tests：QUEUED。
  - Alert adapter security smoke：QUEUED。
- 因两个 Job 仍未执行，PR 总体验收仍未通过；不能把 Unit tests 的 SUCCESS 扩大解释为 PostgreSQL 租户隔离或运行时权限通过。
- PR #2010 CI 评论：`7786355046`。
- PR #549 CI 状态评论：`7786356780`。


## 2026-12-17 后端单元测试最终结果与前端 CI 首次启动

### 后端 PR #2010
- HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`
- workflow run：`49908549927`，Unit tests Job：`153815042424`。
- Job：completed / SUCCESS。
- 日志汇总：`TOTAL: tests=3122 failures=0 errors=0 skipped=5`。
- `MenuAuditCatalogContractTest`：3 tests / 0 failures / 0 errors / 0 skipped。
- OneVue Model Agent tests、WAL retention regression 均成功。
- diagnostics artifact 上传因 GitHub Actions artifact storage quota hit 失败；该失败只影响 artifact 保存，不改变日志中已输出的 3122 项测试汇总。
- PostgreSQL integration tests Job `153815043150`：QUEUED。
- Alert adapter security smoke Job `153815043277`：QUEUED。
- PR #2010 已追加单测汇总评论：`7786388023`。
- 因数据库与安全 Job 未完成，PR 整体验收仍 NOT_COMPLETE。

### 前端 PR #549
- HEAD：`9e394dbb1815a0b1d9cb886a604628d2d20e7808`。
- workflow run：`49909192189`，frontend-ci #3451。
- Changed admin page standard Job：SUCCESS。
- Typecheck and build Job：IN_PROGRESS；已完成依赖安装、TypeScript project references、全仓 lint audit、改动文件 ESLint、admin page guard syntax；当前在运行 admin page standard guard test，后续 menu resource tree single-load、BFF session expiry、page standard、Vite build 尚待执行。
- Admin page standard unit tests Job：QUEUED。
- 前端 PR 尚未通过验收。
- PR #549 已追加 CI 状态评论：`7786356780`（该评论在 run 出现前记录无 workflow；现以 run `49909192189` 最新状态为准）。


## 2026-12-17 CI 后续状态刷新

### 前端 PR #549
- workflow run `49909192189`（frontend-ci #3451），HEAD `9e394dbb1815a0b1d9cb886a604628d2d20e7808`。
- Changed admin page standard：SUCCESS。
- Typecheck and build：SUCCESS。所有步骤完成，包括 TypeScript project references、lint audit、改动文件 ESLint、admin page guard、menu resource tree single-load contract、BFF session expiry contract、admin page standard enforcement、Vite build。
- Admin page standard unit tests：QUEUED。
- Authenticated AI Studio/video E2E：QUEUED。
- Authenticated AI Development Workbench isolation E2E：QUEUED。
- 注意：menu resource tree single-load contract 不是孤儿节点展示行为测试；孤儿/循环节点展示仍需专项测试。
- PR #549 最新 CI 评论：`7786398880`。

### 后端 PR #2010
- workflow `49908549927`：Unit tests SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped；`MenuAuditCatalogContractTest` 3 tests / 0 failures。
- PostgreSQL integration tests、Alert adapter security smoke 仍 QUEUED。
- PR #2010 最新队列复查评论：`7786399635`。
- 旧 PR #2009 workflow `49907873812` 的 Alert smoke、Unit tests、PostgreSQL 三个 Job 仍 QUEUED；不重复触发重型 CI。


## 2026-12-17 后续复查：前端旧 CI 结果拆分与孤儿根节点分类修正

### 前端旧 HEAD `9e394dbb1815a0b1d9cb886a604628d2d20e7808` / workflow `49909192189`
- Changed admin page standard：SUCCESS。
- Typecheck and build：SUCCESS。
- Admin page standard unit tests Job：SUCCESS；日志汇总 `# tests 120 / # pass 120 / # fail 0 / # skipped 0`。
- 该 Job 日志随后执行 admin page inventory，盘点候选页面 92、识别列表页 63、标准入口 10、特殊例外 8；报告列出大量页面仍不符合 AdminListPage 标准。该盘点是独立迁移治理问题，不能与 120 项测试结果混淆。
- Authenticated AI Studio/video E2E：FAILURE，唯一失败步骤 `Verify E2E proxy configuration`；Job 环境 `E2E_PROXY_ORIGIN` 为空，Vite 未启动，localhost 探测失败，没有进入 Playwright 业务用例。属于代理环境预检阻塞，不是业务用例失败或通过。
- Authenticated AI Development Workbench isolation E2E：CANCELLED，未执行。
- 不能把旧 HEAD 的 CI 通过结果套用到后续提交。

### 前端孤儿节点分类缺陷修复
- PR #549 分支：`fix/authz-menu-audit-orphan-tree-visibility-20261217`。
- 原逻辑 `parentId === 0 || !ids.has(parentId)` 会将缺失父级节点误当作正常根节点。
- 修正为仅 `(item.parentId ?? 0) === 0` 进入正常树；剩余未访问节点（包括缺失父级与无根循环节点）统一进入结构异常分组。
- 在 `tools/menu-audit-page-catalog-contract.test.mjs` 增加缺失父级分类和循环访问保护源码契约。
- 最新 HEAD：`fba8c3e2bfcd70908460fcde3c6dcde5c0dc636d`；基线 `87870419451817721016bd52ca9bd55664ca4eeb`；ahead 5 / behind 0。
- 新 workflow `49909833133` 已创建，当前 Typecheck/build IN_PROGRESS，Admin page standard unit tests 与 Changed admin page standard QUEUED。新 HEAD 结果尚未产生。
- PR #549 最新精确结果评论：`7786445661`。

### 后端 PR #2010
- HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`。
- Unit tests SUCCESS：3122 tests / 0 failures / 0 errors / 5 skipped；MenuAuditCatalogContractTest 3/3。
- PostgreSQL integration tests 与 Alert adapter security smoke 仍 QUEUED，无执行步骤和日志。
- 旧 PR #2009 workflow 的三个 Job 仍 QUEUED。
- PR #2010 最新复查评论：`7786446484`。
- 双租户作用域、软删除过滤、孤儿记录 PostgreSQL 读回、HTTP 方法授权仍 NOT_VERIFIED。


## 2026-12-17 前端新 HEAD 类型检查失败与修复记录

- 前端 HEAD `fba8c3e2bfcd70908460fcde3c6dcde5c0dc636d` 对应 workflow `49909833133`。
- Typecheck project references 失败，唯一定位错误：`src/pages/admin/MenuAuditPage.tsx(27,9): error TS6133: 'ids' is declared but its value is never read.`
- 原因：根节点判断收紧后，先前用于识别父级是否存在的 `ids` Set 已不再使用。
- 已删除未使用声明，提交 HEAD：`424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`。
- compare 基线 `87870419451817721016bd52ca9bd55664ca4eeb`：ahead 6 / behind 0。
- 旧 workflow 的 Admin page standard unit tests 因前置 Typecheck 失败而 CANCELLED；不得将其算作新 HEAD 测试结果。
- 旧 HEAD 的 120 项测试为 SUCCESS（120 pass / 0 fail / 0 skipped），但不覆盖最新提交。
- 新 HEAD 查询时尚无 pull_request workflow run，状态 NOT_VERIFIED，等待 GitHub Actions 派发。
- 前端 PR #549 最新错误定位/修复评论：`7786457096`。
- PR #549 仍 Open / Draft / 未合并。


### 前端最新 HEAD 验收派发
- 最新 HEAD `424b7b3f2647e2f8502be7f393c2f6b5b45a74e4` 已触发 workflow `49910026112`（frontend-ci #3453）。
- Typecheck and build：IN_PROGRESS。
- Admin page standard unit tests：QUEUED。
- Changed admin page standard：QUEUED。
- 新 HEAD 尚无 PASS 结论；前一 HEAD 的 TS6133 错误已修复，但必须以本轮完整结果确认。
- PR #549 最新派发评论：`7786466362`。
