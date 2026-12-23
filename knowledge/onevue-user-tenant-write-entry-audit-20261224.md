# OneVue 用户-租户成员关系写入口审计（进行中）

- 审计基线：Backend main `569bd2eba504b3e5bddf0b84c4c51728191f67eb`
- 审计日期：2026-12-24
- 状态：`PARTIAL_NOT_CLOSED`
- 范围：`OnevueUserTenantRepository`、`onevue_user_tenant`、`OnevueUserTenant` 在已核验的核心 Java 文件中的使用。
- 重要限制：本记录不是全仓完成证明。GitHub 私有仓库代码搜索未返回可用命中；本轮未成功批量获取全部 Java 源文件，因此不能据此声称所有写入口已枚举。

## 1. 已核验事实

### 1.1 仓储接口仍暴露通用写能力

文件：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/OnevueUserTenantRepository.java`

- Blob SHA：`eb4dccd8ef4d23a0f8a439bcb13d893e63aceed0`
- 接口继承 `ReactiveCrudRepository<OnevueUserTenant, Long>`，因此暴露 `save`、`saveAll`、`delete`、`deleteAll` 等通用写入口。
- 自定义查询包括按 user/tenant 查询、有效成员查询、租户/用户关联查询、count 等。
- 在所有使用方审计完成前，不移除继承、不改变仓储公开契约。

### 1.2 AdminServiceImpl 是已确认的成员关系业务写入 owner

文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

- Blob SHA：`412c10e31be0c2817b419eb79821e6815d57e872`
- 注入 `OnevueUserTenantRepository`；本轮可见的仓储调用用于读取/计数（如 `findByUserIdAndTenantId`、`findAllTenantIdsByUserId`、`findAllUserIdsByTenantId`、`countByTenantId`）。
- 已核验成员关系 SQL 写路径：
  - `addUserToCurrentTenant`：锁 USER/Membership 后，新增成员或将 INACTIVE 成员恢复为 ACTIVE，并重置 member_role 为 MEMBER。
  - `updateUser`：锁用户与当前 ACTIVE membership；仅允许通用资料入口做受限角色变更，写入 `member_role`。
  - `deleteUser`：删除当前租户成员关系；确认剩余成员后决定是否删除用户主体，并在同一事务处理授权 revision / Outbox。
  - `addMembership` 私有方法：创建用户时 INSERT membership，依赖唯一约束冲突忽略策略。
- 上述 SQL 均位于 AdminServiceImpl，属于本轮已确认的服务写入口；仍需检查是否存在绕过该服务的其他调用方或直接 SQL。

### 1.3 其他已核验核心调用方

| 文件 | 已观察行为 | 是否确认写 membership |
|---|---|---|
| `onevue-system/.../TenantContextWebFilter.java` | 使用 `findByUserIdAndTenantId` 读取目标租户成员与角色，建立可信 TenantContext | 否，读取 |
| `onevue-system/.../UserMembershipAuthorizationEvidenceAdapter.java` | 通过仓储的有效成员证据查询读取授权属性，并在验证阶段重新读取 | 否，读取 |
| `onevue-system/.../NewRbacSubjectRevisionBackfill.java` | 以 `onevue_user_tenant` 作为批次候选/资格来源 | 未发现写 membership；回填目标是 subject revision/outbox |
| `onevue-system/.../UserEmployeeRelationService.java` | 读取/锁定成员关系以验证操作者与目标用户；本轮查看的 UPDATE/INSERT/DELETE 写的是 `onevue_user_employee` | 否，membership 仅用于校验/锁 |
| `onevue-common/.../UserServiceImpl.java` | 当前文件未出现 `OnevueUserTenantRepository` / `OnevueUserTenant` / `onevue_user_tenant` 字面引用 | 未发现 |
| `onevue-system/.../UserDirectoryQueryRepository.java` | SQL JOIN membership 作为用户目录租户约束 | 否，读取 |

## 2. 当前结论

1. 已确认的核心业务写入口集中在 `AdminServiceImpl`，并通过显式 SQL 与事务处理成员新增、恢复、角色变更和删除。
2. `OnevueUserTenantRepository` 仍公开 Spring Data 通用 CRUD 写 API；本轮不能证明其他注入点没有调用这些方法。
3. `UserEmployeeRelationService` 的成员表 JOIN/锁定不能误判为成员表写入；其业务写入目标是用户-员工关联表。
4. 尚不能将“当前观察到 AdminServiceImpl 是写入口”升级为“全仓唯一写入口”。

## 3. 未完成审计清单

- 全仓所有 `OnevueUserTenantRepository` 注入点、字段、构造参数、方法引用与继承/代理调用。
- 全仓 `OnevueUserTenant` 实体的 `save/saveAll/delete/deleteAll`、`R2dbcEntityTemplate`、`DatabaseClient`、JDBC/JPA、MyBatis 等写操作。
- 所有 `onevue_user_tenant` 原生 SQL，包括 Java、Kotlin、Groovy、脚本和测试。
- Flyway migration、触发器、函数、约束、级联删除和数据库运维 SQL。
- Ops/agentctl/定时任务/消息消费者/批处理/导入导出/数据修复脚本。
- 外部服务、手工管理脚本和开发环境初始化数据写入口。
- 对每个写入口确认认证主体、可信 tenant 来源、锁顺序、唯一约束、状态转换、revision、Outbox、审计与事务边界。

## 4. 后续执行门槛

- 先完成以上清单并附文件路径/行号/调用链证据，再决定是否把 `ReactiveCrudRepository` 收窄为只读仓储接口。
- 若发现额外写入口，逐个归属到明确的领域写服务；不允许以通用 CRUD 绕过成员生命周期事务。
- 增加架构 Guard：业务模块不得直接调用通用 membership CRUD 写方法；Guard 必须包含正例/反例，且不能以删除测试或放宽匹配绕过。
- 保持 PEP OFF；不执行实际 Backfill；不部署。
- 本轮只做源码静态核验，未执行 Java 编译、单测或 PostgreSQL IT：`LOCAL_NOT_RUN`。GitHub Actions 无可用 steps/logs 的结果仍记为 `NOT_VERIFIED`。


## 5. 额外发现：平台管理员跨租户上下文的角色占位语义待统一

- 文件 `onevue-system/src/main/java/com/onevue/system/tenant/TenantContextWebFilter.java`（Blob SHA `958f7005ae61712936a5a1fc3eb71337481b589b`）在平台管理员切换到目标租户时，若目标租户没有 ACTIVE membership 或角色为空，会通过 `defaultIfEmpty("MEMBER")` 向 TenantContext 写入 `MEMBER`。
- 对应测试 `onevue-system/src/test/java/com/onevue/system/tenant/TenantContextWebFilterTest.java`（Blob SHA `d8f423611fee65cc1734901ffed97a0fd68abbf7`）明确断言：目标成员不存在、INACTIVE 或角色空白时，TenantContext.getMemberRole() 返回 `MEMBER`。
- 另一条授权证据路径 `UserMembershipAuthorizationEvidenceAdapter` 的注释与实现则明确：平台管理员没有目标租户 membership 时返回无成员证据，不合成 OWNER/ADMIN/MEMBER。
- 这构成“TenantContext 兼容性角色占位”与“数据库授权证据不得合成成员角色”之间的语义差异。当前尚未证明它能导致权限提升，也不能仅凭该差异判定漏洞；必须追踪 `TenantContext.getMemberRole()` 的全部消费者，区分纯 UI/兼容上下文与真实授权判定。
- 后续应优先确认所有消费者是否同时检查可信 `platformAdmin`、membership 状态和目标租户边界；若有授权路径仅依赖 memberRole 字符串，则需改为显式的“无成员关系”状态并补充拒绝测试。PEP 保持 OFF，不以此为由提前启用 enforcement。
