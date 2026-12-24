# V328 菜单数据策略级联与软删除残留审计（2026-12-25）

## 核查基线
- Backend main：`206ee09e2074959259cb019ae7029725b1639bee`
- 约束分支：`docs/v328-navigation-lock-order-gate-20261225`
- Backend 新增章节：A.29.4.13
- 本记录为 Migration/Repository 静态审计，不包含真实数据库数据或执行验收。

## 已确认的外键链路

1. V1 baseline：`onevue_role_menu.menu_id -> onevue_menu(id) ON DELETE CASCADE`。
2. V285：`onevue_menu_data_policy.menu_id -> onevue_menu(id) ON DELETE CASCADE`。
3. V310：`onevue_role_menu_data_policy_binding(tenant_id, menu_id, schema_key)` 引用 `onevue_menu_data_policy` 对应唯一键，`ON DELETE CASCADE`。
4. 当前物理删除菜单会级联删除 role-menu 关联、menu_data_policy 策略定义，并通过第二级 FK 删除角色数据策略绑定。

## 软删除后的读取差异

- `MenuDataPolicyRepository.findSummaries/find/menuVisible/save` 对菜单有软删除过滤。
- `RoleMenuDataPolicyBindingRepository.isGrantedMenuPolicy` JOIN 菜单和策略，要求 MENU、启用、未软删除、作用域一致。
- `RoleMenuDataPolicyBindingRepository.findByRole` 只 JOIN 有效角色，不 JOIN 菜单/策略，不过滤菜单软删除状态；软删除后仍可能返回历史绑定。
- V285 策略表有 `CHECK (enabled = FALSE)`，当前策略配置不能被描述为已启用的数据过滤能力。保留记录的主要风险是管理读取、生命周期语义和未来恢复，而非当前已生效数据过滤绕过。

## 对 N2/V328 的要求

- 菜单生命周期迁移必须同时处理 role-menu、menu_data_policy、role_menu_data_policy_binding 三类遗留关系。
- 明确软删除时保留/停用/归档策略定义与绑定，恢复时是否恢复历史引用。
- 只读预检增加按 menu_id 统计策略定义、角色绑定、软删除菜单绑定数量、租户作用域和 Schema/菜单类型一致性。
- V328 新 Navigation Binding 的 RESTRICT 删除语义不能与旧策略 FK 级联形成未定义的混合合同。
- 不得把旧数据策略绑定转成新 RBAC Grant；PEP 继续 OFF。

## 交付
- Backend 分支：`docs/v328-navigation-lock-order-gate-20261225`
- Backend commit：`a5bd5ab02b282b70159d268d939c344d351ddfcc`
- Backend 文档 Blob：`4c4d35367dbcccae0e7131398b95e3b8d0e56bf9`
- 新增章节：A.29.4.13

## 验收状态
- 源码级 Migration/Repository 外键链路：完成。
- 目标数据库数据数量：NOT_VERIFIED。
- SQL/Java 25 编译/单测/PostgreSQL IT：NOT_RUN。
- 业务代码改动：无。
- V328/N2/软删除/恢复：NOT_IMPLEMENTED。
- PEP：OFF；Outbox Worker：OFF。
