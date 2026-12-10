# MFA 恢复码全量撤权后的 Session ID 轮换（2026-12-10）

## 变更登记

- 仓库：`jake1012wj/onevue-webflux`
- 任务：Backend #1559
- 分支：`fix/mfa-recovery-session-id-rotation-20261210`
- 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- HEAD：`4868280933bb2a1b307c6af52b73430163aeb617`
- compare main：ahead 6 / behind 0。
- 未创建 PR、未合并、未部署。

## 问题确认

原 `BffSessionService.recoverMfa` 顺序：

1. 读取旧 Session。
2. 消费恢复码。
3. `deleteAllByUserId` 删除用户全部 Session。
4. `upgradeSession(oldSession, ...)`。
5. `refreshAuthorizationSnapshot` 保留原 sessionId，普通 `save` 将原 ID 写回。

原单元测试 `recoverMfaRevokesOtherSessionsAndRequiresRebinding` 还明确断言旧 `s1` 仍然存在，固化了该行为。

进一步检查发现 Controller 也存在联动要求：`BffMfaController.recovery` 原先只轮换 CSRF Cookie，不轮换 HttpOnly Session Cookie。因此单独在 Service 层换 ID 会使浏览器继续持有旧 Cookie，造成恢复成功后下一次请求认证失败。

## 已提交修改

### 生产代码

1. `BffSessionService.java`
   - 生成新的随机 Session ID。
   - 恢复码消费成功后撤销用户全部旧 Session。
   - 重新加载授权快照并签发受限 RECOVERY 内部 JWT。
   - 以新 ID 保存恢复会话。
   - 返回现有 `BffMfaVerifyResult(sessionId, view)`，避免把 session ID 放进 JSON 响应。

2. `BffMfaController.java`
   - recovery 成功时从 Service 结果读取新 ID。
   - 写入新的 HttpOnly Session Cookie。
   - 同时轮换 CSRF Cookie。
   - 审计记录仍使用请求时旧 ID，便于追溯撤销对象。

### 回归测试

1. `BffSessionServiceTest.recoverMfaRevokesOtherSessionsAndRequiresRebinding`
   - 断言旧 `s1` 和其他会话 `s2` 都不存在。
   - 断言只剩一个新 Session，ID 不等于 `s1`。
   - 断言新 Session 为 RECOVERY 状态并携带新内部 JWT。

2. `BffMfaControllerTest.recoveryReturnsRecoveryState`
   - Mock Service 返回新 Session ID。
   - 断言响应写入新的 `onevue_session` HttpOnly Cookie。
   - 断言 CSRF Cookie 仍正常轮换，响应体仍只返回 Session View。

## 尚未解决的并发边界

本分支修复的是确定性的旧 ID 重写和 Cookie 未轮换问题，不代表完成 Session generation fencing。

当前 `RedisAuthSessionStore.deleteAllByUserId` 仍是读取用户索引成员快照后逐个删除，最后删除索引；普通 `save` 仍是先写 Session key、再写用户索引、最后设置索引 TTL。并发 refresh 若在全量删除之后使用先前读出的旧 Session 执行普通 save，仍可能重新写回旧 ID。

因此必须继续完成：
- 用户级或租户级权威 generation 的确定；
- generation 推进与 Session 写入的原子比较；
- refresh / login / MFA rotate / recovery / logoutAll 的 generation fence；
- Redis Cluster hash-slot 兼容的 Lua/原子脚本；
- 并发交错测试：deleteAll 快照前后并发 save、refresh 旧快照写回、generation 变化后 CAS 必须失败。

不能用随机新 ID 代替 generation fence，也不能将当前 `AuthSession.version` 误当作用户级 generation。

## 验收状态

- GitHub compare：`CONFIRMED`，ahead 6 / behind 0。
- 生产代码静态复核：`REVIEWED`。
- Service 单元测试：`ADDED_NOT_RUN`。
- Controller Cookie 回归测试：`ADDED_NOT_RUN`。
- Maven compile/test：`NOT_RUN`（没有本地 Runner 执行证据）。
- GitHub push workflow：精确 HEAD 查询无运行记录，`NO_RUN_RECORDED`。
- Redis 并发/generation 联调：`NOT_RUN`。
- PR/合并/部署：`NOT_CREATED / NOT_MERGED / NOT_DEPLOYED`。

## 后续门禁

1. 在可信本地 Runner 对精确 SHA `4868280933bb2a1b307c6af52b73430163aeb617` 执行 Auth 模块 compile、BffSessionServiceTest 和 BffMfaControllerTest。
2. 在 Redis 集成测试中证明旧 Cookie ID 在恢复后无法访问，新 Cookie 可访问 RECOVERY 限制会话。
3. 继续 generation fencing，重点覆盖 deleteAll 与并发 refresh/login/save 的竞态。
4. 验证恢复码消费成功后，若 Session 清理/新 Session 写入失败，恢复码消耗与用户恢复流程有明确补偿或重新认证路径。
