# Mobile Refresh Token 原子轮换与失败恢复协议（2026-12-10）

关联 Backend Issue：[ #1600 ](https://github.com/jake1012wj/onevue-webflux/issues/1600)

## 当前源码事实

`MobileLoginController.refresh()` 目前按 GET 旧 token → DEL 旧 token → authenticateExternal → issue 新 token 执行。此顺序存在：
- 认证、authVersion 投影或 JWT 签名失败时，旧 refresh token 已不可用；
- 新 refresh token 与设备 Hash 分开写，可能出现部分成功；
- 并发请求可能同时读取旧 token；
- commit 成功但 HTTP 响应丢失时，客户端无法获知新 refresh token。

PR #1599 已将 Mobile token 签发改为先校验 userId/authVersion，再等待 AuthVersionStore 的单调投影完成；该门禁必须保留。

## 目标状态机

```text
ACTIVE
  └─ reserve(owner, idempotencyKey, ttl) → RESERVED
       ├─ auth/projection/sign failure → ACTIVE (owner-only release or TTL expiry)
       └─ atomic commit(newTokenHash, deviceIndex, encryptedReplay)
            → CONSUMED + NEW_ACTIVE
```

- Reserve 使用 Lua 原子比较旧 Token 的 ACTIVE 状态并设置短租约 owner/fencing token，不删除旧 Token。
- AuthService、AuthVersion projection、JWT 签名均在 Reserve 之后、Commit 之前执行。
- Release 必须校验 owner/fencing token，迟到的旧 owner 不得释放或提交新 owner 的 reservation。
- Commit 使用单个 Lua 脚本原子验证旧 Token、reservation owner、幂等键，然后写入新 token hash、设备索引、幂等响应记录并删除旧 token/reservation。
- 不能用多个 Redis 普通命令模拟原子提交。

## 幂等响应与机密性

只保存新 refresh token 的哈希，无法在客户端响应丢失后重放原 token；不得为解决幂等而明文保存 Refresh Token。

- RefreshRequest 增加必填 idempotencyKey；客户端对同一逻辑操作重试时必须复用。
- 使用独立服务端密钥 AES-GCM 加密完整轮换响应（包括新 refresh token），短 TTL 保存；密文绑定旧 token hash、userId、tenantId、deviceId 和 idempotencyKey。
- 同一个旧 token + 同一个幂等键重试，返回同一响应；不同幂等键只能有一个成功。
- 密钥缺失、长度不合法或无法解密时 fail-closed；禁止回退明文存储。
- 密钥管理需支持环境注入、轮换策略、启动校验和审计；密钥不得进入 Git、日志或错误响应。

## Login / Logout / Kick 一致性

- Login 创建 refresh token hash 与 device index 必须原子提交。
- Logout/Kick 使用 token hash 比对，避免旧设备清理误删同设备新轮换 token。
- 设备索引只能指向当前有效 token；异常恢复任务只能清理过期/悬空索引，不得凭猜测撤销 token。

## 必测矩阵

1. 并发两请求：一个 commit；相同幂等键重放同一响应；不同幂等键返回冲突。
2. AuthService 拒绝、账号/租户失效、身份漂移、缺 authVersion、Redis 投影失败、JWT 签名失败：旧 token 保留。
3. Commit 前 Redis 故障：无新 token/设备索引半成品，旧 token 可继续使用。
4. Commit 成功后 HTTP 响应丢失：相同幂等键重试恢复同一响应。
5. Reservation 过期、owner 迟到、fencing token 阻止旧 owner commit/release。
6. Login/Refresh/Logout/Kick 设备索引一致性。
7. 真实 Redis 多实例并发与故障注入；精确 SHA 运行 Maven/JUnit。

## 实现顺序

- Phase 0：基于 PR #1599 的 AuthVersion 投影版本，完成 key schema、Lua 脚本输入输出、TTL、fencing 与 AES-GCM 密钥设计评审。
- Phase 1：实现 Reserve/Release/Commit Redis adapter + 脚本及单元/真实 Redis 测试。
- Phase 2：将 MobileLoginController.refresh 改为两阶段流程；增加 idempotencyKey API 契约与客户端兼容策略。
- Phase 3：将 login/logout/kick 设备索引写入统一原子协议。
- Phase 4：多实例故障注入、历史 token 兼容、运维和安全文档验收。

## 当前状态

- 这是协议设计与实施门槛，不表示已编码或验收。
- PR #1599：HEAD `189c0022c9c7d687e273badc5b7d5b1c22281df1`。
- Backend CI Run #9688 / ID `48375815449`：精确 head SHA 匹配，workflow SUCCESS。
- Unit Job `148560095508`：`./mvnw -B -ntp test`，2504 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL Job `148560096154`：SUCCESS；汇总 553 tests / 0 failures / 0 errors / 1 skipped；AI Dev 子集 123 tests / 0 failures / 0 errors / 1 skipped。包括 Flyway empty/upgrade、RBAC 用户/机构/菜单策略、AuthVersion Outbox 状态机和仓储并发、Auth Redis 多实例、AI Studio/AI Dev 多个生命周期/Outbox suites。
- 以上 CI 不包含新建 Mobile Controller 专项测试，也不等于 Mobile Refresh Token 两阶段轮换已实现或通过真实 Redis 多实例验收。


## 2026-12-10 实现复核补充：AES-GCM 原语已存在，接线仍未完成

基于 `onevue-webflux@eacf626b933d2ed5bf382423f3197ff23c72f0d6` 的源码复核，修正本设计文档“加密组件待实现”的状态描述：

- 已有 `MobileRefreshReplayCipher`，实现 AES/GCM/NoPadding、随机 12 字节 nonce、128-bit GCM tag、AAD 绑定和 `v1.` 密文前缀。
- 已有 `MobileAuthProperties.rotationReplayEncryptionKey`，运行时要求 Base64 解码为 32 字节；缺失/非法时 encrypt/decrypt 抛错，不做明文回退。
- 已有 `MobileRefreshReplayCipherTest`，覆盖正确 AAD 往返、AAD 篡改、缺失密钥、错误密钥长度。

但以下仍是未完成项，不得从“原语存在”推断为 Phase 2 已交付：

1. `MobileLoginController` 没有注入或调用 Cipher/RotationStore，RefreshRequest 仍没有客户端幂等键，旧 GET→DEL 流程仍在。
2. Cipher 的 `v1.` 是固定版本，当前只读取单一配置密钥；未发现 key ID、多密钥解密环或历史密钥轮换机制。
3. 未发现应用启动阶段对密钥存在性/长度执行 fail-fast 校验；当前校验发生在 encrypt/decrypt 调用时。
4. 尚无 Controller 集成测试证明密文经 Commit 原子保存、Replay 解密并恢复原始响应，也无响应丢失故障注入证据。

因此当前准确状态：**AES-GCM 加密原语与单元测试源码存在；Controller/客户端幂等契约、密钥轮换和启动校验、Redis 实际响应重放及端到端恢复仍未接入/未验收。** 旧设计章节中的密钥轮换与启动校验要求继续保留为 DoD。


## 2026-12-10 Backend main Run #9738 精确 SHA 验收更新

- Backend main HEAD：`608899c194e80187daccdfd7dbf3546e803937c5`。
- Push workflow Run #9738 / ID `48461631244`：workflow `completed / success`。
- Unit tests Job `148872537982`：SUCCESS；`Run unit tests`、AI domain boundary regression tests、WAL retention regression 均 SUCCESS。
- PostgreSQL integration tests Job `148872538483`：SUCCESS。RBAC 用户授权、机构授权、菜单数据策略 PostgreSQL 集成测试，以及授权版本 Outbox PostgreSQL 状态机与 R2DBC 仓储并发集成测试均 SUCCESS。
- 同一 Job 中 `Mobile Refresh Token rotation Redis IT` 步骤（#29）为 SUCCESS。这只证明该工作流中现有该 Redis 集成测试步骤成功；不能推断 MobileLoginController 已接入 RotationStore/Cipher，也不能推断新增的 Controller 两阶段 Reserve/Commit、客户端幂等响应恢复或 Login/Logout/Kick 全写入者一致协议已实现。Issue #1600 必须继续保持 OPEN。
- 其他 AI Studio/AI Dev PostgreSQL 生命周期与 Outbox 集成步骤、Auth Redis session multi-instance IT 亦 SUCCESS。上述结果仅绑定本节精确 main SHA，不可外推到其他分支/提交。
- 本次只读取 GitHub Actions Job/Step 状态；没有运行本地 Maven，也没有新增测试。

## 2026-12-10：Run #9738 Job/Step 级状态复核

重新读取 Run #9738（ID `48461631244`）的 Jobs API，确认其全部三个 Job 均已 completed / success：
- Unit tests Job `148872537982`：SUCCESS，包含 `Run unit tests`、AI domain boundary regression、WAL retention regression。
- PostgreSQL integration tests Job `148872538483`：SUCCESS；Flyway empty/upgrade、Auth persistence/MFA concurrency、tenant isolation、RBAC 用户/机构/菜单策略、AuthVersion Outbox 状态机与 R2DBC 仓储并发、权限仓储行锁并发、Auth Redis 多实例与 limiter、Mobile Refresh Token rotation Redis IT，以及 AI Studio/AI Dev 生命周期与 Outbox suites 均 SUCCESS。
- Alert adapter security smoke Job `148872538627`：SUCCESS。
- 精确 source SHA：`608899c194e80187daccdfd7dbf3546e803937c5`。

重要边界：本 Run 的 Mobile Refresh Token rotation Redis IT SUCCESS 仅覆盖 RotationStore 当前集成测试；不证明 MobileLoginController 已接入 RotationStore/Cipher，不证明 HTTP 幂等键客户端契约、响应丢失恢复、Login/Logout/Kick/Devices 全写入者统一原子协议已完成。Issue #1600 保持 OPEN。没有重复运行测试。


## 2026-12-10 最新源码复核：Replay v2 启动门禁完成，Controller 端到端仍未接入

基于 Backend main 精确提交 `608899c194e80187daccdfd7dbf3546e803937c5` 的提交 diff 复核：

- 本提交为 `fix(auth): conditional startup guard for refresh replay v2 (#1604)`。
- 已新增 `MobileAuthProperties.rotationReplayEnabled`，默认关闭；启用时在 `@PostConstruct` 验证活动 key ID、keyring 非空、所有密钥 Base64 解码后为 32 字节、活动 key 存在。
- `MobileRefreshReplayCipher.encrypt/decrypt` 在 Replay v2 关闭时 fail-closed；增加 malformed key ID/key material、篡改密文、格式错误等测试。
- `application.yml` 明确 Replay v2 默认关闭，要求先完成客户端协议、Controller 和 Redis schema 迁移。
- main Push Run #9738 / ID `48461631244` 对应 SHA 精确匹配且 SUCCESS；该 CI 只验证该 SHA 上的现有测试集。

仍未完成：
1. 本次 diff 只涉及 Properties、Cipher、application.yml 与测试文件；未改 MobileLoginController、RefreshRequest 或 Redis RotationStore 调用链。
2. Replay v2 默认关闭，因此不能声称生产轮换/响应重放已启用。
3. `@PostConstruct` 是 Bean 初始化校验，不代表 Nacos 配置热刷新会自动重新执行；密钥轮换仍需受控发布/重启流程。
4. 客户端幂等键生成/重试复用契约、Controller Reserve/Commit/Release、登录/注销/踢设备索引统一原子协议、HTTP 响应丢失恢复仍未实现/未验收。
5. Run #9738 的 RotationStore Redis IT 不证明 Controller 端到端协议。

因此 Issue #1600 继续 OPEN；不新增局部 Refresh writer，不采用旧 key 在线懒迁移或双 writer。


## 2026-12-10 13:20：重新读取 Controller / RotationStore 源码，确认接线缺口不是猜测

本轮对 Backend main 精确 SHA `608899c194e80187daccdfd7dbf3546e803937c5` 重新读取以下文件：

- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileLoginController.java`，blob `0d073341477c88fad22ecb43ad30c40198c6ef22`。
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStore.java`，blob `0a5f31e28c203807d77dd36353ba34e73924f7b7`。
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshReplayCipher.java`，blob `637c4b8fca2f94693aaa0cd45f7fd60bd3c8b9a9`。
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileAuthProperties.java`，blob `a4f58d22e6bfad6b6fa5b8c2940b202c4daa9af6`。
- `onevue-auth/src/test/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStoreIT.java`，blob `b96756d8d170848eb4d7bcfe763c5ea790ad0d50`。

### 已由源码确认的端到端缺口

1. `MobileLoginController` 构造器没有注入 `MobileRefreshTokenRotationStore` 或 `MobileRefreshReplayCipher`；Controller 仍只持有 `ReactiveStringRedisTemplate` 与 `MobileAuthProperties`。
2. `RefreshRequest` 仍是 Controller 内部 record `RefreshRequest(String refreshToken, String deviceId)`，没有 Idempotency-Key 字段；当前刷新入口没有读取 HTTP Idempotency-Key header。
3. `refresh()` 仍按旧 key `auth:mobile:rt:<hash>` GET，解析 `userId|tenantId|deviceId|deviceName`，随后单独 DEL 旧 key，再认证、调用 `issue()`。响应丢失时无法通过同一请求幂等键从 replay store 恢复。
4. `issue()` 仍分步写旧 token value 和旧设备索引 `auth:mobile:devices:<userId>`，没有与新 Store 的 `{userId}` hash-tag schema 一致；Redis 写入不是单 Lua 原子提交。
5. `logout()` 仍 GET/DEL 旧 token key，再单独 HDEL 旧设备索引；`kick()` 通过旧设备索引读 token key 后再 DEL/HDEL；`devices()` 读取旧 key/value schema。故不能只替换 refresh writer，必须迁移全部读写者。
6. 新 RotationStore 的 Reserve/Commit/Release/Replay 与 AES-GCM Cipher 本身已存在，但它们未被 Controller 调用。Store IT 仅证明 Lua 状态转换，不证明 HTTP 端到端。
7. 本轮试图按猜测路径读取独立 `RefreshRequest.java` 得到 404；源码实际定义在 `MobileLoginController` 内部，不再将其当作独立文件。

### 安全决策仍不可绕过

旧 key 不含 userId，新 key 使用 Redis Cluster `{userId}` hash tag；无法在未知用户维度时对旧 key 与新 key 做同一个跨 slot Lua 原子迁移。不能 GET 旧凭证后再写新凭证作为在线懒迁移，也不能长期双 writer，否则旧请求消费/撤销与迁移写入之间可能复活凭证。

因此，实施前必须完成：真实移动客户端调用方定位；Idempotency-Key 生成、重试复用与版本兼容契约；维护窗口冻结全部旧 writer、排空在途请求、迁移与核验，或由产品/运维明确接受 fail-closed 强制重新登录。尚无该决策，本轮不提交不安全的局部代码改动。

### 验收状态

- Backend main SHA 仍为 `608899c194e80187daccdfd7dbf3546e803937c5`；最近提交列表未发现更新的 main commit。
- Run #9738 SUCCESS 仅覆盖当前已运行的 Store Redis IT，不扩展为 Controller 端到端 PASS。
- Issue #1600 保持 OPEN。
- 本轮源码复核未执行测试，Controller 端到端 / 客户端协议 / 安全迁移仍 NOT_RUN 或 NOT_VERIFIED。


## 2026-12-10 13:35：Replay v2 安全门禁提交的精确 CI 复核与剩余交付清单

### 精确提交与 CI
- Backend main HEAD：`608899c194e80187daccdfd7dbf3546e803937c5`，提交 `fix(auth): conditional startup guard for refresh replay v2 (#1604)`。
- 对应 Push Run #9738 / ID `48461631244`：`completed / success`，head SHA 精确匹配。
- Jobs API 三项全部 `completed / success`：Unit tests、PostgreSQL integration tests、Alert adapter security smoke。
- PostgreSQL Job 中既有 `Mobile Refresh Token rotation Redis IT` 步骤成功；仅证明 Store 级 Redis IT 在该 SHA 上通过，不证明 Controller HTTP 链路或客户端幂等协议。
- 本轮仅复核 GitHub Actions 的现有结果，没有本地 Maven 执行，也没有新增测试。

### 本次已完成的安全门禁
- Replay v2 默认关闭；启用时启动校验 keyId 格式、活动 key 是否存在、keyring 密钥是否 Base64 且恰为 32 字节。
- Cipher 在功能关闭时对 encrypt/decrypt 均 fail-closed。
- 这避免了不完整或错误密钥配置下误启用 Replay v2；但不构成 Controller 迁移或凭证 schema 切换。

### 下一阶段按依赖顺序拆分，不得跨越安全前置条件
1. **客户端协议决策（阻塞 Controller writer 切换）**：定位实际 Android/iOS/UniApp 客户端负责人；确定 `Idempotency-Key` 生成、逻辑重试复用、设备身份、错误恢复、版本兼容及强制升级策略。当前仍 `NOT_LOCATED / NOT_DECIDED`。
2. **迁移运行手册与回滚演练（阻塞旧 key 下线）**：产品/运维明确维护窗口冻结所有旧 writer、排空在途请求、迁移并核验旧 key/device index，或接受 fail-closed 强制重新登录；不得以在线懒迁移/双写代替。
3. **Controller 两阶段接线**：在统一协议明确后，将 Reserve → 认证/签发 → Commit、失败 Release、相同幂等键 Replay 接入 HTTP；保持相同 key 的响应稳定、不同 key 的并发只能单次成功，且不复活已撤销凭证。
4. **全写入者 schema 一致**：Refresh、Login、Logout、Kick、Devices 读写统一使用新 schema 和设备索引原子操作；不可只改 Refresh writer。
5. **真实 Redis/HTTP 多实例验收**：同一幂等键并发、不同幂等键竞争、Commit 前后故障、响应丢失重试、Logout/Kick 与 Refresh 竞争、旧 token 撤销后重放、密钥轮换和 TTL/清理。
6. **受控启用**：只有客户端协议、Controller 全路径、真实 Redis/HTTP IT、运维切换与回滚全部通过后，才由部署配置显式启用 Replay v2。

### 当前总状态
- 密钥安全门禁：已实现，Backend CI SUCCESS。
- RotationStore：已有 Store 级实现及 Redis IT；该 CI 的 Store IT SUCCESS。
- MobileLoginController/客户端幂等协议/全写入者统一 schema/响应丢失恢复/维护窗口切换：仍未完成，Issue #1600 保持 OPEN。
