# 2026-12-17 权限审计继续推进记录（认证 E2E 阻断与后端队列）

## 1. 前端 PR #549：最新 workflow 全部 Job 状态

- 仓库：`jake1012wj/onevue-admin`
- PR：[#549](https://github.com/jake1012wj/onevue-admin/pull/549)
- Head SHA：`424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`
- Workflow：`49910026112`（frontend-ci #3453）
- PR merge SHA：`3420ee183a03f0da06b71382a47d75dc645024c7`

| Job | Job ID | 结果 |
|---|---:|---|
| Typecheck and build | 153820496856 | SUCCESS |
| Admin page standard unit tests | 153820497640 | SUCCESS |
| Changed admin page standard | 153820497830 | SUCCESS |
| Authenticated AI Studio and video E2E | 153821463790 | FAILURE（环境预检） |
| Authenticated AI Development Workbench isolation E2E | 153821463830 | FAILURE（环境预检） |

### 1.1 两组认证 E2E 的精确根因

AI Studio/video Job 日志显示：
- 环境变量 `E2E_PROXY_ORIGIN` 为空。
- `Verify E2E proxy configuration` 明确报错“请在仓库 Actions Variables 中配置 E2E_PROXY_ORIGIN”，exit code 1。
- 凭据验证、依赖安装、Playwright Chromium 安装、PR 前端启动、FFmpeg 验证、登录预检、菜单资源树 E2E、权限候选截断 E2E、历史权限懒加载 E2E、AI Studio/视频业务 E2E 均 SKIPPED。

AI Dev isolation Job 日志也显示：
- `E2E_PROXY_ORIGIN` 为空。
- `Verify AI Dev E2E proxy configuration` 报相同配置错误，exit code 1。
- 凭据验证、依赖安装、Playwright、前端启动、登录预检、AI Dev 导航/MCP授权、需求分析评审、proposal/request race 等业务用例均 SKIPPED。

结论：两组 FAILURE 均为 Actions Variables 缺失导致的环境预检失败，不能算业务测试失败，也绝不能算业务 E2E 通过。没有执行任何业务断言。

### 1.2 解阻操作与安全边界

需要有仓库权限的维护者进入：
`Settings → Secrets and variables → Actions → Variables`
配置有效的 `E2E_PROXY_ORIGIN`，值必须来自真实可用的集成代理环境。

- 不猜测代理地址。
- 不将代理地址硬编码进 workflow。
- 不将代理值写进仓库文档、PR评论或源码。
- 配置完成后重新运行相关认证 E2E，再按新 workflow/run/job 和精确 SHA 记录结果。
- 当前没有证据证明变量已配置。

### 1.3 前端已通过部分

- Typecheck and build：SUCCESS。
- Admin page standard unit tests：SUCCESS，122 tests / 122 pass / 0 fail / 0 cancelled / 0 skipped。
- Changed admin page standard：SUCCESS。
- 全量 AdminListPage inventory 是 continue-on-error 的非阻断迁移报告：候选92、识别列表页63、标准入口10、特殊例外8。仍有历史页面未接入统一标准，需独立治理。
- 孤儿/循环树新增检查仍是源码契约断言，不是 buildTree 运行时行为测试。
- PR #549 继续 Open / Draft / 未合并。
- 评论：7786535622（前端门禁），7786557732（认证 E2E 环境阻断）。

## 2. 后端 PR #2010：单测通过，数据库集成与安全 smoke 排队

- 仓库：`jake1012wj/onevue-webflux`
- PR：[#2010](https://github.com/jake1012wj/onevue-webflux/pull/2010)
- HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`
- Workflow：`49908549927`

| Job | Job ID | 结果 |
|---|---:|---|
| Unit tests | 153815042424 | SUCCESS |
| PostgreSQL integration tests | 153815043150 | QUEUED |
| Alert adapter security smoke | 153815043277 | QUEUED |

Unit test 日志确认：
- TOTAL：3122 tests / 0 failures / 0 errors / 5 skipped。
- `MenuAuditCatalogContractTest`：3 tests / 0 failures / 0 errors / 0 skipped。
- 授权目录、菜单权限挂载服务、数据权限与字段权限相关测试在该单测 Job 内成功。
- 诊断 artifact 上传因 GitHub Actions storage quota hit 失败；不影响日志中的测试结果。

仍未验证：
- PostgreSQL 双租户 A 只读 GLOBAL+A、不含 B。
- 软删除节点过滤。
- 父级缺失节点可从审计目录读回。
- HTTP WebTestClient 的 `system:audit:menu` allow / 无权限403 / 客户端 tenantId 无法覆盖 TenantContext。
- 旧 `/system/menu/findAllList` 的原权限门禁回归。

以上继续标记 QUEUED / NOT_RUN / NOT_VERIFIED，不由单测结果外推。
- PR #2010 评论：7786558452。
- PR 保持 Draft / 未合并。

## 3. 后端 PR #2009：所有 Job 仍排队

- PR：[#2009](https://github.com/jake1012wj/onevue-webflux/pull/2009)
- HEAD：`99fa86eb2e9386f225f2f9074f60a787508d40bd`
- Workflow：`49907873812`

| Job | Job ID | 结果 |
|---|---:|---|
| Alert adapter security smoke | 153812585076 | QUEUED |
| Unit tests | 153812585823 | QUEUED |
| PostgreSQL integration tests | 153812585952 | QUEUED |

无执行步骤、日志或退出码。方法级授权测试不等于 HTTP WebTestClient 测试；HTTP授权、旧菜单接口权限回归、PostgreSQL双租户隔离继续 NOT_RUN / NOT_VERIFIED。
- PR #2009 评论：7786559430。
- 不重复启动等价重型任务；PR 保持 Draft。

## 4. 下一步动作

1. 等仓库维护者配置有效 `E2E_PROXY_ORIGIN` 后，重新运行两组认证 E2E。
2. 前端补充真实树构建行为测试：正常树、父级缺失、无根循环、节点不丢失、搜索祖先防环。
3. 继续跟踪 #2010 PostgreSQL / Alert security jobs；#2009 三个队列 Job。
4. 补后端 PostgreSQL 双租户、软删除、孤儿读回与 HTTP WebTestClient 权限测试。
5. 获取同一 tenant、同一 revision 的真实菜单快照，逐条确认页面操作→按钮权限→MENU parentId→API/controller授权→角色授权关系；无快照时保持 NOT_VERIFIED。
6. 不修改生产授权数据，不自动授予角色，不改核心登录/OAuth边界。

## 总体结论

前端 PR #549 的 TypeScript/build、122项单测和变更页面规范检查通过；两组认证 E2E 因缺失 `E2E_PROXY_ORIGIN` 在预检失败，业务用例完全未执行。后端 #2010 单测通过但 PostgreSQL 与安全 Smoke 排队；#2009 所有 Job 排队。生产菜单 BUTTON 挂载和角色授权关系仍未由真实同租户快照验证。所有相关 PR 保持 Draft，不合并。
