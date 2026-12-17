# 2026-12-17 权限治理与本地 E2E 配置继续推进（第 13 轮）

## 1. 已确认 E2E 配置根因

复核前端旧认证 E2E Job 日志（onevue-admin workflow 49911500714，Job 153830116914）：
- self-hosted runner 确实有 E2E_USERNAME / E2E_PASSWORD（日志已脱敏）。
- E2E_PROXY_ORIGIN 为空。
- 旧工作流 Job env 把 `vars.E2E_PROXY_ORIGIN` 映射到同名 E2E_PROXY_ORIGIN，空值遮蔽了 Runner 本机环境。
- 代理预检退出码 1；Playwright、登录预检和业务用例均未运行。
- 这证明的是变量覆盖问题，不是账号密码缺失，也不是业务 E2E 失败。

复核 onevue-ops：
- config/e2e.local.env.example 定义 ONEVUE_E2E_USERNAME/PASSWORD、E2E_USERNAME/PASSWORD。
- 本地后端网关变量名是 ONEVUE_E2E_GATEWAY。
- 非平台管理员账号变量名是 E2E_TENANT_ADMIN_USERNAME/PASSWORD；模板说明 tenantAdmin 没有租户/权限管理菜单。
- 私有配置文件 onevue-ops/config/e2e.local.env 已由 .gitignore 排除，不能提交或上传。
- scripts/local_acceptance_runner.py 旧版白名单只允许 E2E_USERNAME、E2E_PASSWORD、E2E_BASE_URL、ONEVUE_E2E_PASSWORD，尚未映射 gateway 与 tenantAdmin。

## 2. 前端 PR #551 已合并，后续字段映射独立跟进

- PR #551：https://github.com/jake1012wj/onevue-admin/pull/551
- 已合并至 main，merge commit：c8be67adb41e56e64a46f37685e0b8568ff59e5b。
- 合并只包含基础“避免空 GitHub 值覆盖 E2E_*”改造，不代表认证 E2E 已通过。
- 后续完善的配置字段映射没有包含在 #551 merge commit，已独立创建 #552。

## 3. 前端 PR #552：对接 onevue-ops 实际配置键名

- PR：https://github.com/jake1012wj/onevue-admin/pull/552
- 分支：fix/e2e-local-config-key-mapping-20261217
- Base：c8be67adb41e56e64a46f37685e0b8568ff59e5b
- HEAD：4a53de237543f14462000fa7b5b379bfa8777001
- Compare：ahead 1 / behind 0；只改 .github/workflows/frontend-ci.yml（141 additions / 74 deletions）。
- 支持 ONEVUE_E2E_ENV_FILE 指向私有配置，或 ONEVUE_OPS_ROOT 指向 onevue-ops 根目录。
- env 文件按数据解析，不执行 shell；只允许读取明确键名。
- ONEVUE_E2E_GATEWAY → E2E_PROXY_ORIGIN。
- E2E_TENANT_ADMIN_USERNAME/PASSWORD → E2E_NON_ADMIN_USERNAME/PASSWORD。
- GitHub 非空值优先，其次 Runner 环境，再回退本地文件。
- 参数加入 Actions 日志脱敏，只输出变量名，不输出值。
- PR #552 当前 Open / Draft / 未合并。
- Workflow：49913552037（frontend-ci #3462），三个 Job 当前 QUEUED：
  - Admin page standard unit tests：153833038292
  - Typecheck and build：153833040436
  - Changed admin page standard：153833044560
- 尚无 runner steps/logs/exit code；E2E 下游尚未派生，当前 NOT_VERIFIED。

## 4. 前端 workflow #3460 基础门禁

针对 PR #551 merge 前的 HEAD 4262ec70a77b6a5e26f46778bac7e4dfacc43444，workflow 49912652025：
- Admin page standard unit tests：SUCCESS
- Changed admin page standard：SUCCESS
- Typecheck and build：SUCCESS
- Authenticated AI Dev isolation E2E：QUEUED
- Authenticated AI Studio/video E2E：QUEUED
- 不能将三个基础 Job 的通过外推为 E2E 通过。

## 5. onevue-ops PR #135：本地 Runner 同步映射

- PR：https://github.com/jake1012wj/onevue-ops/pull/135
- 分支：fix/local-runner-e2e-config-aliases-20261217
- HEAD：0d1392fb32f382e2901e15e3fa567f50b96e2013
- Base：3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb
- 改动 scripts/local_acceptance_runner.py 与 tests/test_local_acceptance_runner.py。
- E2E 白名单新增 E2E_PROXY_ORIGIN、E2E_NON_ADMIN_USERNAME、E2E_NON_ADMIN_PASSWORD。
- 本地文件与 Shell alias 映射同前端：ONEVUE_E2E_GATEWAY → E2E_PROXY_ORIGIN，tenantAdmin → 非平台管理员账号。
- 新增 test_local_config_maps_gateway_and_tenant_admin_aliases，使用虚构值通过子进程 exit code 断言五个变量映射，不输出凭据。
- Compare ahead 3 / behind 0，2 files，70 additions / 5 deletions。
- Workflow 49913772235（onevue-ops-ci #1552）首次四个 Job 均 FAILURE，但 Jobs API steps=null、日志下载 BlobNotFound；没有可核验执行步骤。对 Python unit tests Job 做过一次单 Job rerun，attempt 2 仍无可用 steps/logs。
- 当前分类 CI_EXECUTION_UNVERIFIED，不归因为代码测试失败，也不算 PASS。
- 本地 Python tests：NOT_RUN。
- PR #135 保持 Draft。

## 6. 后端权限审计继续状态

### PR #2010
- HEAD：a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7
- Unit tests：3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration：QUEUED。
- Alert adapter security smoke：QUEUED。
- PostgreSQL 双租户隔离、软删除、孤儿节点真实读回、HTTP授权仍 NOT_VERIFIED。

### PR #2009
- Workflow 49907873812：Alert security smoke、unit tests、PostgreSQL integration 均 QUEUED。
- 方法级响应式授权测试不等于 HTTP WebTestClient E2E。
- PostgreSQL双租户、旧菜单接口授权回归和真实菜单快照仍 NOT_VERIFIED。

## 7. 真实菜单挂载核验边界

- 菜单审计目录后端已改为 tenant-scoped 全量查询，保留孤儿父级关系。
- 尚无同一 tenant、同一 revision 的真实菜单快照。
- 页面操作 → MENU/BUTTON、BUTTON type=3、parentId 直接指向所属 MENU、permission、API Controller/Service 授权、role grants、反向孤儿与漏挂载仍 NOT_VERIFIED。
- 不根据源码或命名规则宣称生产数据已正确，不自动改生产角色授权。

## 8. 下一步

1. 跟踪 #552 workflow 49913552037，基础门禁完成后确认两组认证 E2E 是否派生。
2. 验证 Runner 能通过 ONEVUE_E2E_ENV_FILE 或 ONEVUE_OPS_ROOT 定位现有 onevue-ops/config/e2e.local.env；只输出键名和存在性。
3. 检查 E2E_PROXY_ORIGIN 映射到 ONEVUE_E2E_GATEWAY 是否能让 PR Vite 正常连接集成后端。
4. 验证 tenantAdmin 是否满足对应权限隔离用例；不以 member 账号替代，除非测试设计明确要求。
5. 跟踪 #135 CI；日志不可用时保持 NOT_VERIFIED，不反复重跑全部任务。
6. 跟踪 #2010 PostgreSQL / Security Smoke 与 #2009 全部队列任务。
7. 继续取得同租户同 revision 菜单快照，完成逐条页面操作与菜单按钮对账。

## 总体结论

已从真实 Runner 日志锁定旧 E2E 的具体故障：空 GitHub Variable 覆盖了本机代理配置。又从 onevue-ops 模板确认实际变量名为 ONEVUE_E2E_GATEWAY 和 E2E_TENANT_ADMIN_*，因此前端 #552 和本地 Runner #135 分别补齐字段映射。前端 #552 基础 CI 仍排队；ops #135 的 CI 没有提供任何步骤日志，保持 NOT_VERIFIED。所有生产菜单关系和后端 PostgreSQL 验收继续按证据门禁执行。
