# Mobile AuthVersion Redis 投影门禁修复（2026-12-10）

## 代码范围

- Repository：`jake1012wj/onevue-webflux`
- Base：`main@b67023b6f4038da808b0b6a917c2dd6d5f4262c1`
- Branch：`fix/mobile-authversion-projection`
- Exact HEAD：`189c0022c9c7d687e273badc5b7d5b1c22281df1`
- PR：[#1599](https://github.com/jake1012wj/onevue-webflux/pull/1599)，Draft/Open。

## 根因与修复

Mobile login/refresh 均通过 AuthService 获得当前 AuthContext，但 `issue()` 原先直接 TokenService 签发并写 Refresh Token/设备索引，没有在签发前显式推进 Gateway 使用的 Redis authVersion 投影。Redis key miss 时 Gateway fail-closed 会拒绝刚签发的 Access Token。

本次：
1. MobileLoginController 注入已有 `AuthVersionStore`。
2. `issue()` 校验 userId 与 authVersion 均有效（authVersion 不可为空/小于 1）。
3. 先等待 `authVersionStore.set(userId, authVersion)` 完成，再调用 TokenService 签发。
4. 复用现有 AuthVersionProjectionStore.advance 单调推进语义，不会覆盖 Redis 中更高版本。
5. Login 和 Refresh 统一经过 `issue()`，不分叉投影行为。

## 安全边界

- 不更改 Gateway AuthVersionFilter，不放宽 JWT 校验，不允许缺版本默认值签发。
- 不解决 Refresh Token 先删除后认证/签发的恢复/并发双兑换问题；该项仍需独立原子兑换/幂等协议。
- 这不是 Redis+Gateway 联合验收，不证明运行时 Redis 投影可用。

## 验收

| suite_key | 状态 | 说明 |
|---|---|---|
| authz.mobile.authversion-projection.source-review | SOURCE_REVIEW | 检查 issue() 的 token 签发顺序与 AuthVersionStore.advance 单调语义 |
| authz.mobile.authversion-projection.compile-unit | NOT_RUN | PR 精确 HEAD checks queued，尚无实际测试结果 |
| authz.mobile.authversion-projection.redis-gateway | NOT_RUN | 真实 Redis miss/behind/ahead/failure 与 Gateway 行为未执行 |
| authz.mobile.refresh-rotation-recovery | NOT_VERIFIED | 本 PR 不涉及 refresh 轮换恢复 |

当前未发现既有 MobileLoginController 单元测试；本 PR 尚未新增 controller-level test。精确 SHA 的 Maven/JUnit 运行结果待 CI，不能把 QUEUED 记为 PASS。
