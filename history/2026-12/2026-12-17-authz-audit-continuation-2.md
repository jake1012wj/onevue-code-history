# 2026-12-17 权限审计持续推进记录（前后端最新验收复核）

## 前端 PR #549

- 仓库：`jake1012wj/onevue-admin`
- PR：[#549](https://github.com/jake1012wj/onevue-admin/pull/549)
- 分支：`fix/authz-menu-audit-orphan-tree-visibility-20261217`
- 精确 HEAD：`424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`
- 基线：`87870419451817721016bd52ca9bd55664ca4eeb`
- Workflow：`49910026112`（frontend-ci #3453）

### 最新 Job 状态

- Typecheck and build：SUCCESS。已完成 TypeScript project references、全仓 lint audit、改动文件 ESLint、admin page guard、menu resource tree single-load contract、BFF session expiry contract、admin page standard enforcement、Vite build。
- Admin page standard unit tests：IN_PROGRESS，Job `153820497640`；最新查询时处于 checkout，测试步骤尚未执行。
- Changed admin page standard：QUEUED，Job `153820497830`。
- Authenticated AI Studio/video E2E：QUEUED，Job `153821463790`。
- Authenticated AI Dev isolation E2E：QUEUED，Job `153821463830`。
- 以上尚未完成的 Job 不得标 PASS。

### 本轮源码复核

- `MenuAuditPage.tsx` 当前只将 `parentId=0/null` 作为正常根节点。
- 根节点遍历后未访问的 MENU 节点进入“结构异常节点”分组，覆盖父级缺失和无根循环关系。
- 树遍历使用 visited，搜索祖先链使用 ancestors，避免循环关系导致无限遍历。
- `tools/menu-audit-page-catalog-contract.test.mjs` 的新增两项检查通过源码正则断言验证实现形态；它们不是 React 组件或 `buildTree` 的运行时行为测试。下一步必须补真实行为测试，至少验证正常树层级、父级缺失、无根循环、节点不丢失、搜索祖先防环。
- 不能因源码中逻辑正确就宣称 UI 运行时已验收。

### E2E 代理配置追踪

- 工作流从仓库 Actions Variables 读取 `E2E_PROXY_ORIGIN`，并注入 Vite 的 `VITE_PROXY_ORIGIN`。
- 历史 E2E 失败日志明确显示变量为空，失败发生在代理预检，未进入 Playwright 业务用例。
- 需要在仓库 Settings → Secrets and variables → Actions → Variables 配置有效的 `E2E_PROXY_ORIGIN`。不得把代理地址写死在 workflow，也不得虚构配置成功。
- 本轮两个认证 E2E Job 尚 QUEUED，待启动后重新核对。

### PR 评论

- 最新 HEAD 与测试边界评论：7786505844。
- PR 保持 Open / Draft / 未合并。

## 后端 PR #2010

- 仓库：`jake1012wj/onevue-webflux`
- PR：[#2010](https://github.com/jake1012wj/onevue-webflux/pull/2010)
- 分支：`fix/authz-menu-audit-catalog-include-orphans-20261217`
- 精确 HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`
- 基线：`48b15cc00cb8ee6dc8dd9603a8891254c33e7ef3`
- Workflow：`49908549927`

### 最新 Job 状态

- Unit tests：SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped。
- `MenuAuditCatalogContractTest`：3 tests / 0 failures / 0 errors / 0 skipped。
- PostgreSQL integration tests：QUEUED，Job `153815043150`。
- Alert adapter security smoke：QUEUED，Job `153815043277`。
- 两个 QUEUED Job 没有执行步骤、日志和退出码，不能视为通过。

### 未完成的数据库/HTTP验收

- PostgreSQL 双租户：租户 A 应只读到 GLOBAL+A，不得读到 B。
- 软删除节点应被排除。
- 父级缺失节点应保留在审计目录结果中。
- HTTP 授权：仅 `system:audit:menu` allow；无权限 403；客户端 tenantId 不得覆盖可信 TenantContext。
- 旧 `/system/menu/findAllList` 原有权限门禁需单独回归。
- 以上保持 NOT_RUN / NOT_VERIFIED，不能由单测结果代替。

### PR 评论

- 最新单测与排队 Job 状态：7786506680。
- PR 保持 Open / Draft / 未合并。

## 后端 PR #2009

- PR：[#2009](https://github.com/jake1012wj/onevue-webflux/pull/2009)
- HEAD：`99fa86eb2e9386f225f2f9074f60a787508d40bd`
- Workflow：`49907873812`
- Alert adapter security smoke、Unit tests、PostgreSQL integration tests 三个 Job 仍 QUEUED；没有新执行证据。
- 不重复启动等价 CI；方法级授权测试不等于 HTTP WebTestClient 验收。

## 本轮总体结论

- 前端最新 HEAD 已通过 TypeScript、lint/build 阶段；单测和 E2E 尚未完成。
- 后端 #2010 单测通过，但数据库集成和安全 Smoke 尚未开始。
- 当前所有 PR 继续 Draft，不合并。
- 同一租户、同一 revision 的真实菜单快照尚未提供，因此生产菜单按钮挂载、孤儿权限、角色授权关系仍 NOT_VERIFIED。
- 不执行生产数据修复、不自动授予角色、不修改核心登录或 OAuth 边界。
