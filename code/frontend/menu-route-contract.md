# Frontend 菜单与路由契约

- status: PARTIAL
- applies_to: onevue-admin

## 约定

- 路由注册表、后端菜单记录、角色授权和页面组件是不同层次；不能把 route count 当作运行时可见菜单 count。
- 每个业务菜单对应稳定 feature_key，并记录 menu key/id、route、component、i18n key、权限码和状态。
- Legacy alias 用于兼容书签/旧入口，应标记为 alias，不作为新的可见菜单重复计数。
- 菜单隐藏/合并应保留必要的旧 ID、授权和迁移策略；不能仅删除前端 route 就认为功能完成。
- 表格统一使用分页，长页面提供明确的内容滚动容器；新增页面遵循对应 feature contract 和 UI acceptance 规范。
- 加载、空数据、错误、无权限和操作中状态必须明确呈现。

## 当前已知基线

截至 2026-12-02 已核对 React 路由注册 83 个 keys（78 canonical + 5 legacy aliases）；这不是运行时菜单数。数据库菜单和角色授权仍待只读核验。
