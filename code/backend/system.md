# onevue-system：平台系统管理与共享平台能力

- Maven 模块：onevue-system
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：UserController.java blob 596714671be78e757cbe5c196cb77eb4c1d4061a；MenuController.java blob 85b9a4b406a100ea53773acdfef18598ad52bdb1；AdminController.java blob 7562349bf80c7241771a1b8382395dd6e459e4a2
- 迁移证据：V269__ai_configuration_navigation_modules.sql blob 188b3c2ca767a24f2d4875d84d716a4becc00ed3
- 状态：SOURCE_RECONCILED（主要平台 Controller、管理域和菜单迁移已核对；逐接口/数据表权限矩阵仍需补齐）

## 功能范围

1. 用户与租户：用户查询/维护、用户租户关系、租户上下文与平台管理员视图。
2. 组织架构：部门/办公室、公司、岗位、区域等平台组织数据。
3. 权限体系：角色、权限码、角色授权、菜单树和用户菜单权限投影。
4. 字典：字典类型、字典数据、启停/排序/备注和多语言显示。
5. 平台配置：系统配置、密钥轮换服务、Nacos 运行配置与安全审计。
6. 国际化：语言包、运行时翻译资源和 I18nRuntimeService。
7. 数据范围：DataPolicyController 和平台数据范围规则，供业务列表按用户/组织范围过滤。
8. 消息中心：站内消息、收件箱、推送记录和消息状态。
9. 会话/审计/监控：管理侧会话、操作审计、菜单审计、用户审计和内部 metrics。
10. 数据库元数据：数据源/表/实体等管理元数据入口（需按对应 Controller 和权限码逐项核验）。
11. 共享菜单迁移：集中管理菜单、权限码、角色授权和历史菜单修复脚本。

## 关键 API/权限边界

- UserController、MenuController、AdminController、DictController 等控制器分别管理用户、菜单和平台管理资源。
- 菜单与权限码以数据库迁移和运行时授权为准；前端 route key 不是后端权限。
- DataPolicy 需要按当前租户、用户、组织和平台管理员身份计算；不能把管理员全量可见规则泄漏给普通用户。
- Secret rotation 只能操作 Secret 引用/版本，不能在管理响应或审计日志中输出凭证明文。
- 内部 metrics 和跨服务内部 API 必须使用内部安全策略，不应暴露为普通管理 CRUD。

## 迁移与数据归属

- onevue-system 的 Flyway 历史已延伸到 V269，承载平台用户/角色/权限/菜单等核心 schema 变更。
- 历史迁移中也包含部分 File、AI Studio、AI Dev 资源表和权限迁移（例如 V73–V98、V269）；这反映当前共享数据库/迁移仓库的历史耦合，不代表这些产品数据的长期 owner 必须是 System。
- 新模块应使用独立 schema/迁移历史和运行账号；跨域不得以 System 的共享 Repository/Entity 作为快捷依赖。
- V269 建立 AI Configuration 目录和六个子菜单，并迁移旧角色授权；菜单完成不代表 MCP/Plugin/Vector 服务代码已迁出 AI Dev。

## 关联功能契约

- features/system/：30 份系统管理页面功能契约。
- features/cms/：6 份 CMS 页面契约。
- features/message/：消息中心契约。
- features/mobile/：移动端管理契约。
- features/security/：安全与 OAuth 契约。
- AI 菜单 V269 精确映射见 features/ai-configuration/overview.md 和 code/frontend/ai-configuration-navigation.md。

## 验收

用户/角色/权限/菜单 CRUD 与层级、角色权限继承、租户隔离、菜单可见性、数据范围、字典唯一性、配置 Secret 脱敏、语言包缓存刷新、消息收件人权限、审计不可篡改、数据库元数据权限和 Flyway 升级。当前 Maven/PostgreSQL/真实角色矩阵 NOT_RUN。
