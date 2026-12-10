# 角色管理

- feature_key: `system.role-management`
- menu: 角色管理
- path: `/system/role`
- component: `system/RolePage` / React `RolePage`
- permission: `system:role:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理平台/租户角色及其菜单权限、操作权限和数据范围。

## 功能边界
平台 GLOBAL ADMIN、租户 OWNER/ADMIN、普通成员角色具有不同作用域；不可仅凭角色名称推断跨租户权限。

## 验收
角色 CRUD、系统内置角色保护、角色菜单授权、按钮/接口权限授权、数据范围、租户隔离、角色删除约束、权限缓存刷新和审计。

## 待核实
完整表单字段、角色类型矩阵、API DTO 和当前授权页面操作。

## 2026-12-10 框架调整开发基线

专项计划：`knowledge/authorization-priority-execution-plan-20261210.md`。本契约是角色领域开发依据；历史验收分支中的页面、接口和测试实现仅作为缺陷/场景来源，不作为当前设计依据。

### 角色作用域
- GLOBAL 角色和 TENANT 角色必须按服务端角色作用域、租户归属及成员关系判断，不得仅凭名称或客户端传入 tenantId 判断。
- 平台管理员跨租户操作必须走明确的 platform-admin 授权路径并审计；普通租户管理员不得通过猜测 ID 访问其他租户资源。
- 角色范围、菜单授权、按钮/权限码、组织范围、数据范围和字段权限属于不同授权维度；不得因 UI 树形展示而合并成同一数据模型。
- 用户级 `onevue_user_data_scope` 不得混入角色授权命令。

### 授权编辑与写入约束
- RolePage 复用现有角色资源树 GET 与缓存/并发请求合并能力；不得重复开发等价 GET。
- 目标编辑流程区分资源目录与角色 grants snapshot；保存时采用带 expectedRevision 的版本化命令，服务端全量预校验后在单一事务中原子写入。
- 非法资源、跨租户资源、未知权限码、禁用资源和不合法父子关系必须整笔拒绝，不得过滤非法项后继续成功。
- revision 冲突必须返回稳定冲突语义（预期 409）；前端保留输入并提示重新加载，不得静默覆盖。
- 旧授权写入 API 在迁移期保留兼容，委托同一领域服务，避免新旧路径语义分叉。
- DB 事务内禁止远程 Session revoke/cache side effect；事务提交后执行。提交后撤权失败必须有持久化重试、幂等、告警/补偿设计，不能以 API 报错掩盖已经提交的授权变更。

### 关键状态与风险
- `menuDataPolicy` 当前属于菜单配置摘要，状态为 `MENU_CONFIGURATION_ONLY_NOT_ENFORCED`；它不是角色数据范围的替代物，也不能作为生产查询过滤已生效的证据。
- authVersion/Outbox/Worker/Gateway 的撤权闭环需以精确 SHA、事务边界和真实 PostgreSQL + Redis + Gateway 证据验证；静态代码审查不等于端到端通过。
- RBAC → ABAC 采用渐进迁移：先完成 Phase 0 全量盘点与 RBAC 兼容语义，再进行 PDP、Shadow Decision，最后按资源域灰度 PEP。不得跳过 Shadow 阶段直接改变生产授权行为。

### 开发与验收顺序
1. 核实角色表、关联表、租户字段、软删除字段、Flyway 迁移和 Repository 入口。
2. 建立角色作用域与授权维度矩阵，逐项映射 Controller → Service → Repository。
3. 完成版本化原子授权命令设计、事务边界审查、审计和提交后撤权补偿。
4. 覆盖 GLOBAL/TENANT、多角色、禁用/重复角色、空集合、跨租户、非法 ID、revision 冲突、失败回滚和缓存刷新。
5. 所有 API 注释必须列出真实调用位置；无法从源码核实的调用方标记待核实。

本地 Runner 未执行的检查标记 NOT_RUN；证据不足标记 NOT_VERIFIED，不得将旧分支 PASS 沿用到当前 SHA。
