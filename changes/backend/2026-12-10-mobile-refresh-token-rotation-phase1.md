# Mobile Refresh Token 原子轮换 Phase 1：Redis 状态机与密文响应基础

日期：2026-12-10

## 代码交付

- Backend PR：[#1601](https://github.com/jake1012wj/onevue-webflux/pull/1601)
- 分支：`feat/mobile-refresh-atomic-rotation-phase1`
- Base：PR #1599 分支 `fix/mobile-authversion-projection`
- Base SHA：`189c0022c9c7d687e273badc5b7d5b1c22281df1`
- 精确 HEAD：`f403fb9b0f5f9c3b75abe6272b2b50d0a322dc2b`
- Compare：7 commits ahead / 0 behind；5 files；614 additions。

### 新增代码

1. `MobileRefreshTokenRotationStore`
   - Reserve Lua：旧 token 保持 ACTIVE；owner + fencing counter + TTL；相同幂等键返回 IN_PROGRESS，不同幂等键 CONFLICT；已提交相同幂等键可返回密文 replay。
   - Release Lua：只允许 owner/fencing/idempotency tuple 完全匹配的调用释放。
   - Commit Lua：一次脚本内验证旧 token 与 reservation，写新 token、设备 Hash 和加密 replay response，再删除旧 token/reservation。
   - 所有参与脚本 key 使用 `{userId}` hash tag，以满足 Redis Cluster 同 slot 约束。
2. `MobileRefreshReplayCipher`
   - AES-256-GCM，随机 12-byte nonce，128-bit tag。
   - AAD 由调用方提供，用于绑定旧 token hash、user、tenant、device、idempotency key。
   - 密钥从 `onevue.auth.mobile.rotation-replay-encryption-key` 注入；缺失/长度不符时 fail-closed，无明文 fallback。
3. `MobileAuthProperties` 增加密钥属性。
4. 新增 cipher 单测 4 项。
5. 新增真实 Redis IT 5 项：Reserve 保留旧 token、幂等/冲突、owner Release、fencing、Commit+设备索引+replay、并发竞争、hash tag。

## 尚未完成（重要）

- Controller 尚未接入新 store；当前 `MobileLoginController.refresh()` 仍是旧 GET+DEL 流程。
- 新旧 Redis key schema 迁移未完成；新脚本采用 `auth:mobile:{userId}:...`，旧 key 为无 hash tag 的格式。下一阶段必须先兼容旧 token 并完成安全切换。
- Login/logout/kick 设备索引尚未迁移到 Lua 原子协议。
- idempotencyKey API 契约、AES-GCM payload/AAD 规范化、密钥轮换和运维文档尚未完成。
- Mobile Redis + Gateway 联合验收尚未运行。

## 验收状态

| feature_key | suite_key | 状态 | 依据 |
|---|---|---|---|
| `authz.mobile.refresh-rotation` | `backend.compile-unit` | NOT_RUN | 本地 Maven/JUnit 未执行；CI 尚未在此 SHA 运行 |
| `authz.mobile.refresh-rotation` | `backend.redis-atomicity` | NOT_RUN | 新增 Redis IT 源码，尚未连接真实 Redis 执行 |
| `authz.mobile.refresh-rotation` | `backend.api-security` | NOT_RUN | Controller 未接入 |
| `authz.mobile.refresh-rotation` | `cross.local-stack-smoke` | NOT_RUN | Redis+Gateway 联合链路未运行 |

该 PR 保持 Draft，不可合并。PR #1599 的 AuthVersion 投影 CI SUCCESS 是依赖基线的历史 CI_SUPPLEMENTAL 证据，不是本 PR 的验收结果。


### 后续测试 fixture 修正

- 为避免 `Math.abs(Long.MIN_VALUE)` 仍为负数的极小概率，真实 Redis IT 的随机 userId 改为 `Math.max(1L, UUID... & Long.MAX_VALUE)`。
- 最终精确 HEAD：`f403fb9b0f5f9c3b75abe6272b2b50d0a322dc2b`。
- 之前 SHA `f7193aecdc8b80549feaf470c5cb576c91b0bd97` 对应 Run #9693 / `48379225328` 仍 QUEUED；该 run 不匹配最终 HEAD，不能作为最终验收证据。最终 SHA 当前没有 workflow run 记录，NOT_RUN。
