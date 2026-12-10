# 授权撤权与 Outbox 并行复核汇总

日期：2026-12-10

## Cookie Session 撤权错误隔离

分支 `fix/role-permission-revoke-all-sessions-on-error`，HEAD `64a162d083093b6c2a84eb1e6b996dfdc4cc1fb6`。

`AdminServiceImpl.assignRolePermissions` 使用 `concatMapDelayError(sessionRevoker::revokeAll, true)`，保持顺序执行；某个用户撤销失败后继续尝试后续用户，所有尝试完成后传播错误。测试覆盖单个失败、多个不同异常、后续用户仍执行。

注意：这只保证当前请求运行期间尽可能尝试全部用户；进程中断后尚无持久化补偿保证。

## 全局角色成员范围一致性

分支 `fix/global-role-cookie-session-revocation`，HEAD `375df38ee0f3110494830d65a5267bcc313bfaa4`。

`RoleServiceImpl.findUserIds` 对 GLOBAL 角色使用全租户成员查询并去重；TENANT 角色保持 tenantId 查询；非平台管理员不能触发全局成员扫描。测试覆盖三种边界。

## Outbox 租约链静态复核

分支 `fix/auth-version-outbox-empty-renewal-fail-closed`，HEAD `8f3ebdf87837941a6c815c2ec559ce52ddb3e8a2`。

静态复核 Worker 的 projection deadline、renewal timeout、empty renewal fail-closed、续租失败中止投影、取消传播及旧 claim token 不执行 ACK/RETRY/DEAD 的保护。相关单测已编写，但没有运行。

## 验收状态

- Backend main 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- Cookie revoke 分支 compare：ahead 3 / behind 0。
- Global role 分支 compare：ahead 5 / behind 0。
- Outbox Maven/PG/Redis：NOT_RUN。
- Cookie revoke Maven/单测：NOT_RUN。
- exact-head Push workflow：均未检索到。
- 未创建 PR、未合并、未部署。

## 后续重点

1. 先运行 Cookie revoke 与 RoleService 三组测试，解决编译或行为失败。
2. 运行 Outbox 单测与 PG/Redis 联合测试，确认 Reactor 虚拟时间、续租取消和数据库租约条件更新。
3. 设计持久化 Cookie Session revoke outbox/补偿队列，覆盖进程崩溃、远程超时、重试与幂等。
