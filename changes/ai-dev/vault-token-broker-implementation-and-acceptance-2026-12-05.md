# AI Dev / AI Studio Vault Token Broker 实施拆解与验收矩阵

状态：实施设计与验收计划；不是已实现代码，也不是生产 Vault 隔离通过证明。

关联基线：
- Backend 主线安全契约：`doc/security/VAULT_TOKEN_BROKER_CONTRACT.md`
- Backend 已有边界：`PlatformSecretResolver`、`VaultKvV2PlatformSecretResolver`、`VaultTokenProvider` / `VaultScopedToken`。
- 当前部署门禁：`onevue.secret.vault.enabled=false`。
- AI Studio 与 AI Dev 是两个独立 purpose；不能通过同一个宽权限 token 或客户端参数切换。

## 1. 目标与非目标

目标是让 Backend 在处理平台 SecretRef 时，使用可信工作负载身份换取短时、租户与 purpose 双重隔离的 Vault KV v2 只读 token。应用层的 tenant context、SecretRef owner/version 校验仍然是第一道授权；Vault policy 是第二道强制边界。

本阶段不把 Vault token broker 当作普通配置 CRUD，不接受浏览器/HTTP 请求直接传入 tenant、purpose、policy、Vault role 或 token。也不允许 Git Provider、MCP、Plugin 通过旁路自行获取 Vault token。

## 2. 推荐组件边界

1. **Backend Secret Adapter**
   - 从已认证请求的 `TenantContext.requireTenantId()` 取得 tenant。
   - 从服务端调用点固定 purpose：`AI_STUDIO_MODEL_PROVIDER` 或 `AI_DEV_MODEL_PROVIDER`。
   - 校验 SecretRef 的 tenant、owner、purpose、不可变版本后，调用 `PlatformSecretResolver`。
   - 不接受调用方传入的 Vault path、policy 名称或 token。

2. **Workload Identity Client**
   - 只使用部署平台提供的身份材料（例如 Kubernetes projected service-account token，或云平台 workload identity）。
   - 身份材料仅发往固定 broker audience；不写日志、不进入普通业务 DTO。
   - 不以 `X-Tenant-Id`、请求 body、仓库 URL 或 SecretRef 字符串作为 workload 身份证明。

3. **Trusted Token Broker**
   - 验证签名、issuer、audience、subject、service account/workload、有效期和重放约束。
   - 使用服务端维护的 workload-to-tenant 授权映射确定 tenant；请求参数中的 tenant 只能作为待比较值，不能成为身份来源。
   - purpose 必须由经过授权的服务端调用上下文选择，并在 broker 侧再次做 allowlist 与 workload-purpose 授权。
   - 生成严格限定到单个 tenant + 单个 purpose 的短期 Vault token；最大 TTL 15 分钟。
   - broker 的 Vault 凭据与运行时业务 token 分离；只有 broker 身份可以执行受控 token 签发，业务 workload 不拥有 token-create、policy 管理或宽范围 KV 权限。
   - 返回 token envelope 前，验证 Vault 实际签发结果的 accessor/TTL/policies（按部署的 Vault API 能力实现）；不能只回显客户端传入的 scope。

4. **Vault**
   - token policy 只允许读取精确路径：`secret/data/onevue/tenants/<tenant>/<purpose>/*`。
   - 禁止 list、metadata list、write、delete、sudo、token creation、policy management。
   - 不授予 `secret/data/onevue/tenants/*` 等跨租户通配路径。
   - token TTL、max TTL 与可撤销性由 Vault 强制执行，不以 Java envelope 的 `expiresAt` 代替。

## 3. 关键协议约束

建议 broker 请求至少包含：
- `audience`：固定服务端常量；
- `workloadIdentityToken`：部署平台签发的短期身份材料；
- `requestedPurpose`：仅限两个 server-owned purpose；
- `correlationId`：随机追踪 ID，不包含 secret 或 token。

Broker 从已验证身份映射中解析 tenant，并返回：
- `accessToken`：仅在内存中短暂持有；
- `tenantId`、`purpose`：由 broker 侧解析并签发；
- `expiresAt`、`issuedAt`；
- `policyFingerprint`：broker 根据实际生效 policy 计算的审计指纹；
- `tokenAccessor`：仅用于撤销/审计，不是 token 本身。

Backend 必须比较返回 tenant/purpose 与当前 Reactor tenant、固定 purpose；校验剩余 TTL 不超过 15 分钟且有足够的最小剩余有效期。任何缺失、scope mismatch、超时、签名/身份验证失败、policy fingerprint mismatch 均 fail closed。不要在日志、异常、trace tag、metrics label 或审计事件中记录 token、SecretRef 原文或 secret value。

**注意：** 上述字段是协议设计建议，不代表当前仓库已有这些 DTO、broker endpoint 或密码学校验实现。最终字段与认证机制须结合部署平台确定。

## 4. 防止跨域与重放

- Workload identity 的 issuer、audience、subject、namespace、service account 必须精确 allowlist；不能仅验证 JWT 可解码。
- Broker 将 workload subject 映射到允许的 tenant 集合与 purpose 集合；tenant/purpose 不从调用者声明中直接采信。
- AI Studio workload 不能请求 AI Dev purpose；AI Dev workload 不能请求 AI Studio purpose，除非显式、可审计地配置双域授权。
- Broker 请求必须短时有效并具备 nonce/jti 重放检测；重放缓存按 workload identity 维度隔离。
- Token 不跨 tenant/purpose 缓存；如需连接复用，必须证明缓存键至少包含 workload identity、tenant、purpose、policy fingerprint，且不超过 token TTL。
- SecretRef 的 immutable version 继续由 Backend resolver 固定传递；token broker 不负责选择或升级 secret version。

## 5. 分阶段实施顺序

### 阶段 A：先补可测试的契约（不启用 Vault）
- 为 workload identity verifier、tenant mapping、purpose authorizer、Vault token issuer、audit sink 定义窄接口。
- 将 broker client 与 Vault SDK/HTTP 适配层分离，避免业务代码直接构造 Vault token。
- 对所有拒绝路径建立单元测试；默认拒绝未知 issuer/audience/subject/purpose。
- 保持 Vault feature flag 关闭，现有 resolver 缺少 provider 时继续明确失败。

### 阶段 B：接入可信 workload identity
- 在目标部署环境配置真实身份签发与 broker audience。
- 验证 token 签名、issuer、audience、过期时间、subject、nonce/jti。
- 通过服务端授权映射得到 tenant 与允许的 purpose；禁止信任伪造 header/body。
- 将身份材料和 broker 凭据放入受控 secret mount / workload identity 流程，不写入配置数据库。

### 阶段 C：实现最小权限 Vault token 签发
- broker 使用独立身份完成受控签发；业务 workload 无 token-create 权限。
- 由 broker 根据已验证 tenant/purpose 生成不可由客户端覆盖的 policy。
- 对签发 token 执行 read-only canary 与 capability 检查；验证实际 TTL、policy 与 accessor。
- 接入 revoke、过期处理和审计事件；失败时不降级到共享 token。

### 阶段 D：双应用隔离与灰度验收
- 先在隔离的 disposable Vault namespace / policy 中运行自动化集成测试。
- AI Studio、AI Dev 分别灰度；每个 purpose 独立 workload identity 和 policy。
- 完成审计回读、撤销演练和部署回滚演练后，才讨论打开 feature flag。

## 6. 必须通过的验收矩阵

| 场景 | 操作 | 预期结果 |
|---|---|---|
| Tenant A/B | A token 读取 B 路径 | Vault deny |
| Purpose 隔离 | AI Studio token 读取 AI Dev 路径 | Vault deny |
| 反向隔离 | AI Dev token 读取 AI Studio 路径 | Vault deny |
| 请求伪造 | 篡改 tenant header/body | broker tenant 不变或请求拒绝 |
| Purpose 伪造 | 未授权 workload 请求另一个 purpose | broker deny |
| 身份伪造 | 错误 issuer/audience/subject/signature | broker deny |
| 重放 | 重复使用同一 nonce/jti | 后续请求拒绝 |
| 最小权限 | list/write/delete/sudo/token-create/policy 管理 | Vault deny |
| TTL | 请求 TTL 超过 15 分钟 | broker 截断或拒绝；实际 Vault TTL 不超过 15 分钟 |
| 撤销 | revoke token 后再次读 KV | Vault deny |
| 版本固定 | SecretRef 指定旧版本，新增新版本后读取 | 仍读取指定旧版本 |
| 超时/故障 | broker、Vault、audit sink 不可用 | fail closed；不得退回共享 token |
| 日志脱敏 | 检查应用、broker、Vault audit、trace | 无 token、SecretRef 原文、secret value |
| 启动门禁 | enabled=true 但 provider/broker 未配置 | 启动失败且错误明确 |
| 关闭兼容 | enabled=false 且 broker 未部署 | 不要求 broker；其他模块可正常启动 |

每条集成验收必须记录 tenant/purpose、测试 policy 版本、commit SHA、命令、退出码、原始日志位置和清理结果。只记录 PASS/FAIL 与脱敏关联 ID，不保存 token。

## 7. 与 AI Dev Git Provider 的依赖关系

Git Provider read-only adapter 只能消费已授权的 opaque SecretRef。仓库 locator 是项目元数据，不是授权凭据。执行顺序必须是：

1. TenantContext + project scope 校验；
2. Git connection owner/enabled 状态校验；
3. SecretRef tenant/owner/purpose/version 校验；
4. 通过 broker 取得 purpose 受限 token；
5. 由 provider adapter 使用最小权限凭据执行只读请求；
6. 对结果做分页、字段白名单、审计与脱敏。

不得因 Git Provider adapter 先完成，就把未验收的 Vault token path 或共享凭据作为临时后门。

## 8. 当前状态与门禁

- Backend broker 生产实现：未证实存在；需代码级复核。
- 真实 workload identity exchange：未实现/未验收。
- 真实 Vault policy tenant/purpose 隔离：未验收。
- Token renewal/revocation 与审计 sink：未验收。
- Maven/JUnit 与 disposable Vault integration suite：NOT_RUN。
- Vault feature flag：必须保持 `false`。
- AI Dev Git Provider 的凭据接入：不得绕过本契约。
- 本文档仅建立可执行的设计拆解和验收矩阵，不代表任何运行验收通过。
