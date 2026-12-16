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
