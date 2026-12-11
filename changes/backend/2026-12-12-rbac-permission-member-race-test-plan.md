# RBAC 权限替换与成员替换并发验收缺口（2026-12-12）

## 目的

记录当前主干 RBAC 角色权限变更、成员替换和 Session/认证版本失效链路的真实测试覆盖边界，明确下一条 PostgreSQL 集成测试切片。本文是源码审查与测试设计，不代表测试已执行或通过。

## 当前主干源码证据

基线：`onevue-webflux/main`，审查时 SHA：`474887ef1ca3c8233e55fd3c6824d47954675960`。

### 权限替换

文件：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`

`assignPermissionsAndReportChange` 的关键顺序：

1. `requireManagedRoleForUpdate` 调用 `RoleRepositoty.findByIdForUpdate` 锁定角色行。
2. 调用 `findRoleAuthorizationMemberIds` 读取当前角色成员集合并去重。
3. 校验权限码、读取原权限集合、比较有效集合。
4. 仅真实变化时删除/插入角色权限关系。
5. 使用步骤2的成员快照调用 `recordRoleAuthorizationMemberChanges` 写授权 Outbox。
6. 返回 `RolePermissionChange(changed, affectedUserIds)`，上层 Admin 在事务完成后据此撤销 BFF Session。

### 成员替换

同文件 `assignUsers` 同样先调用 `requireManagedRoleForUpdate`，之后读取成员集合、校验租户用户、替换关系并写成员变更 Outbox。因此两个写路径依赖同一角色行锁进行串行化。

### 已有测试

- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RoleRepositoryUserScopePostgresIT.java`
  - `concurrentAssignmentsWaitForTheSameRoleRowLock` 使用两个事务和真实 PostgreSQL `pg_stat_activity.wait_event_type='Lock'` 验证成员替换等待角色行锁。
  - 该测试的锁持有方是手工 `SELECT ... FOR UPDATE`，等待方调用 `assignUsers`；并未执行权限替换服务方法。
- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/service/impl/RoleServiceImplTransactionalProxyTest.java`
  - 覆盖响应式事务代理和授权写入失败回滚；Mockito 测试不是数据库并发测试。
- `onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServicePermissionRevocationTest.java`
  - 覆盖真实变化撤销受影响 Session、no-op 不撤销、权限服务失败不撤销；不覆盖数据库竞态。

## 尚未验证的关键场景

当前不能声称已通过“权限替换与成员替换交错”的 PostgreSQL 并发验收。尚缺少同一测试中同时执行生产 `assignPermissionsAndReportChange` 和生产 `assignUsers`，并断言锁内成员快照与 Outbox 用户集合一致的场景。

## 建议新增的真实 PostgreSQL 测试

建议在现有 `RoleRepositoryUserScopePostgresIT` 或独立 IT 类中新增两种交错顺序。

### 场景 A：权限替换先取得锁

1. 准备租户角色、初始成员集合、有效用户和权限码。
2. 使用真实 RoleRepository、真实事务代理 RoleServiceImpl；仅将权限目录校验和 Outbox Producer 替换为可观测测试替身。
3. 事务 A 调用 `assignPermissionsAndReportChange`。
4. 在权限关系写入点使用测试触发器/事务闸门阻塞 A，确保 A 已完成角色锁定与成员快照读取但尚未提交。
5. 事务 B 调用 `assignUsers`，轮询 `pg_stat_activity`，确认 B 真实等待角色行锁。
6. 释放闸门，等待 A、B 顺序提交。
7. 断言 A 的 `ROLE_PERMISSION` Outbox 用户集合严格等于 A 锁内快照；断言最终成员关系等于 B 请求集合；检查无重复、漏失用户。

### 场景 B：成员替换先取得锁

1. 事务 A 调用 `assignUsers` 并在成员关系写入点受控阻塞。
2. 事务 B 调用 `assignPermissionsAndReportChange`，确认其真实等待同一角色行锁。
3. 释放 A 并提交，再允许 B 完成。
4. 断言 B 读取的是 A 提交后的新成员集合，授权 Outbox 与 Session 撤销用户列表均对应新集合。

### 失败与回滚补充

- 权限写入失败：角色权限关系回滚，不能留下权限 Outbox。
- 成员替换失败：成员关系回滚，不能留下成员 Outbox。
- 事务取消/连接中断：锁释放后另一事务可继续，不产生半提交关系。
- no-op 权限替换：不写授权 Outbox、不撤销 Session。

## 2026-12-12 后续 Hosted 验收进展

- Backend main Run `48827071212`：
  - Unit tests Job `150146262075`：`SUCCESS`；包含单元测试、OneVue model Agent tests、WAL retention regression 和诊断发布步骤。
  - Alert adapter security smoke Job `150146262727`：`SUCCESS`；`Alert adapter and render smoke`、`Publish alert smoke result`、`Preserve alert diagnostics` 均为成功。
  - PostgreSQL integration tests Job `150146262697`：已从 `QUEUED` 进入 `IN_PROGRESS`，当前可见步骤仍处于 `Set up job`；尚未看到测试命令步骤，日志下载返回 `BlobNotFound`。因此不能认定 PostgreSQL IT 已执行或通过。
- Alert smoke 的原始日志显示，测试结果发布后上传 Artifact 遇到 GitHub Actions storage quota exceeded；Job 最终仍为 `SUCCESS`。这表示检查步骤通过，但本次 Artifact 上传没有成功，诊断文件不可依赖该 Artifact 获取。
- 以上状态均属于 Hosted Actions；Local Runner 仍为 `NOT_RUN`。本次成功项不覆盖 RBAC 权限替换与成员替换双向 PostgreSQL 竞态测试缺口。

## 2026-12-12 PostgreSQL 专项套件最新进展

Backend Run `48827071212` / PostgreSQL Job `150146262697` 的后续步骤已刷新：
- `Flyway empty/upgrade IT`：SUCCESS
- `Ollama model lifecycle PostgreSQL IT`：SUCCESS
- `Auth persistence and MFA concurrency IT`：SUCCESS
- `Tenant role isolation IT`：SUCCESS
- `PostgreSQL routing IT`：SUCCESS
- `RBAC 用户授权 PostgreSQL 集成测试`：SUCCESS
- `RBAC 角色授权与认证版本 Outbox 同事务 PostgreSQL 集成测试`：SUCCESS
- `RBAC 机构授权 PostgreSQL 集成测试`：SUCCESS
- `RBAC 菜单数据策略 PostgreSQL 集成测试`：SUCCESS
- `授权版本 Outbox PostgreSQL 状态机集成测试`：SUCCESS
- `授权版本 Outbox R2DBC 仓储 PostgreSQL 并发集成测试`：SUCCESS
- `授权版本 Outbox Worker PostgreSQL + Redis 故障恢复集成测试`：SUCCESS
- `权限仓储行锁 PostgreSQL 并发集成测试`：IN_PROGRESS（当前活动步骤）。
- 即使行锁套件通过，也需核对其测试体是否真实交错执行生产 `assignPermissionsAndReportChange` 与 `assignUsers`；单纯证明同一行锁互斥不足以替代双向业务竞态、Outbox成员集合和回滚断言。
- 以上只记录当前已完成的CI步骤；不得外推为所有RBAC链路或角色成员双向竞态已通过。Local Runner仍为NOT_RUN。

## 2026-12-12 PostgreSQL Job 启动后进展

- Backend main Run `48827071212` 的 PostgreSQL integration tests Job `150146262697` 已由仅有 `Set up job` 的状态推进到 53 个可见步骤。
- 已成功完成：Job setup、checkout、PostgreSQL suite coverage 检查、Runner/Docker diagnostics、run-scoped Compose 清理、CI dependencies 启动、动态端口导出、文件存储 fixture 准备、Java setup、空数据库核验、初始 schema 初始化。
- 后续刷新时，第 14 步 `Apply remaining schema migrations to onevue_it_ci` 已 `SUCCESS`，第 15 步 `Seed built-in admin role for empty Flyway database` 已 `SUCCESS`；第 16 步 `Flyway empty/upgrade IT` 已进入 `IN_PROGRESS`。因此数据库迁移与管理员种子准备已通过，Flyway 集成测试正在执行。
- 后续待执行步骤明确列出 RBAC 用户授权、角色授权与认证版本 Outbox 同事务、机构授权、菜单数据策略、Outbox 状态机与仓储并发、Worker 故障恢复、权限仓储行锁并发等 PostgreSQL suites。当前 Flyway IT 正在运行，这些 RBAC suites 仍处于 `PENDING`，不能据此声称 RBAC 竞态已通过。
- Job 日志下载仍返回 `BlobNotFound`；以可见的 GitHub Job step 状态作为当前证据，不推断迁移成功。
- 同一 Run 的 Unit tests 与 Alert adapter security smoke 均为 `SUCCESS`；Admin 功能 Job 仍 `QUEUED`；Ops 四个旧 Job 仍 `FAIL` 且缺少步骤证据。Local Runner 仍为 `NOT_RUN`。

## 执行与验收门禁

- 必须使用两个独立 PostgreSQL 事务/连接；不能以 Mockito 或线程启动顺序代替数据库锁等待证据。
- 必须观测 PostgreSQL 锁等待事件，不能只用 latch 推断事务阻塞。
- 必须捕获 Outbox Producer 实际收到的用户集合，并与数据库成员快照核对。
- 记录精确 Git SHA、命令、退出码、测试数、失败数、错误数、跳过数和日志位置。
- Hosted Actions 与 Local Runner 分开记录；未执行为 `NOT_RUN`，排队为 `QUEUED`，不得标记 PASS。
- 2026-12-12 后续复核：main Run `48827071212` 的 Unit tests Job `150146262075` 已完成 `SUCCESS`，其中 `Run unit tests`、`OneVue model Agent tests`、`WAL retention regression` 及诊断摘要发布步骤均为 `SUCCESS`；这只证明该 Run 的单元测试 Job 通过，不代表整条工作流通过。
- 同一 Run 的 PostgreSQL integration tests Job `150146262697` 与 Alert adapter security smoke Job `150146262727` 仍为 `QUEUED`，因此本节所述真实 RBAC 双向并发 PostgreSQL IT 尚未获得该轮执行证据。
- Hosted Run 当前没有可用 artifacts；Job logs 请求返回 `BlobNotFound`，步骤状态可见但不能补造测试数量或日志路径。
- Local Runner 未接入，状态 `NOT_RUN`。

## 相关 Provider 迁移独立缺口

同一审查还确认 `onevue-ai-config/.../ProviderMigrationExecutor.java` 的生产 `migrate()` 仍执行全量 `SELECT -> all() -> collectList() -> migrateSnapshot(List)`。分页读取和 Repeatable Read 摘要属于辅助方法，尚未接入生产入口。Provider 迁移应另立代码切片，不与本 RBAC 测试变更混合。
