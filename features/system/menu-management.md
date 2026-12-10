# 菜单管理

- feature_key: `system.menu-management`
- menu: 菜单管理
- path: `/system/menu`
- component: `system/MenuPage` / React `MenuPage`
- permission: `system:menu:list`（页面操作另有 `system:menu:edit` / `system:menu:delete`）
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理动态菜单树、导航路径、组件映射、权限码、可见状态和排序。

## 页面能力
树形表格、名称/路径搜索、父菜单选择、目录/页面/按钮类型、组件、图标、permission、sort、status、visible、keepAlive、scopeType；新增、编辑、删除、启停、子菜单和按钮权限创建、批量排序保存；分页加载。

## 关键约束
- 菜单管理的数据库树是侧边栏的事实来源，不能只改前端静态路由。
- 菜单权限与按钮/API 权限分开；菜单可见不代表 API 获得授权。
- 删除有子节点的菜单必须拒绝或要求显式迁移；不能产生孤儿节点。
- path/component 必须与 AdminRoute/Page mapping 一致。

## 验收
菜单树、分页搜索、CRUD、启停、排序、父子关系、组件映射、权限过滤、隐藏/停用、租户 scope、删除保护、动态刷新和角色授权。

## 2026-12-10 框架调整开发基线

专项计划：`knowledge/authorization-priority-execution-plan-20261210.md`。菜单功能开发必须以当前 Backend/Admin main 和本契约为准；历史验收分支只提供问题证据和可迁移回归场景。

### 菜单与授权边界
- 数据库菜单树是动态导航的事实来源；React route registry 是页面组件映射。两者必须映射核对，但不是一一对应关系。
- 菜单可见性、菜单访问权限、按钮/接口权限和数据级授权是不同控制面。隐藏菜单或隐藏按钮不构成服务端安全控制。
- 菜单父子关系、租户 scope、组件路径、权限码和状态变更必须由服务端校验；删除父节点前必须明确子节点迁移/拒绝策略。
- 角色 grants 与菜单资源定义分开管理；菜单编辑不应暗中替换角色授权快照。

### 数据策略配置（当前限制）
- 菜单数据策略当前仅是配置/schema/绑定管理，不表示查询时已经执行数据过滤。
- 已知授权资源树摘要将其标记为 `MENU_CONFIGURATION_ONLY_NOT_ENFORCED`；在服务端领域 PEP 未完成前，不得对外宣称列表、详情、统计、导出或后台任务已按该策略隔离。
- 当前菜单数据策略编辑器属于独立功能分支，不代表已经合并到 main 或生产启用。其 API/UI 变更必须在合并前复核 DTO、租户边界、权限点、revision 冲突和服务端开关。

### 开发顺序
1. 先核对当前菜单 seed/Flyway、运行时菜单数据、React route keys、AdminLayout 页面映射和权限码。
2. 复用现有 Authorization Resource Catalog GET，不重复增加相同目录接口。
3. 明确菜单资源、按钮子资源、角色授权快照与菜单数据策略配置的 API/DTO/revision 边界。
4. 菜单与角色授权跨层写入需全量预校验、事务原子性、审计和并发 revision 检查。
5. 每个新增/修改 Endpoint 在 JavaDoc 或 Swagger 注解上方标注真实调用位置；前端调用位置必须落到 API 文件、导出函数、页面和调用函数，内部调用需列出真实类/方法。

### 验收矩阵
- 菜单树：父子关系、循环引用、孤儿节点、排序、分页、状态和租户 scope。
- 路由映射：route key、component、旧 alias 兼容、动态菜单与页面映射。
- 授权联动：菜单与按钮权限分离、角色 grants snapshot、缓存刷新、无权限拒绝。
- 数据策略：配置读写、schema 白名单、revision 冲突；必须明确运行时策略未执行，除非后端 PEP 已有真实调用链与跨层证据。
- API 文档：调用位置注释覆盖和待核实清单。
- 本地 Runner 未执行标记 NOT_RUN；历史 SHA 的 PASS 不可复用为当前 HEAD PASS。
