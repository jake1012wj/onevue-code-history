# Mobile Refresh Token 原子轮换 Phase 1：Redis 状态机与密文响应基础

日期：2026-12-10

## 代码交付

- Backend PR：[#1601](https://github.com/jake1012wj/onevue-webflux/pull/1601)
- 分支：`feat/mobile-refresh-atomic-rotation-phase1`
- Base：PR #1599 分支 `fix/mobile-authversion-projection`
- Base SHA：`189c0022c9c7d687e273badc5b7d5b1c22281df1`
- 精确 HEAD：`094a56fea6480ab691a1cfe68c373b4e669fca3e`
- Compare：9 commits ahead / 0 behind；5 files；644 additions。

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


### 原子提交边界补强

- Commit 新增 token-hash collision 检查；若目标新 token key 已存在，返回 `TOKEN_COLLISION`，不覆盖现有 token，也不消费旧 token。
- Commit 成功后同时删除该旧 token 的 fencing counter，避免每次成功轮换永久遗留 fencing key；失败/释放时仍保留 counter，后续 reservation fencing token 单调增加。
- Reserve/Commit 对 token hash 格式、idempotency key 长度、owner 分隔符和关键参数做边界校验。
- 新增真实 Redis IT：预置新 token key 冲突时，旧 token 保留、既有新 token 不被覆盖，reservation 可由原 owner 释放。
- 最新 HEAD：`094a56fea6480ab691a1cfe68c373b4e669fca3e`。Workflow Run #9694 / `48379473655` 是前一 SHA `f403fb9b...` 的 PENDING，当前最终 SHA 无匹配 CI run；本地 Maven/Redis 未运行，NOT_RUN。


## Mainline 更新与当前 PR 基线（2026-12-10）

- BFF PR #1598 已合并：merge commit `e793900ce0f106f43f6562072d5c0ad58ac6742b`；对应精确 HEAD `797937125df9c143721cba811b32b7334fbb6dc0` 的 CI Run #9691 SUCCESS（Unit 2506/0/0/5；PostgreSQL 553/0/0/1；AI Dev 子集 123/0/0/1；Alert smoke SUCCESS）。
- Mobile AuthVersion 投影 PR #1599 已合并：merge commit `7359985b5d2d56bf6f7fde34616582385937a346`。
- 当前 Backend main：`089909201d761bbf919d099198adee1112a2114c`，包含上述两个合并提交。
- PR #1601 已从已合并的 stacked base 切换到 `main`；当前 HEAD `094a56fea6480ab691a1cfe68c373b4e669fca3e`，base `089909201d761bbf919d099198adee1112a2114c`。GitHub compare 显示 9 ahead / 15 behind、共同祖先 `189c0022c9c7d687e273badc5b7d5b1c22281df1`，diff 仍仅 5 个预期文件，mergeability clean；没有重写历史。
- 最终 HEAD workflow Run #9696 / ID `48380036320` 当前 PENDING、尚无 jobs。Run #9693/#9694/#9695 对应更早 SHA，分别 queued/cancelled，不可作为当前 HEAD 验收。
- 本地 Maven/JUnit、真实 Redis IT、Redis+Gateway E2E 仍 NOT_RUN；PR #1601 保持 Draft。


### 轮换租约与 fencing 生命周期补强（第二轮）

- Backend PR #1601 分支最新 HEAD：`669e5527e8b79f761c847b0e95e4df9dd1e82624`；相对 main compare 11 ahead / 15 behind，变更仍限制在原 5 个文件。
- Reserve Lua 现在检查旧 Refresh Token 必须具有正的剩余 TTL；无 TTL 或已到期直接返回 `TOKEN_TTL_INVALID`，防止永久 Token 进入轮换。
- Reservation TTL 取请求租约和旧 Token 剩余 TTL 的较小值；fencing counter 的 TTL 绑定旧 Token 剩余 TTL，避免失败/释放路径留下永久 fencing key。
- 新增真实 Redis IT：无 TTL token fail-closed；有 TTL 时 reservation/fencing 均不超过 token TTL；释放 reservation 后 fencing 仍保留到旧 Token 生命周期结束。
- 当前最终 HEAD `669e5527e8b79f761c847b0e95e4df9dd1e82624` 没有匹配 CI run；Run #9698 / `48382020791` 只对应前一 SHA `da08dc314730b318188651fb5ec2acf580a765a1`，状态 PENDING，不能替代最终 SHA。Maven/Redis 实测仍 NOT_RUN。
- PR #1601 仍 Draft；Controller 仍未接入，旧 GET+DEL 仍生效；Phase 2 迁移与控制器接线未完成。


### 2026-12-10 第三轮状态刷新

- 最新 PR HEAD：`669e5527e8b79f761c847b0e95e4df9dd1e82624`；base main：`089909201d761bbf919d099198adee1112a2114c`；PR #1601 仍 Draft。
- 精确 HEAD 对应 backend-ci Run #9699 / ID `48382066393`：`pending`，Jobs API 返回空数组；没有当前 SHA 的测试执行记录。旧 SHA 的 Run #9698/#9696 等不能替代。
- 当前仍未执行：本地 Maven/JUnit、真实 Redis IT、Redis+Gateway 多实例 E2E。均标记 `NOT_RUN`。
- 当前仍未实现：Controller 编排接入、旧 Redis key 安全迁移、Login/Logout/Kick 原子设备索引、客户端幂等键 API 契约、AAD/payload 规范化、密钥轮换与启动校验。
- 继续保持 Draft。先完成迁移协议与旧/新写入者隔离设计，再进入 Controller 接入；不得以简单双读/懒迁移代替并发安全迁移。
