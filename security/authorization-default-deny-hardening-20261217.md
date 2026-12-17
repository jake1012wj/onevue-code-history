# OneVue 权限模块默认拒绝加固记录（2026-12-17）

## 关联变更

- WebFlux 仓库：`jake1012wj/onevue-webflux`
- PR：[#2030 权限模块：角色默认最小权限与用户目录授权默认拒绝](https://github.com/jake1012wj/onevue-webflux/pull/2030)
- 代码分支：`fix/authorization-default-deny-mainline-v2-20261217`
- 当前记录的代码提交：`0d07d7d58a25ddecec73d23604225c03a3699d23`
- PR 创建时基线：`e7b4c32d95fc21c7ca9a3a0e4d663d8021a1d735`
- 验收状态：已于 2026-12-17 验收合并（#2030，主线 `710ae88dc`）；同轮 #2032/#2033 继续加固后主线为 `e34d3b1d984c6ba091fb50217ce4749ea90db593`。
- 最终验收：合并后本地 `./mvnw -o -B -ntp test` PASS，PostgreSQL `-Pintegration verify -pl '!onevue-fencing'` PASS。GitHub Actions 未作为验收依据。

## 本轮发现的关键缺口

此前虽然将角色数据范围校验函数的缺省值改为 `SELF`，但角色创建流程仍直接写入 `data_scope = ALL`。创建入口没有经过该校验函数，导致新建角色仍可能得到过宽的数据范围。

本次修复角色创建入口：不接受通用创建请求中的数据范围作为授权输入；创建时默认写入 `SELF`，只有独立的数据范围管理接口显式设置 `ALL` 才能扩大范围。同步增加创建行为和缺省值测试。

此外，角色数据范围多角色合并若存在未知非空值，不能再让另一个角色的 `ALL` 覆盖配置损坏。本次将该情况降为 `SELF`，并增加 `ALL + UNKNOWN` 回归断言。

## 业务范围规则

1. 普通角色未配置业务范围，不产生业务范围授权。
2. 多个有限业务范围按集合并集计算。
3. 只有独立的 `*` 表示不限范围。
4. `A,*`、`*,A`、尾逗号、连续逗号和空 token 均拒绝。
5. 角色顺序不能改变通配符与有限范围的组合结果。
6. 查询执行时，空业务范围集合必须转化为 SQL `AND 1 = 0`，不能把空集合当成不限制。
7. 平台管理员的不受限标记来自可信服务端上下文，不接受普通请求参数伪造。

## 字段权限规则

1. 未配置字段白名单不产生字段授权。
2. 多个有效角色的显式字段白名单按并集合并。
3. 只有独立的 `*` 表示不限制字段。
4. 混合通配符、空 token、畸形字段 token 均拒绝。
5. 畸形角色配置不能因为另一个角色有通配符而被忽略。

## 角色数据范围规则

1. 新建角色缺省为 `SELF`，不再缺省为 `ALL`。
2. 独立数据范围更新接口对空值采用 `SELF`。
3. 显式合法的 `ALL` 仍可由专用授权操作设置。
4. 读取多角色范围时，未知非空范围配置阻断宽权限合并，回退到 `SELF`。
5. 角色作用域与租户边界仍须独立校验；本 PR 不替代租户成员关系校验。

## 本轮涉及文件

- `OnevueRole.java`：修正字段权限空值语义注释。
- `RoleRepositoty.java`：修正业务范围与字段权限查询注释。
- `RoleServiceImpl.java`：严格规范化业务范围和字段权限；新建角色缺省 SELF；数据范围空值缺省 SELF。
- `RoleServiceImplTest.java`：覆盖缺省 SELF、显式 ALL、畸形业务范围拒绝、独立通配符。
- `AdminServiceImpl.java`：用户目录空业务范围 SQL 默认拒绝；显式通配符独立表达不限；未知数据范围阻断宽权限；字段权限默认拒绝。
- `AdminServicePermissionScopeCompatibilityTest.java`：覆盖字段权限和业务范围未配置、畸形 token 与多角色合并。
- `AdminServiceRolePermissionMergeTest.java`：覆盖通配符顺序、未知数据范围与宽权限冲突。

## 未完成事项与边界

- #2030 已验收合并；本地 unit 与 PostgreSQL IT 均已通过。
- 文中的 GitHub Actions pending 仅为提交时的历史观察，不用于验收。
- 本 PR 收紧的是用户目录与角色配置中的既有授权路径，不表示统一生产 PEP 已完成。
- PBAC/RBAC/ABAC/ReBAC 仍需在真实 Controller → Service → Repository/SQL 路径中统一决策并验证。
- MFA 只用于认证强度、新鲜度与敏感操作 step-up，不作为业务授权来源。
- 不允许为通过测试而放宽拒绝规则、跳过租户校验或绕过授权。
