# 2026-12-10 授权版本候选分支基线复核

## 复核范围

- Backend 仓库：`jake1012wj/onevue-webflux`
- Admin 仓库：`jake1012wj/onevue-admin`
- 复核方式：GitHub refs、compare commits、exact-head workflow runs、Issue/PR 元数据与候选源码静态读取。
- 本文不把远端静态读取等同于本地编译、测试或运行时验证。

## 当前主线与任务状态

| 项目 | 精确状态 |
|---|---|
| Backend main | `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` |
| Admin main | `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77` |
| Backend #1559 | OPEN，P0 授权版本/JWT/Session 撤权缺口 |
| Admin #435 | OPEN，Run #2986 AI Dev 与 AI Studio/video E2E 失败跟踪 |
| Backend 当前 OPEN PR 搜索 | 0 条 |
| Admin 当前 OPEN PR 搜索 | 0 条 |
| Admin PR #436 | CLOSED / NOT MERGED；禁止重开、向关闭分支推送或创建替代 PR 绕过关闭决定 |

## Backend 候选分支 compare

基准均为 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。

| 分支 | HEAD | Ahead | Behind | exact-head push workflow |
|---|---|---:|---:|---|
| `fix/auth-version-outbox-single-claim-safety` | `13250c784a626a6e03545bc3a6d2c1d8d5773889` | 35 | 0 | 无记录 |
| `fix/password-reset-auth-version-outbox` | `a2a6912959d34c4757c328e61ead9609eaa77af3` | 8 | 0 | 无记录 |
| `feat/auth-version-outbox-a3-mainline-20261209` | `d85ba4371a9e94103d83e539befa266f22fac94d` | 0 | 270 | 无记录 |
| `feat/auth-version-outbox-a3-mainline-r4-20261209` | `e9ed08f24e5f6f5e03d7113706475ce70aa5df68` | 0 | 249 | 无记录 |
| `fix/auth-version-login-projection-monotonic-20261209` | `9a23665b3113438b130ee337a9dd460ad7cfa4fa` | 0 | 225 | 无记录 |
| `fix/gateway-auth-version-single-chain-20261209` | `1234b65f28b5b2e3b5cb8cefbac0e6327d6f2beb` | 0 | 309 | 无记录 |
| `fix/bff-session-fresh-auth-context` | `797937125df9c143721cba811b32b7334fbb6dc0` | 0 | 83 | 无记录 |
| `fix/auth-version-expired-session-code` | `c480d3303eccf5b70a9361e46cbd01dcc22990aa` | 0 | 178 | 无记录 |

说明：ahead=0 且 behind>0 的候选是当前 main 的祖先，不包含可直接合入 main 的新提交。它们需要从当前主线重建/移植，而不是直接作为修复交付。

## 可继续评审的 Outbox 候选

### 1. 单任务租约安全分支

HEAD：`13250c784a626a6e03545bc3a6d2c1d8d5773889`

相对 main ahead 35 / behind 0。静态 diff 显示：

- 默认 batch-size=1，并拒绝大于 1 的配置，避免批量认领后在串行处理队列中等待导致租约先过期。
- Redis 投影期间以 leaseDuration/3 为间隔续租。
- renewLease 返回 false、超时或数据库异常时终止投影，不使用可能已失效的 claim token 执行 ACK/RETRY/DEAD。
- 将业务投影失败计数与租约过期计数拆分。
- 新增 V292 计数列迁移、V293 状态转换与计数约束迁移。

尚未获得的证据：

- exact-head workflow 查询无 push 记录。
- 本轮未执行 Maven、PostgreSQL、Redis、Flyway 测试。
- 未完成真实 PostgreSQL + Redis 慢投影/续租链路验证。
- Reactor takeUntilOther 的取消与错误传播仅有源码/测试设计，未取得本轮运行证据。
- batch-size=1 的吞吐影响尚无真实指标。

因此该分支为“可继续评审候选”，不是 PASS、已合并或生产启用。

### 2. Password Reset Outbox 分支

HEAD：`a2a6912959d34c4757c328e61ead9609eaa77af3`

相对 main ahead 8 / behind 0。增加的 PostgreSQL IT 包括并发用户变更版本分配与批量操作中后续用户不存在时的事务回滚检查。exact-head push workflow 查询无记录；测试未运行。

此分支与 Worker 租约分支职责不同，不能未经依赖审查就合并为一个候选补丁。

## Cookie Session generation fencing 仍未闭环

按 session、auth-version、fencing、generation 关键词检索分支后，未发现基于当前 main 的 Cookie Session generation-fencing 实施分支。旧的 `fix/bff-session-fresh-auth-context` 落后 83 commits。

此前静态调用链已识别：BFF refresh 读取 Session 后，在同一 sessionId 上写回；若管理员撤权/全量登出在读取与写回之间删除 Session，旧 refresh 可能重新创建 Session。该时序是源码静态推断，尚非生产事件或运行时复现。

必须统一覆盖五个 Session save 调用路径，按语义实现：
1. 新 Session：CREATE-if-absent + user generation 校验。
2. 现有 Session 更新：捕获 generation + session version 的 CAS UPDATE。
3. 全量撤权：generation 递增与 REVOKE fencing，确保旧 refresh 无法复活 Session。
4. MFA rotate 的新旧 Session 切换也必须纳入 generation 校验和失败补偿。

不能只修普通 refresh 一个调用点。

## Admin E2E 状态边界

- Admin #435 仍 OPEN。
- Run #2986（run id `48469179527`，head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`）精确状态为 FAILURE。
- 已知基础三个 Job SUCCESS；AI Dev isolation E2E 与 AI Studio/video E2E FAILURE。
- 独立 video failed-segment retry 为 1 PASS，后续不重复验收。
- AI Chat picker 的 provider models response 等待超时；不能仅凭 timeout 推断请求未派发或 mock 未命中。
- AI Dev proposal/request race 多个失败仍集中在初始 task fixture 可见性断言；应先采集 projects→sessions→tasks 三层 route-hit、status、envelope、数据数量及最终上下文。
- PR #436 已 CLOSED / NOT MERGED，禁止重开或绕过关闭决定。不得把关闭 PR 的旧 HEAD 结果当成 main 的 PASS。

## 后续工作顺序

1. 独立评审单任务 Outbox 分支：逐项核对租约心跳、异常取消、SQL 状态约束、迁移兼容性。
2. 独立评审 Password Reset Producer 分支：核对同一 R2DBC transaction manager 下嵌套 TransactionalOperator 的真实事务传播。
3. 从当前 main 新建 Cookie Session generation-fencing 方案，先明确 Redis standalone/sentinel/cluster 生产拓扑与 key-slot 约束，再选择 CAS/Lua/事务协议。
4. 为 JWT Bearer 与 BFF Cookie Session 分开建立撤权验收矩阵，覆盖权限变更、数据范围收紧、密码重置、停用、删除、并发 refresh/revoke。
5. Admin E2E 先按请求链诊断，保留已通过的基础 Job 与 video retry 证据，不重复跑未受影响检查。

## 验收标记

- GitHub 分支、提交关系、Issue/PR 状态：已读取。
- 候选源码：静态审查。
- Backend Maven / PostgreSQL / Redis / Flyway：NOT_RUN。
- Admin 本地 Playwright：NOT_RUN。
- Outbox Worker 生产启用状态、Nacos 配置、Redis 实际拓扑：NOT_VERIFIED。
- Cookie Session 竞态：静态推断，未做运行时复现。
- 本轮未修改产品代码、未创建 PR、未合并、未部署。
