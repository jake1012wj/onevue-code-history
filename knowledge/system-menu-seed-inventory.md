# OneVue 系统 / 内容 / 文件 / BPM 菜单种子盘点

> 状态：SOURCE_SEED_INVENTORY / RUNTIME_DB_NOT_VERIFIED。本文从当前 Backend main 的菜单 SQL 脚本提取菜单定义和分组关系。脚本可能是开发/测试环境手工 seed；不能据此宣称生产数据库当前行完全一致。

## 1. 来源版本

- Backend main: `bcde1ca57c94334cb9d7278a689bb96657036809`
- `doc/sql/onevue-menu-system-pages.sql`: `5df283bbcb755e83ec59c12296305ed7ff5c697d`
- `doc/sql/onevue-menu-ia.sql`: `32554a870feb42c6d1fd91db461273f945eb86cf`
- `doc/sql/onevue-menu-hierarchy.sql`: `950be345651285473669657109520405edba93ce`
- `doc/sql/onevue-menu-workflow-mobile.sql`: `df545511343e64a15aa4f93d99f5f7286d91512a`
- `doc/sql/onevue-menu-cms-split.sql`: `120f712d139705f450d8668631ded32b5e986fb1`
- `doc/sql/onevue-menu-cms-links-comments.sql`: `99cb6f97cfcc6c37df23f8cf8ca863aed7678738`
- `doc/sql/onevue-menu-file-split.sql`: `4c769c5d039513a668557a5d8042c9b2053c37aa`
- `doc/sql/onevue-menu-datasource.sql`: `7d27e0dce223b95c9beaf950b5a7a3fc027682cb`
- `doc/sql/onevue-menu-jobs.sql`: `7dd89933bdbe2bf14145b6181abf28d1e662d974`
- `doc/sql/onevue-menu-db-table.sql`: `ff826a8be04d7bf950b171d463e950f416617053`
- `doc/sql/onevue-menu-entity.sql`: `dbc5cd7aa1ed809ff7bd9c86a6ce507f8e1f9184`
- `doc/sql/onevue-menu-io-sheet.sql`: `3948e61fc7ac52db553d13973026fc21b753f4c2`
- `doc/sql/onevue-menu-server-monitor.sql`: `b23ee0e84cf5f1f7e0b72baf86cc6a4fcf4c41f0`
- `doc/sql/onevue-menu-cache-monitor.sql`: `24450000af5380c4e9e9ae2f137374d0e2d7e708`
- `doc/sql/onevue-menu-data-monitor.sql`: `0f6c435d59e859600261cc93c27b18b704b7fcdd`
- `doc/sql/onevue-menu-modules.sql`: `de11e850ad276d5ab2b6c4237cf0243797319745`
- `doc/sql/onevue-menu-admin-levels.sql`: `022cbc68eff7c4298da5edaffb62063c17b3c461`
- `doc/sql/onevue-menu-menu-audit.sql`: `391e9da58056674f3e3a0fb53325c4e014f42c4b`
- `doc/sql/onevue-menu-user-audit.sql`: `dbfc18e9a3d228b3c88a4f29c20b1fd83463d16d`
- `doc/sql/onevue-menu-security-audit-merge.sql`: `df46d7d29a76474f18a559f52020d67b8456210d`
- `doc/sql/onevue-menu-internal-message.sql`: `957ec6d75a3e71cfaaf49dd64a40d512134977cb`
- `doc/sql/onevue-menu-content-message.sql`: `b9a0a0d500ffa91e62031fa3bb1724178c0393a0`
- `doc/sql/onevue-menu-biz-category.sql`: `efc277c834d2089f9954698e879317cc6a403714`
- `doc/sql/onevue-menu-change-log.sql`: `eb88211e08765b3b55546974040c0b586ea04b75`

## 2. 系统管理菜单树

IA/hierarchy scripts define `/system` with five functional groups:

| Group | path | Purpose |
|---|---|---|
| 组织管理 | `/system/org` | Users, offices, companies, posts, employees |
| 权限管理 | `/system/auth` | Roles, permissions, admin/tenant admins, security audit |
| 系统设置 | `/system/settings` | Menus, modules, config, dictionaries, areas, i18n, tenants |
| 运行监控 | `/system/monitor` | Audit, sessions, server/cache monitoring, jobs |
| 数据管理 | `/system/data` | Data sources, DB tables, entities, import/export, business categories, change logs |

### Page menus and current route mapping

| Menu | Backend path | React route key | React page |
|---|---|---|---|
| 用户管理 | `/system/user` | `users` | `UserPage` |
| 机构管理 | `/system/office` | `offices` | `OfficePage` |
| 公司管理 | `/system/company` | `companies` | `CompanyPage` |
| 岗位管理 | `/system/post` | `posts` | `PostPage` |
| 员工档案 | `/system/employee` | `employees` | `EmployeePage` |
| 角色管理 | `/system/role` | `roles` | `RolePage` |
| 菜单管理 | `/system/menu` | `menus` | `MenuPage` |
| 权限管理 | `/system/permission` | `permissions` | `PermissionPage` |
| 二级管理员 | `/system/second-admins` | `secondAdmins` | `AdminLevelPage(memberRole=ADMIN)` |
| 租户管理员 | `/system/tenant-admins` | `tenantAdmins` | `AdminLevelPage(memberRole=OWNER)` |
| 安全审计 | `/system/security-audit` | `securityAudit` | `SecurityAuditPage` |
| 租户管理 | `/system/tenant` | `tenants` | `TenantPage` |
| 参数设置 | `/system/config` | `config` | `ConfigPage` |
| 字典管理 | `/system/dict` | `dicts` | `DictPage` |
| 行政区划 | `/system/area` | `areas` | `AreaPage` |
| 国际化管理 | `/system/i18n` | `i18n` | `I18nPage` |
| 模块管理 | `/system/modules` | `modules` | `ModulePage` |
| 数据源管理 | `/system/datasources` | `datasources` | `DataSourcePage` |
| 数据表管理 | `/system/db-tables` | `dbTables` | `DbTablePage` |
| 数据实体管理 | `/system/entities` | `entities` | `EntityPage` |
| 数据导入导出 | `/system/io-sheets` | `ioSheets` | `IoSheetPage` |
| 业务分类管理 | `/system/biz-categories` | `bizCategories` | `BizCategoryPage` |
| 修改记录留痕 | `/system/change-logs` | `changeLogs` | `ChangeLogPage` |
| 审计日志 | `/system/audit` | `audit` | `AuditPage` |
| 在线会话 | `/system/session` | `sessions` | `OnlineSessionPage` |
| 服务器监控 | `/system/server-monitor` | `serverMonitor` | `ServerMonitorPage` |
| 缓存监控 | `/system/cache-monitor` | `cacheMonitor` | `CacheMonitorPage` |
| 数据监控 | `/system/data-monitor` | `dataMonitor` | `DataMonitorPage` |
| 作业监控 | `/system/jobs` | `jobs` | `JobPage` |

Known permission codes from source include `system:user:list`, `system:office:list`, `system:company:list`, `system:post:list`, `system:menu:list`, `system:role:list`, `system:permission:list`, `system:tenant:list`, `system:dict:list`, `system:employee:list`, `system:audit:list`, `system:session:list`, `system:config:list`, `system:area:list`, `system:i18n:list`, `system:security:list`, `system:monitor:data`, `system:datasource:list`, `system:job:list`, `system:biz:category`, `system:change:log`. Verify final menu permission and endpoint permissions independently.

## 3. Hidden / merged system entries

- `/system/menu-audit` (“按菜单审计”) and `/system/user-audit` (“按用户审权限”) have individual routes/components, but `onevue-menu-security-audit-merge.sql` hides both; their functionality is consolidated into Security Audit. Do not expose duplicate sidebar entries without an explicit product decision.
- `/system/org/base`, `/system/org/hr`, `/system/auth/role`, `/system/auth/admin`, `/system/auth/audit`, `/system/settings/base`, `/system/settings/data`, `/system/monitor/runtime` are hierarchy folders, not page routes. Historical groups may be hidden by migration and must not be recreated as duplicate page menus.
- `/system/permission` remains a page menu under the role/permission group.

## 4. 内容与消息、文件菜单

The `/extension` root contains message/file areas; `/content` is the content management branch.

| Menu | Backend path | React route key | React page/section |
|---|---|---|---|
| 消息推送 | `/content/messages` | `messages` | `MessagePage` |
| 站内消息 | `/extension/internal-message` | `internalMessage` | `InternalMessagePage` |
| 收件箱视图 | same message page, inbox filter | `inbox` | `MessagePage(inboxOnly)` |
| 模板管理 | `/content/templates` | `cmsTemplates` | `CmsPage(section=templates)` |
| 站点设置 | `/content/sites` | `cmsSites` | `CmsPage(section=sites)` |
| 栏目管理 | `/content/categories` | `cmsCategories` | `CmsPage(section=categories)` |
| 内容发布 | `/content/articles` | `cmsArticles` | `CmsPage(section=articles)` |
| 友情链接 | `/content/links` | `cmsLinks` | `CmsPage(section=links)` |
| 评论管理 | `/content/comments` | `cmsComments` | `CmsPage(section=comments)` |
| 文件管理 | `/extension/files` and canonical `/content/files` | `files` | `FilePage(section=files)` |
| 文件分享 | `/extension/files/file-shares` | `fileShares` | `FilePage(section=share)` |
| 我的相关文件 | `/extension/files/my-files` | `myFiles` | `FilePage(section=mine)` |
| 标签管理 | `/extension/files/file-tags` | `fileTags` | `FilePage(section=tags)` |

Historical `/content/cms`, `/content/publishing`, `/content/assets`, and old file paths may be hidden, reparented or redirected by the seed scripts. Keep compatibility routes distinct from visible menu entries.

## 5. BPM / mobile navigation

The workflow seed defines `/workflow` with two groups:

| Group | Page menu | path | React route key |
|---|---|---|---|
| 流程办理 | 待办任务 | `/workflow/todo/todo` | `bpmTodo` |
| 流程办理 | 已办任务 | `/workflow/todo/done` | `bpmDone` |
| 流程办理 | 与我相关流程 | `/workflow/todo/related` | `bpmRelated` |
| 流程办理 | 请假单管理 | `/workflow/todo/leave` | `bpmLeave` |
| 流程管控 | 流程分类管理 | `/workflow/control/categories` | `bpmCategories` |
| 流程管控 | 流程模型设计 | `/workflow/control/models` | `bpmModels` |
| 流程管控 | 流程定义管理 | `/workflow/control/definitions` | `bpmDefinitions` |
| 流程管控 | 流程实例管理 | `/workflow/control/instances` | `bpmInstances` |
| 流程管控 | 流程任务管理 | `/workflow/control/tasks` | `bpmTasks` |
| 流程管控 | 流程脚本管理 | `/workflow/control/scripts` | `bpmScripts` |
| 移动端管理 | APP版本管理 | `/extension/mobile/versions` | `appVersions` |
| 移动端管理 | APP意见反馈 | `/extension/mobile/feedback` | `appFeedback` |

The React route registry also contains `bpmForms` / `BpmFormPage`; the menu seed source for its visible path/parent still needs a dedicated source reconciliation.

## 6. Source reconciliation rules

- SQL seed scripts may be historical/manual development data. Current runtime DB is the final authority for active/hidden/deleted/status/scope/role grants.
- For every path, reconcile menu row, parent_id, component, permission, status, hidden, is_deleted, scope_type, role_menu and React route mapping.
- Duplicate, hidden, retired and compatibility entries must be marked separately from visible functional menus.
- Each active page menu must map to a stable `feature_key` and detailed contract; root/group containers are navigation structures and need no duplicate page implementation.
