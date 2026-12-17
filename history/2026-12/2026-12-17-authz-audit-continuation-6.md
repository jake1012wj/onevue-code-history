# 2026-12-17 权限审计继续推进记录（菜单树运行时测试 PR #550）

## 1. 前端 PR #550：将源码契约升级为真实运行时测试

- 仓库：`jake1012wj/onevue-admin`
- PR：[#550](https://github.com/jake1012wj/onevue-admin/pull/550)
- 分支：`test/authz-menu-audit-tree-runtime-20261217`
- HEAD：`a142023f205b3db5df14659fddc88cfcb3a656d7`
- Base：PR #549 分支 `fix/authz-menu-audit-orphan-tree-visibility-20261217`
- Base SHA：`424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`
- Compare：ahead 7 / behind 0；仅包含 follow-up 的 5 个文件差异。
- PR 保持 Open / Draft / 未合并。

### 变更内容

1. 新增 `src/pages/admin/menuAuditTree.mjs`：
   - `buildMenuAuditTree`：真实页面调用的纯函数，构建正常树并将父级缺失、无根循环节点放入异常分组。
   - `collectMenuAuditAncestors`：真实页面调用的祖先链收集函数，遇到循环或父级缺失安全终止。
2. 新增 `src/pages/admin/menuAuditTree.d.mts` 类型声明。
3. `MenuAuditPage.tsx` 改为调用上述两个纯函数；孤儿节点的 React tooltip 由页面渲染回调提供。
4. 新增 `tools/menu-audit-tree-runtime.test.mjs`，通过 Node `node:test` 直接执行页面调用的实际模块，覆盖：
   - 正常根/子菜单层级；
   - 父级缺失节点进入异常分组，不伪装为正常根；
   - 无根循环节点进入异常分组且遍历终止；
   - 节点不丢失，重复父子引用不造成递归挂死；
   - 祖先收集在正常父级链、无根循环、父级缺失时安全终止。
5. `package.json` 的 `test:unit:admin-page-standard` 加入该运行时测试。

### CI 当前状态

- Workflow：`49911183222`（frontend-ci #3454）。
- Typecheck and build Job `153824528106`：IN_PROGRESS，最新查询时处于 checkout。
- Changed admin page standard Job `153824528626`：QUEUED。
- Admin page standard unit tests Job `153824529220`：QUEUED。
- 运行时测试尚未执行，必须保持 NOT_RUN；待 CI 完成后再记录测试数、exit code 和失败详情。
- PR 评论：`7786611782`。
- PR #550 仅针对 PR #549 的树构建与搜索行为补强，不代表真实生产菜单数据或按钮挂载已验证。

## 2. PR #549 认证 E2E 阻断状态

- Workflow：`49910026112`（frontend-ci #3453）。
- AI Studio/video E2E Job `153821463790`：FAILURE；`E2E_PROXY_ORIGIN` 为空，代理预检 exit code 1。
- AI Dev isolation E2E Job `153821463830`：FAILURE；同样因 `E2E_PROXY_ORIGIN` 为空，代理预检 exit code 1。
- 两组业务用例均 SKIPPED，Playwright 未启动；没有业务 E2E 结论。
- 仓库维护者需要在 Settings → Secrets and variables → Actions → Variables 配置有效 `E2E_PROXY_ORIGIN`。不得猜测地址或硬编码。
- 评论：`7786557732`。

## 3. 后端状态

### PR #2010

- HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`。
- Workflow `49908549927`：
  - Unit tests Job `153815042424` SUCCESS：3122 tests / 0 failures / 0 errors / 5 skipped。
  - PostgreSQL integration Job `153815043150` QUEUED。
  - Alert adapter security smoke Job `153815043277` QUEUED。
- 双租户、软删除、孤儿节点 DB 读回和 HTTP WebTestClient 授权仍 NOT_VERIFIED。
- 评论：`7786558452`。

### PR #2009

- HEAD：`99fa86eb2e9386f225f2f9074f60a787508d40bd`。
- Workflow `49907873812` 的三个 Job（安全 Smoke、Unit tests、PostgreSQL integration）仍 QUEUED。
- 评论：`7786559430`。

## 4. 下一步

1. 跟踪 PR #550 workflow `49911183222`，优先确认 TypeScript 声明兼容与 5 项运行时测试实际执行结果。
2. 等仓库维护者配置有效 `E2E_PROXY_ORIGIN` 后重跑 #549 两组认证 E2E。
3. 跟踪 #2010 PostgreSQL / 安全 Smoke；#2009 三个队列 Job。
4. 获取同一 tenant、同一 revision 的真实菜单快照，逐条核验页面操作、BUTTON type=3、parentId 直接关联 MENU、permission、API/controller授权和 role grants。
5. 不修改生产菜单/角色授权数据，不改核心登录/OAuth边界。

## 总体结论

前端 #549 静态检查、122 项单测、变更页面标准通过；认证 E2E 因缺少代理变量在预检失败，业务用例未执行。为解决此前源码正则测试不能验证实际行为的问题，已创建 #550，将树构建和祖先搜索抽成页面实际调用的纯函数并添加 5 项 Node 运行时测试；CI 已派发但尚未完成。后端 #2010 单测通过，数据库和安全 Job 排队；#2009 全部 Job 排队。生产真实菜单按钮挂载仍需同租户同 revision 快照，当前 NOT_VERIFIED。
