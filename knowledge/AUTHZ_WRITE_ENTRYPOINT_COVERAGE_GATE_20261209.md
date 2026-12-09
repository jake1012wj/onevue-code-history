# 授权写入口覆盖矩阵与撤权闭环实施门禁（2026-12-09）

## 1. 基线与范围

Backend main 基线：be5bc6a3871a3629e3e66956bc00e12dd73d8808

本文承接：
- AUTHZ_REVOCATION_RUNTIME_IMPLEMENTATION_CONTRACT_20261209.md
- AUTHZ_LOCK_ORDER_CONCURRENCY_PROOF_20261209.md
- AUTHZ_ASSIGN_ROLES_LOCK_ORDER_REVIEW_20261209.md

目标是把“已发现写入口”转成可逐项验收的覆盖矩阵。本文不代表所有入口已完成全仓库扫描，不授权运行时行为变更，也不改变 V290 user-global auth_version 语义。

## 2. 写入口覆盖矩阵（当前已知）

| 写入入口/操作 | 授权或身份数据变化 | 当前已知实现/风险 | 撤权闭环状态 |
|---|---|---|---|
| AdminServiceImpl.assignRoles / replaceRoles | 用户-角色关系 | 事务内先删后插；未确认用户/角色/成员统一锁序；无同事务 auth_version + V290 Outbox | NOT_IMPLEMENTED |
| AdminServiceImpl.assignRolePermissions | 角色权限关系 | 先取成员快照再改权限，存在成员集合 TOCTOU；远程 Session revoke 不能替代 JWT 撤权 | NOT_IMPLEMENTED |
| RoleServiceImpl.assignPermissions | 角色权限关系 | 角色行有 FOR UPDATE 路径；受影响用户快照与角色成员并发变化仍需闭环 | NOT_IMPLEMENTED |
| RoleServiceImpl.assignUsers | 角色成员关系 | 角色锁及事务存在；尚未证明旧/新成员用户锁、auth_version 与 Outbox 同事务 | NOT_IMPLEMENTED |
| RoleServiceImpl.assignDataDepts | 角色数据范围 | 有事务路径；需确定影响主体集合及其锁/版本/Outbox 语义 | NOT_VERIFIED |
| AdminServiceImpl.updateUser 停用 | 用户身份状态 | 已知存在先远程 Session revoke 再更新状态的路径；未证明 auth_version + Outbox 同事务 | NOT_IMPLEMENTED |
| deleteUser / tenant member removal | 用户/租户成员状态 | 需补齐入口、级联关系和影响用户范围审计 | NOT_VERIFIED |
| resetPassword / changeOwnPassword | 凭证与身份状态 | 需逐入口核实密码变更是否触发全局撤权、版本和事件 | NOT_VERIFIED |
| UserRepository.bumpAuthVersion | 用户全局版本 | DB bump 方法存在；尚未证明所有需要撤权的写入口都调用 | PARTIAL |
| AuthVersionStore Redis SET/INCR | Redis 版本投影 | Redis 写入不是 DB 权威版本，不得作为事务提交依据 | PROJECTION_ONLY |
| FencingOutboxConsumer | 旧 fencing outbox | 当前消费 onevue_fencing_outbox_event，不等同 V290 auth-version outbox consumer | NOT_V290_WORKER |

## 3. 统一闭环判定条件

一个写入口只有同时满足以下条件才允许标记 REVOKE_CLOSED：

1. 入口与所有旁路写入均已定位（Controller、Service、Repository/SQL、批处理、管理脚本）。
2. 明确列出受影响用户集合；角色权限和成员变更包含变更前后成员。
3. 按评审批准的统一锁序锁定角色保护对象、用户和租户成员；锁后重读并验证集合稳定。
4. 在一个 R2DBC 数据库事务中执行授权/身份关系变更。
5. 对每个实际受影响用户按 user-global 语义原子递增 onevue_user.auth_version，并使用数据库返回版本值写 V290 Outbox。
6. Outbox 的唯一键冲突、关系写入失败、版本更新失败或事件插入失败均导致整事务回滚。
7. 事务内不访问 Redis、远程 Session、消息系统；不调用 subscribe/block。
8. 事务提交后异步投影 Redis；Gateway Redis miss/error 不能直接 fail-open。
9. PostgreSQL IT 证明并发集合变化、无死锁/无漏撤权、事务回滚、事件顺序与幂等。
10. 每项证据绑定完整 40 位 SHA、分支、执行命令、退出码、测试数量、失败详情与日志路径。

缺任一项不得用“已加 Session revoke”“已有事务注解”“已有 bump 方法”代替闭环。

## 4. 执行顺序与依赖

### 第一批：assignRoles

- 先完成统一锁序评审与全仓库旁路写入检查。
- 锁定当前/目标角色候选集合，稳定排序。
- 锁角色后锁用户，再锁租户成员。
- 锁后重读当前角色集合；漂移时整事务回滚并从新事务重试。
- 在同一事务中替换角色关系、递增 user-global auth_version、写 V290 Outbox。
- 建立 PostgreSQL 事务回滚和并发 IT。

### 第二批：角色权限和成员

- 将成员快照查询移入角色保护锁之后。
- 覆盖旧成员、新成员以及并发加入/移出成员。
- 权限关系/成员关系、所有受影响用户版本和 Outbox 同事务。
- 不允许在事务内调用远程 Session revoke。

### 第三批：数据范围与身份生命周期

- 明确 assignDataDepts 对用户授权决策的实际影响范围。
- 停用、删除、租户成员移除、密码重置/改密统一纳入 user-global 版本策略。
- 检查后台任务、批量导入和管理接口旁路写入。

### 第四批：V290 Worker 与 Gateway

- V290 Outbox Worker 独立实现 claim/lease/fencing/条件 ACK。
- Redis 投影单调 CAS，处理乱序、重复、租约过期和死信。
- Gateway Redis miss DB 回源及 CAS 重建。
- 严格区分异步最终一致性和请求时强一致校验。

## 5. 本轮状态与验收诚实性

- 本文基于此前源码审查的已知入口，不宣称完成全仓库扫描。
- 本轮未修改 Backend 运行时代码。
- Maven、PostgreSQL IT、本地可信 Runner：NOT_RUN。
- 全仓库授权写入口覆盖率：NOT_VERIFIED。
- PR #1564 / #1565 Hosted workflow pending，Jobs API 暂无 job；不是 PASS。
- PR #1564 / #1565 继续保持 Draft。
- V290 user-global 语义不变；tenant_id 仅记录变更上下文，不代表 tenant-scoped 版本隔离。

## 6. 下一轮强制动作

1. 取得仓库完整源码树/模块目录后逐项扫描 Controller、Service、Repository 和 SQL 写入点。
2. 对每个写入口建立可追溯的文件路径、方法、SQL 表、事务边界和影响用户集合。
3. 先解决统一锁序的评审问题，再实现共享撤权事务组件，禁止每个 Service 复制不同锁协议。
4. 从 assignRoles 开始提交独立 PR；配套 PostgreSQL 并发与故障注入验收。
5. 每轮先刷新 main、PR HEAD、workflow/jobs 和分支评论，再继续实现；不把 pending、mergeable 或静态审查等同于 PASS。
