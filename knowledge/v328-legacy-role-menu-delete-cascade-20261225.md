# V328 物理删除与 legacy role-menu 级联审计（2026-12-25）

## 核查基线
- Backend main：`206ee09e2074959259cb019ae7029725b1639bee`
- 约束分支：`docs/v328-navigation-lock-order-gate-20261225`
- 本记录为源码静态审计，不包含真实数据库数据或执行验收。

## 已确认的行为矛盾
1. V1 baseline 的 `onevue_role_menu.menu_id` 外键引用 `onevue_menu(id)`，并设置 `ON DELETE CASCADE`。
2. `OnevueMenuServiceImpl.delete` 当前无子节点时调用物理 `onevueMenuRepository.delete(existing)`，数据库因此级联删除该菜单对应的 legacy role-menu 关联。
3. `MenuController.delete` 的 OpenAPI 描述声称角色权限码授权关系始终保留，但实际调用顺序是 menu delete → `MenuPermissionSyncService.detach` → audit。
4. `MenuPermissionSyncService.detach` 只停用菜单按钮来源，不会恢复已被外键级联删除的 `onevue_role_menu` 关联。
5. 因此接口描述与实际行为不一致：物理删除会清除该菜单关联的 legacy role-menu 行。

## 对软删除迁移的影响
- 改为逻辑软删除后，role-menu 行不再因物理删除而级联消失。
- 如果恢复菜单，历史 legacy 关联可能重新进入旧 RBAC 读取路径；需要盘点所有旧 RBAC 读取路径并明确保留、停用、迁移或清理策略。
- 新 RBAC 导航资源/Binding/Grant 必须独立建立；不能复制 legacy role-menu 关系作为新 RBAC Grant。
- PEP 保持 OFF；旧 RBAC 不得成为 PEP fallback。
- 目标环境需要只读统计 menu_id 对应 role-menu 数量、关联软删除/禁用菜单的数量、BUTTON/MENU 状态和租户作用域一致性。

## 交付
- Backend 权威文档新增 A.29.4.11。
- 分支：`docs/v328-navigation-lock-order-gate-20261225`
- Commit：`dab73667f450cd3848a1bc983f4a0b7fc135a2f7`
- 文档 Blob：`d3dafc9c42839f679224a4ef2fc795f750398a48`

## 验收状态
- 源码静态核查：完成。
- 实际数据库记录数量：NOT_VERIFIED。
- SQL 执行：NOT_RUN。
- Java 25 编译/单测/PostgreSQL IT：NOT_RUN。
- 业务代码改动：无。
- V328/N2/菜单软删除恢复：NOT_IMPLEMENTED。
- PEP：OFF；Outbox Worker：OFF。