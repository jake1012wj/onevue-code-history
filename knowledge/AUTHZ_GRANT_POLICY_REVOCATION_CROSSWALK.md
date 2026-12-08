# Grant、Policy 与授权撤权事件交叉矩阵

- 状态：DRAFT / REVIEW_REQUIRED
- 关联：Backend #1555、#1558、#1559；Code History 统一授权 PR #23
- 目的：把 Permission-Based Grant、Policy-Based PBAC、ABAC 属性变更与 Token/Session/缓存撤权关联起来。
- 限制：本文件是实施设计，不代表 Outbox 或运行时代码已经完成。

## 1. 核心原则

授权变化不仅是“策略缓存失效”。任何可能改变主体有效权限、租户上下文、资源范围、字段权限或可信属性的写操作，都必须形成可追踪的授权版本变化。

- 数据库授权状态是权威源；Redis 只作可重建投影。
- 授权数据变更、权威版本递增、Outbox 事件必须同一数据库事务提交。
- Outbox 消费者必须幂等、可重试、可恢复，并以单调版本/CAS 防止旧事件覆盖新状态。
- BFF Session 撤销与 Bearer JWT 撤权是不同机制，必须分别定义覆盖范围。
- File delegated Token 是独立受限凭证，不能用普通 JWT 的 authVersion 规则简单替代。
- Outbox 最终一致性不等于瞬时撤权；严格即时撤权必须有在线权威版本校验或等价强一致机制。

## 2. 事件到安全对象映射

| 变更事件 | 受影响对象 | 权威版本/事件 | 旧凭证影响 | 必须覆盖的验证 |
| --- | --- | --- | --- | --- |
| 用户角色分配/撤销 | USER Grant、角色集合 | 用户授权版本 + Outbox | 旧 JWT 中 roles/permissions 失效 | assignRoles 成功/回滚/并发 |
| 用户数据范围保存 | USER 属性/数据范围 | 用户授权版本 + Outbox | 旧列表/详情/导出访问受限 | saveUserDataPermissions 事务性 |
| 角色权限码变更 | ROLE Grant | 受影响用户版本或角色版本策略 | 角色成员旧授权失效 | 大量成员、分页、失败重试 |
| 角色 dataScope/bizScope/fieldPermissions 变更 | ROLE Policy/Grant obligations | 角色 revision + 受影响主体授权版本策略 | 旧行/字段范围不能继续生效 | 角色多成员、跨租户 |
| 用户租户成员关系新增/停用/退出 | TENANT Membership | 用户/租户成员授权版本 | 目标租户旧 token/session 失效 | tenantId 缺失、切租户、停用 |
| GLOBAL/TENANT 角色分配变化 | Role Binding | 主体与租户作用域版本 | 不能沿用旧租户权限快照 | 混合角色、平台管理员 |
| 用户禁用/删除/锁定/密码安全事件 | Identity | Identity/Auth revision | 所有普通凭证按策略失效 | 已签发 JWT、BFF session |
| Policy 发布/回滚 | Policy revision | Policy Outbox event | 使用旧策略快照的缓存失效 | 多实例版本一致、回滚单调性 |
| ABAC 可信属性变更 | Attribute revision | 属性源版本/Outbox | 旧决策缓存失效 | 属性来源、TTL、过期 |
| 服务身份/委托授权变更 | SERVICE/DELEGATION Grant | 服务身份/Grant revision | 服务 Token/任务凭证失效 | audience、scope、资源绑定、jti |

说明：版本粒度（user-global、tenant-scoped、role revision、policy revision）必须明确组合。不能简单假设每个事件只 bump 单一 user authVersion，也不能为了避免复杂性而漏撤权。

## 3. 版本模型建议

逻辑上至少区分：
- identity_revision：主体身份状态；
- subject_auth_revision：主体有效授权集合；
- tenant_membership_revision：主体在目标租户中的成员关系；
- role_revision：角色授权配置；
- grant_revision：授予关系集合；
- policy_revision：已发布策略集合；
- attribute_revision：可信属性源状态。

第一阶段可以继续使用现有 user-global authVersion 作为普通 JWT 兼容字段，但必须明确其会造成跨租户过度撤权的影响；后续是否拆分 tenant-scoped 版本必须单独评审迁移兼容。多版本不能导致检查遗漏：PEP/PDP 必须能确定本次决策读取的版本集合。

## 4. 事务写入契约

授权变更事务建议遵循：
1. 验证调用者管理权限和目标主体/租户边界。
2. 锁定或使用乐观版本控制读取当前授权关系。
3. 校验目标 Grant/Role/Policy 集合完整性。
4. 写入授权关系或策略发布记录。
5. 递增权威 revision。
6. 写入 Outbox event，包含 eventId、aggregateType、aggregateId、revision、eventType、发生时间和最小必要元数据。
7. 同事务提交；任一步失败整体回滚。

Outbox payload 不包含 JWT、密码、敏感属性明文或完整用户数据。消费者使用 eventId 幂等，并拒绝 revision 小于等于已投影版本的事件。

## 5. 投影、缓存与恢复

- Redis Key 必须包含明确聚合类型/ID/版本语义。
- 使用 CAS 或 Lua 原子比较版本并更新；禁止无条件 SET 覆盖较新版本。
- 消费者使用租约、重试、退避、死信/人工恢复流程。
- Redis 清空后可从 DB 权威版本和 Outbox checkpoint 重建。
- Redis miss 不能默认放行；Gateway 应在线回源 DB 或 fail-closed，并定义可用性预算。
- 多实例发布/撤权时，观测投影延迟和版本落后。

## 6. 凭证分域

### 普通用户 JWT
- 必须验证签名、issuer、audience、subject、tenant、auth revision。
- 新签发 Token 必须带约定版本 claim；缺 claim 的历史 Token 仅在明确迁移 allowlist 与截止时间内兼容。
- 对每种授权变更明确是否要求即时失效或短 TTL 最终失效。
- Redis miss、DB 回源失败、版本未知均不得静默放行。

### BFF Session
- 独立维护 session revoke 状态、版本或会话列表。
- 角色/授权变化时必须明确是否撤销全部会话或只撤销目标租户会话。
- 删除 Session 不等于已签发 Bearer JWT 已失效。

### File delegated Token
- 签名验证后必须检查专用 audience（onevue-file）、精确 purpose allowlist、scope、execution/asset 资源绑定、短 TTL 与 jti 单次消费。
- 未知 purpose 拒绝；一次性凭证消费需原子化。
- 不能把 File delegated Token 当成普通 JWT 缺少 authVersion 的一般例外。

### 服务身份与异步任务
- service subject 与 user subject 分离。
- 任务执行时重新解析当前 Grant/Policy 或携带可验证的版本快照；不能永久信任任务创建时权限。
- 任务取消、服务身份撤权、租户成员停用必须影响待执行和重试任务。

## 7. 授权决策缓存键

决策缓存至少考虑：
- subject ID/type + tenant ID；
- resource type/ID + action；
- subject/tenant/role/grant/policy/attribute revisions；
- 资源 owner/status/classification revision；
- 环境属性 TTL 和认证强度；
- obligations 版本。

缺少任何影响决策的版本时不得缓存为 ALLOW。缓存 TTL 不得代替撤权机制；高风险操作可禁用决策缓存或要求在线强一致校验。

## 8. 端到端撤权测试矩阵

- assignRoles 变更后旧 JWT、BFF session、导航缓存和服务端数据访问；
- saveUserDataPermissions 收紧后列表、count、详情、导出、批量；
- assignRolePermissions 大成员集、分批处理、消费者中断、重复事件；
- role scope 与 field permission 变化后的旧查询/导出；
- 用户退出/停用租户成员关系后该 tenant 的访问；
- Policy 发布、回滚、并发版本和多实例缓存；
- Redis key 缺失、Redis 重启、Outbox 延迟、DB 回源失败；
- 跨租户切换、GLOBAL/TENANT 混合角色；
- File delegated Token purpose 伪造、资源错绑、重复 jti；
- 异步任务延迟执行时授权已被撤销。

## 9. 与 #1559 的缺口映射

| 已知缺口 | 设计补充 | 代码实施仍需完成 |
| --- | --- | --- |
| assignRoles 未见 authVersion bump | USER Grant 变更事务契约 | 是 |
| saveUserDataPermissions 未见 bump/revoke，事务边界待核 | 数据范围变更同事务写 revision + Outbox | 是 |
| assignRolePermissions 先写后逐个 revoke | ROLE revision/Outbox + 幂等消费者 | 是 |
| AuthVersionStore set 与 bump 独立 Redis 操作 | DB 权威版本 + Redis 单调 CAS 投影 | 是 |
| Gateway Redis miss 返回 401，无 DB recovery | DB 回源或明确 fail-closed 与重建 | 是 |
| 普通 JWT 缺 claim 当前有兼容放行 | Token 类型/历史版本迁移 allowlist | 是 |
| File delegated Token 不带 authVersion | 专用 audience/purpose/scope/资源绑定 | 保留独立验证链 |
| user-global 粒度可能跨租户过度撤权 | 第一阶段保留兼容，后续粒度评审 | 是 |

## 10. 退出条件

- 每类授权写入入口都有事务、版本、Outbox、缓存与凭证影响矩阵。
- Outbox schema、锁策略、租约、重试、CAS、重建流程完成代码级设计评审。
- 普通 JWT、BFF Session、File delegated Token、服务身份各有独立验证契约。
- 即时撤权与最终一致撤权有明确 SLO、威胁模型和业务批准。
- 真实实现通过本地可信 Runner，记录精确 SHA、命令、退出码、测试数和日志。
- 本文档不表示任何代码修复已完成；当前代码验收状态仍由 #1559 记录。


## 11. 2026-12-09 Backend main 源码复核补充

本节基于当前重新读取的 Backend main：`42d49971297a056982a6da7c131c3042caf4f61f`。文件 Blob SHA 与定位如下；这是源码静态复核，不是测试执行结果。

| 文件 | Blob SHA | 复核位置 | 结果 |
| --- | --- | --- | --- |
| `AdminServiceImpl.java` | `e3c431d8db015418126990ab7830c4f496154038` | 1507–1520 | `saveUserDataPermissions` 删除并重建用户范围，当前方法体未见 `@Transactional`、authVersion bump 或 session revoke |
| `AdminServiceImpl.java` | 同上 | 3814–3824 | `assignRolePermissions` 先保存角色权限，再逐用户 `sessionRevoker.revokeAll`；未见事务包围该方法，仍有写入与撤销分离风险 |
| `AdminServiceImpl.java` | 同上 | 3854–3890 | `assignRoles` 有 `@Transactional` 并校验角色 scope，最终执行 `replaceRoles`；方法链未见 authVersion bump 或 session revoke |
| `AuthVersionStore.java` | `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e` | 10–17 | Redis `set` 直接覆盖，`bump` 独立 INCR；无 DB revision 参数、Outbox eventId 或 CAS |
| `AuthVersionFilter.java` | `9a229a324d80c1d272849e604f28fec072305b05` | 37–45 | 普通认证 Token 缺少 authVersion 或 userId 时返回 true；Redis key miss 通过 `defaultIfEmpty(false)` 拒绝 |
| `AuthVersionFilter.java` | 同上 | 47–54 | 校验失败返回 401；未见 DB 权威版本回源 |

### 本轮复核结论

1. #1559 仍然是 P0 运行时代码缺口；设计文档合并/存在于 main 不代表实现修复。
2. `assignRoles` 的数据库角色替换已有事务边界，但授权版本失效仍未在该方法链中体现。
3. `saveUserDataPermissions` 的删除+重建链需要先补事务一致性，再与 revision/Outbox 原子提交；不能先独立 bump Redis。
4. `assignRolePermissions` 应优先将角色权限变更和受影响角色 revision/Outbox 事件原子化；避免在数据库提交后依赖逐用户同步撤销来保证 JWT 失效。
5. Gateway 缺 claim 放行与 Redis miss 拒绝并存，必须通过 Token 类型/历史 Token 迁移契约解决，不能简单改成“所有缺 claim 都拒绝”或“Redis miss 默认放行”。

### 本轮验收状态

- 源码静态复核：已完成，证据绑定 Backend main SHA `42d49971297a056982a6da7c131c3042caf4f61f`。
- 代码修改：未执行。
- 构建、单元、集成、API、E2E：NOT_RUN。
- 生产授权行为：未改变。
