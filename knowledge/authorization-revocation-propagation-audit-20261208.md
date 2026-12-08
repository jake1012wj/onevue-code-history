# 授权撤权传播第四轮核查：角色分配与数据权限变更（2026-12-08）

> Backend main：`18c1042f4147dda3125abba8f5db9edc08a4d699`。本轮静态读取 AuthServiceImpl、TokenServiceImpl、AuthVersionStore、AuthVersionFilter、AdminServiceImpl、InternalSessionController、AuthSessionRevoker 及四个租户过滤器；未执行构建/测试。

## 1. 认证版本链路现状

### JWT 读取与签发
- `AuthServiceImpl.authenticate` 和 `authenticateExternal` 从用户数据库记录读取 authVersion，null 时按 1L 填入 LoginUser。
- `TokenServiceImpl.generateToken` 将 authVersion 写入 JWT claim。
- 认证上下文中的 roles、permissions 同样从数据库按所选 tenantId 查询后写入 JWT。

### Redis 版本写入
- `AuthVersionStore` 提供 set(userId, version) 和 bump(userId)，key 为 `onevue:auth:user:auth-version:{userId}`。
- Gateway `AuthVersionFilter` 对 JWT 携带 authVersion/userId 的请求直接读取相同 Redis key 比较；缺少 Redis key 时拒绝。
- 本轮已读取的 AuthServiceImpl、TokenServiceImpl、AdminServiceImpl 中未看到 AuthVersionStore.set/bump 或 UserRepository.bumpAuthVersion 的直接调用。仍需全仓调用图确认，当前标记为 NOT_VERIFIED，不能据此断言整个仓库完全无人调用。
- 形成待确认的双版本源风险：JWT claim 从数据库 auth_version 读取，而 Gateway 当前值来自 Redis；需要证明 DB/Redis 初始化、递增、故障恢复和多实例一致性。

## 2. BFF 会话撤销链路

- AdminServiceImpl 注入 SessionRevoker。
- AuthSessionRevoker 通过内部 WebClient DELETE `/internal/session/user/{userId}`，使用 X-Internal-Token；超时或非成功响应转换为 ADMIN-SESSION-REVOKE-FAILED。
- InternalSessionController 验证内部令牌后调用 AuthSessionStore.deleteAllByUserId。
- 用户停用、删除、重置密码、本人改密会先 revokeAll；撤销失败时不继续敏感写入（fail-closed）。
- 角色权限码更新路径先写入 role_permission，再枚举该角色用户并逐个 revokeAll。该流程不是原子事务：若部分用户撤销失败，权限数据已更新，可能出现部分旧会话尚存。
- 用户角色关联更新路径 assignRoles 只执行事务内 DELETE + INSERT，没有调用 revokeAll。
- 用户级数据权限 saveUserDataPermissions 只替换 onevue_user_data_scope，未看到 revokeAll 或 authVersion 递增。

## 3. 本轮确认的撤权覆盖差异

| 变更类型 | 当前可见处理 | 风险/待核查 |
|---|---|---|
| 用户停用 | revokeAll 后更新用户状态 | 会话撤销覆盖 BFF；普通 JWT 是否另有版本拒绝需核实 |
| 用户删除/移除租户成员 | revokeAll 后删成员关系 | 需核实同一用户其他租户会话和跨租户 token 影响 |
| 重置密码/本人改密 | revokeAll 后保存密码 | 需核实所有 JWT 访问是否被撤销 |
| 角色权限码变更 | 更新后逐用户 revokeAll | 非原子；部分失败可能留下旧会话 |
| 用户角色分配/撤销 | 事务替换 user_role | 当前方法未调用 revokeAll/authVersion bump，旧 JWT 中 roles/permissions 可能继续生效直到过期 |
| 用户级数据范围变更 | 替换 user_data_scope | 未看到撤权/版本递增；若有缓存或 JWT 快照可能不及时生效 |
| 角色 dataScope/bizScope/fieldPermissions 修改 | RoleService 更新角色字段 | 本轮未证实对角色成员批量撤权或策略版本失效 |

## 4. 租户上下文跨模块差异

- System TenantContextWebFilter：JWT tenantId 默认值；普通用户不能传 X-Tenant-Id；平台管理员可切换启用租户。
- AI Core AiTenantContextWebFilter：缺少 tenantId 时直接继续过滤链；要求非负 tenantId，0 仅平台管理员可用；普通用户不能切换。
- AI Dev AiDevTenantContextWebFilter：tenantId/userId 缺失直接 403；tenantId=0 仅平台管理员；平台管理员可切换启用租户；额外把 Authorization header 放入 Reactor Context 的 AI Dev 请求上下文。
- File FileTenantContextWebFilter：具有委托 AI 资产 Token 的 purpose/jti/执行/资产绑定和单次消费逻辑；文件域路径拒绝 X-Tenant-Id 切换；普通业务路径使用 JWT tenantId。
- 差异的目标安全语义尚未统一成公共契约；AI Core 对缺失 tenantId 继续链路是明显需要重点核查的 fail-closed 差异，不能在未看后续服务约束前直接认定漏洞或安全。

## 5. P0/P1 处置建议

1. 用户角色分配、用户级数据权限变更、角色范围字段变更应有明确撤权传播：撤销目标租户会话、递增有效授权版本，或采用可靠的短期授权快照/策略版本校验。
2. 角色权限码变更不能只在数据写入后逐个踢会话；需要设计事务 outbox/待处理撤权记录或版本先行机制，避免部分撤权失败。
3. 明确 BFF session revoke 和普通 Bearer JWT authVersion 是两套机制；不能用删除 BFF session 代替撤销已签发 JWT。
4. 明确 user authVersion 是全局版本还是 tenant-scoped 版本。当前 key 只按 userId，不区分 tenantId；角色/权限却按 tenantId 读取，需评估是否过度撤销或遗漏。
5. DB auth_version 与 Redis auth-version key 必须有单一权威源和原子更新/重建策略。
6. 所有授权变化都必须保证变更提交与撤权动作之间没有可利用窗口；失败策略需要有持久化重试和监控。

## 6. 状态
- 静态源码发现：完成本轮抽样。
- 全仓 AuthVersionStore / bumpAuthVersion 引用清单：NOT_VERIFIED。
- 角色分配和用户数据权限变更旧 Token 可访问性：NOT_RUN。
- BFF session 与普通 JWT 联合撤权测试：NOT_RUN。
- Redis/DB 故障恢复、多实例一致性：NOT_RUN。
- System/AI/File 租户策略独立安全审查：NOT_RUN。
- Phase 0 不退出；不切换生产 PDP/PEP，不删除 RBAC 表。