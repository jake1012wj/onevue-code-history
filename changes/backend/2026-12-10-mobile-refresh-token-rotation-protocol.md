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
