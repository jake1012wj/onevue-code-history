# 权限撤权继续核查：认证入口与 Session Store 主干缺口（2026-12-10）

## 范围与证据

本记录基于 GitHub 默认分支当前可读取的文件内容进行静态复核。工具返回的是文件 blob SHA，不是本轮 main commit SHA；因此不伪造 main 精确提交号，也不将本记录标为测试验收。

| 文件 | Blob SHA |
|---|---|
| `AuthServiceImpl.java` | `e8e0e92fe11bb43e083a4e84b8807f476a9a2915` |
| `AuthVersionStore.java` | `f509fc5efd25c61bbfb0914bc24f88be583548c0` |
| `BffSessionService.java` | `60133acfcee5e444c7c6ea35198713092c2007f0` |
| `PasswordResetService.java` | `50ca38b0a810a5276a30545c5333f72fe1382f2b` |
| `UserServiceImpl.java` | `c427d2fd398e4ee2a3d419cf432cb2014af486fe` |
| `AuthSessionStore.java` | `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d` |
| `RedisAuthSessionStore.java` | `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f` |

## 本轮新增确认

### 1. 认证上下文会拒绝缺失/非法 DB authVersion，但不是授权写入闭环

`AuthServiceImpl.authenticate` 从主库用户对象读取 authVersion，并通过 `hasValidAuthVersion` 拒绝 null 或非正数；外部身份认证另行从主库读取 authVersion。随后将版本、租户、角色、权限放入 AuthContext。该逻辑是签发前校验，不会自动为角色/成员/数据范围变更递增版本。

`AuthVersionStore.set` 使用 `AuthVersionProjectionStore.advance` 单调推进 Redis 投影，不能用旧登录请求覆盖更高版本。它只解决投影回退，不解决所有写入入口是否发出 Outbox，也不解决 Cookie Session generation。

### 2. UserServiceImpl 暴露的 bumpAuthVersion 语义过窄

当前 `UserServiceImpl.bumpAuthVersion(id)` 调用 `recordUserChanges(List.of(id), null, "MFA_RESET", "mfa-reset:user:" + id)`。这意味着该通用接口在当前实现中固定记录 MFA_RESET 事件，不能被误当成密码变更、用户状态、租户成员或角色授权变更的通用事件入口。后续应使用有明确 reason/idempotency key 的专用方法，或引入受控事件契约；不可直接把 MFA_RESET 复用到其他业务。

### 3. 默认分支 PasswordResetService 仍未接入 AuthVersion Outbox

当前可读的默认分支 `PasswordResetService.reset` 执行：
- 查询密保答案；
- 检查密码历史；
- UPDATE `onevue_user.password`；
- 写密码历史；
- 调用 `sessionStore.deleteAllByUserId`。

本文件没有调用 AuthVersionOutboxProducer、没有递增 DB auth_version、没有写 PASSWORD_CHANGE Outbox，也没有显式事务边界。该结论仅针对当前读取到的默认分支文件。独立修复分支 `fix/password-reset-auth-version-outbox-20261210` 已有生产实现与 PostgreSQL IT，但未合并；不得把分支实现说成主干已修复。

### 4. Auth Session Store 主干仍存在 fail-open 与非原子索引写入

当前 `AuthSessionStore` 只有 save/find/delete/deleteAllByUserId/findAll，没有 generation-aware create/find/CAS refresh。

`RedisAuthSessionStore.save` 仍是 SET Session → SADD 用户索引 → EXPIRE 分步操作；`deleteAllByUserId` 读取索引 members 后逐条删除 Session/发布撤销，最后删除整个用户索引。并发登录可能在 members 快照后写入新 Session，再被最后的索引删除遗漏；refresh/MFA upgrade 基于旧快照写回也可能复活撤销前状态。

`findAll` 仍将 SCAN/GET/decode 的任意错误转换成空 Flux。管理员 MFA 清单 fail-closed 修复目前只在独立分支 `fix/admin-mfa-session-scan-fail-closed-20261210`，尚未进入默认分支。

## 纠偏与执行约束

- JWT `auth_version`、单 Session `AuthSession.version`、用户/租户 Session generation 是三个不同维度。
- 删除 BFF Session 不能撤销已签发 Bearer JWT。
- Redis Outbox 投影异步成功不能单独证明即时 Cookie Session fencing。
- 不能把 `bumpAuthVersion` 当前硬编码的 MFA_RESET 事件用于其他变更类型。
- 不将默认分支静态审查结论扩展成未读取的所有调用点结论。

## 下一批优先事项

1. 将 `UserServiceImpl.bumpAuthVersion` 的调用方逐一列出，核实所有调用是否确实为 MFA reset；对密码、状态、成员、角色/数据范围分别建立明确事件 reason 与幂等键。
2. 将 PasswordResetService 分支生产改动与 main 当前实现做精确 diff，确认事务管理器、锁顺序、Outbox reason、Session 清理失败补偿后再集成。
3. 在临时集成分支组合密码重置、MFA Cookie 轮换、管理员 MFA fail-closed 三条 P0 变更，解决共享测试文件冲突后执行一次统一 targeted suite。
4. Session generation 方案未批准前，不先加字段或把旧 JSON 缺字段默认成当前代际。
5. 所有测试仍按精确 SHA 记录命令、退出码、测试数量、失败摘要与日志路径；未执行保持 NOT_RUN。

## 验收状态

- 静态源码复核：REVIEWED（仅上述文件与 blob）
- Maven compile / JUnit：NOT_RUN
- PostgreSQL / Redis / Gateway 集成：NOT_RUN
- PR / merge / deploy：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED
