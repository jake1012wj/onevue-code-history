# OneVue 正式 React 管理端菜单与路由盘点

> 状态：**ROUTE_REGISTRY_INVENTORIED / RUNTIME_MENU_RECONCILIATION_PENDING**  
> 本文件记录当前正式 React 管理端代码中的页面路由注册；它不冒充数据库当前菜单行数。侧边栏由后端 `fetchUserMenus` 动态返回，最终菜单名称、父子层级、隐藏/停用、租户范围和角色授权必须再与运行时 `onevue_menu` / `onevue_role_menu` 核对。

## 1. 盘点来源与版本

| 来源 | 精确版本 |
|---|---|
| React 管理端 main | `d977bf2677a0001c0ceed829c1afa9d32caebda9` |
| `src/pages/admin/routes.ts` blob | `2e73b513e2bfe5304329459377ef5c363d12a43a` |
| `src/pages/admin/AdminLayout.tsx` blob | `98bbe8f66225381d9392e95d392ca2b66be31e71` |
| `src/pages/admin/navI18n.ts` blob | `fd128704f568c9508aa81ffa77f2fdffe4ce3dfd` |
| Backend main | `bcde1ca57c94334cb9d7278a689bb96657036809` |
| AI Studio navigation migration | `onevue-system/.../V188__ai_studio_navigation_menu.sql` |
| AI Dev initial navigation migration | `onevue-system/.../V201__ai_dev_workbench_navigation.sql` |
| AI Dev canonical eight-area migration | `onevue-system/.../V212__ai_dev_eight_area_navigation.sql` |

## 2. 路由注册统计

- 路由注册表共 **83** 个 key。
- 其中 **78** 个 canonical route keys。
- **5** 个旧书签别名：只负责兼容旧 hash，不应重新生成旧菜单。
- AdminLayout 对 canonical route keys 均有页面组件映射：是。
- 页面组件映射与数据库菜单不是一一对应：例如一个页面组件可由多个路由 section 复用；目录/按钮类型菜单也不一定有独立页面。

## 3. Canonical 页面路由目录

| 模块 | route key | 页面组件/页面 section |
|---|---|---|
| 系统管理 | `dashboard` | `<Dashboard />` |
| 系统管理 | `users` | `<UserPage />` |
| 系统管理 | `offices` | `<OfficePage />` |
| 系统管理 | `companies` | `<CompanyPage />` |
| 系统管理 | `posts` | `<PostPage />` |
| 系统管理 | `menus` | `<MenuPage />` |
| 系统管理 | `roles` | `<RolePage />` |
| 系统管理 | `permissions` | `<PermissionPage />` |
| 系统管理 | `tenants` | `<TenantPage />` |
| 系统管理 | `dicts` | `<DictPage />` |
| 系统管理 | `employees` | `<EmployeePage />` |
| 系统管理 | `audit` | `<AuditPage />` |
| 系统管理 | `sessions` | `<OnlineSessionPage />` |
| 系统管理 | `config` | `<ConfigPage />` |
| 系统管理 | `areas` | `<AreaPage />` |
| 系统管理 | `i18n` | `<I18nPage />` |
| 系统管理 | `securityAudit` | `<SecurityAuditPage />` |
| 系统管理 | `messages` | `<MessagePage />` |
| 系统管理 | `internalMessage` | `<InternalMessagePage />` |
| 系统管理 | `inbox` | `<MessagePage inboxOnly />` |
| CMS | `cms` | `<CmsPage />` |
| CMS | `cmsTemplates` | `<CmsPage section="templates" />` |
| CMS | `cmsSites` | `<CmsPage section="sites" />` |
| CMS | `cmsCategories` | `<CmsPage section="categories" />` |
| CMS | `cmsArticles` | `<CmsPage section="articles" />` |
| CMS | `cmsLinks` | `<CmsPage section="links" />` |
| CMS | `cmsComments` | `<CmsPage section="comments" />` |
| 文件 | `files` | `<FilePage section="files" />` |
| 文件 | `fileShares` | `<FilePage section="share" />` |
| 文件 | `myFiles` | `<FilePage section="mine" />` |
| 文件 | `fileTags` | `<FilePage section="tags" />` |
| 系统管理 | `modules` | `<ModulePage />` |
| 系统管理 | `secondAdmins` | `<AdminLevelPage memberRole="ADMIN" title={t('nav.secondAdmins')} description={t('adminLevel.secondDesc')} />` |
| 系统管理 | `tenantAdmins` | `<AdminLevelPage memberRole="OWNER" title={t('nav.tenantAdmins')} description={t('adminLevel.ownerDesc')} showTenant />` |
| 监控/数据 | `serverMonitor` | `<ServerMonitorPage />` |
| 监控/数据 | `cacheMonitor` | `<CacheMonitorPage />` |
| 监控/数据 | `dataMonitor` | `<DataMonitorPage />` |
| 系统管理 | `jobs` | `<JobPage />` |
| 系统管理 | `menuAudit` | `<MenuAuditPage />` |
| 系统管理 | `userAudit` | `<UserAuditPage />` |
| 监控/数据 | `datasources` | `<DataSourcePage />` |
| 监控/数据 | `dbTables` | `<DbTablePage />` |
| 监控/数据 | `entities` | `<EntityPage />` |
| 监控/数据 | `ioSheets` | `<IoSheetPage />` |
| 监控/数据 | `bizCategories` | `<BizCategoryPage />` |
| 监控/数据 | `changeLogs` | `<ChangeLogPage />` |
| BPM | `bpmModels` | `<BpmPage />` |
| BPM | `bpmScripts` | `<BpmScriptPage />` |
| BPM | `bpmCategories` | `<BpmCategoryPage />` |
| BPM | `bpmDefinitions` | `<BpmDefinitionPage />` |
| BPM | `bpmInstances` | `<BpmInstancesPage />` |
| BPM | `bpmTasks` | `<BpmTaskPage />` |
| BPM | `bpmForms` | `<BpmFormPage />` |
| BPM | `bpmTodo` | `<BpmTodoPage />` |
| BPM | `bpmDone` | `<BpmDonePage />` |
| BPM | `bpmRelated` | `<BpmRelatedPage />` |
| BPM | `bpmLeave` | `<BpmLeavePage />` |
| 系统管理 | `appVersions` | `<AppVersionPage />` |
| 系统管理 | `appFeedback` | `<AppFeedbackPage />` |
| AI Studio / AI | `aiAssistant` | `<AiAssistantPage />` |
| AI Dev | `aiDevOverview` | `<AiDevOverviewPage />` |
| AI Dev | `aiDevProjectSpace` | `<AiDevWorkbenchPage section="projects" />` |
| AI Dev | `aiDevSessions` | `<AiDevWorkbenchPage section="sessions" />` |
| AI Dev | `aiDevPlans` | `<AiDevWorkbenchPage section="tasks" />` |
| AI Dev | `aiDevAgents` | `<AiDevWorkbenchPage section="agents" />` |
| AI Dev | `aiDevAutomation` | `<AiDevWorkbenchPage section="workflows" />` |
| AI Dev | `aiDevExecution` | `<AiDevWorkbenchPage section="executions" />` |
| AI Dev | `aiDevDelivery` | `<AiDevDeliveryPage />` |
| AI Studio / AI | `aiStudioExecutions` | `<AiStudioExecutionsPage />` |
| AI Studio / AI | `aiStudioVersions` | `<AiStudioVersionsPage />` |
| AI Studio / AI | `aiStudioAssets` | `<AiStudioAssetsPage />` |
| AI Studio / AI | `aiStudioModelProfiles` | `<AiStudioModelProfilesPage />` |
| AI Studio / AI | `aiStudioEngines` | `<AiStudioEnginesPage />` |
| AI Studio / AI | `aiStudioModels` | `<AiStudioModelCenterPage />` |
| AI Studio / AI | `aiStudioOllama` | `<AiStudioOllamaPage />` |
| AI Studio / AI | `aiStudioWorkflows` | `<AiStudioWorkflowsPage />` |
| 系统管理 | `ssoApps` | `<SsoAppsPage />` |
| 系统管理 | `oauth2Clients` | `<OAuth2ClientsPage />` |

## 4. Legacy route aliases（仅兼容，不得重新作为菜单创建）

| 旧 route key | 规范 route key |
|---|---|
| `aiDevWorkspace` | `aiDevProjectSpace` |
| `aiDevProjects` | `aiDevProjectSpace` |
| `aiDevTasks` | `aiDevPlans` |
| `aiDevWorkflows` | `aiDevAutomation` |
| `aiDevExecutions` | `aiDevExecution` |

## 5. AI Studio 当前菜单事实（由 V188 + React 导航映射确认）

AI Studio 位于 `/ai/studio`，作为 `/ai`（AI 助手）下的独立分组。V188 迁移创建 8 个页面菜单：

| 菜单名称（迁移当前值） | path | component | permission |
|---|---|---|---|
| 模型与生成引擎 | `/ai/studio/engines` | `ai/AiStudioEnginesPage` | `ai:studio:workflow:read` |
| 统一模型中心 | `/ai/studio/models` | `ai/AiStudioModelCenterPage` | `ai:studio:model:inventory:read` |
| Ollama 模型管理 | `/ai/studio/ollama` | `ai/AiStudioOllamaPage` | `ai:studio:model:inventory:read` |
| 工作流编排 | `/ai/studio/workflows` | `ai/AiStudioWorkflowsPage` | `ai:studio:workflow:read` |
| 执行历史 | `/ai/studio/executions` | `ai/AiStudioExecutionsPage` | `ai:studio:execution:read` |
| 创作版本管理 | `/ai/studio/versions` | `ai/AiStudioVersionsPage` | `ai:studio:execution:read` |
| 图片资产库（旧名称） | `/ai/studio/assets` | `ai/AiStudioAssetsPage` | `ai:studio:execution:read` |
| 模型任务资源画像 | `/ai/studio/model-profiles` | `ai/AiStudioModelProfilesPage` | `ai:studio:model:inventory:read` |

**需要修正的已知差异：**
1. 当前迁移仍创建两个独立菜单“统一模型中心”和“Ollama 模型管理”，尚未落实“统一入口、避免重复菜单”的目标。不能把文档写成已经合并。
2. 当前 V188 数据库名称仍为“图片资产库”；React i18n 同时兼容“图片资产库”和“AI资产库”，但仅有兼容映射不代表数据库菜单已重命名。
3. “创作版本管理”页面组件 `AiStudioVersionsPage` 已在当前 React 路由映射中注册；是否所有页面行为完成，仍按其详细契约和验收证据判定。

## 6. AI Dev 当前 canonical 八大功能区（V212）

AI Dev 是 `/ai-dev` 的同级独立产品根节点，不嵌套在 AI Studio 的 `/ai` 之下。V212 将 V201 的旧六页结构改为 **八个直接子菜单**：

| 菜单名称 | path | component | permission | React route key |
|---|---|---|---|---|
| 开发总览 | `/ai-dev/overview` | `ai-dev/AiDevOverviewPage` | `ai:dev:workbench:read` | `aiDevOverview` |
| 项目空间 | `/ai-dev/project-space` | `ai-dev/AiDevProjectsPage` | `ai:dev:project:read` | `aiDevProjectSpace` |
| 开发会话 | `/ai-dev/sessions` | `ai-dev/AiDevSessionsPage` | `ai:dev:session:read` | `aiDevSessions` |
| 任务与计划 | `/ai-dev/plans` | `ai-dev/AiDevTasksPage` | `ai:dev:task:read` | `aiDevPlans` |
| Agent团队 | `/ai-dev/agents` | `ai-dev/AiDevAgentsPage` | `ai:dev:agent:read` | `aiDevAgents` |
| 自动化工作流 | `/ai-dev/automation` | `ai-dev/AiDevWorkflowsPage` | `ai:dev:workflow:read` | `aiDevAutomation` |
| 执行与验收 | `/ai-dev/execution` | `ai-dev/AiDevExecutionsPage` | `ai:dev:execution:read` | `aiDevExecution` |
| 代码交付 | `/ai-dev/delivery` | `ai-dev/AiDevDeliveryPage` | `ai:dev:delivery:read` | `aiDevDelivery` |

**权限边界：**
- 工作台根权限为 `ai:dev:workbench:read`；各功能区使用独立 read permission。
- 代码交付权限由 V212 单独增加；迁移注释明确交付能力必须等待 Git 授权和有证据的生命周期。不能把“有菜单”写成“已可安全交付”。
- V212 复用并重挂原六条菜单记录，新增 overview/delivery，并软删除旧 `/ai-dev/workbench-menu` 分组；旧 route aliases 只做书签兼容。

## 7. 运行时菜单核对状态

已核实：
- 正式 React 页面路由和组件映射（83 route keys / 78 canonical / 5 legacy aliases）。
- AI Studio 的 8 个数据库菜单页面及权限码（V188）。
- AI Dev 的 8 个 canonical 页面菜单、路径、组件和权限码（V212）。
- AI Studio 与 AI Dev 是不同根节点与不同权限命名空间。

仍待核实：
- 当前开发数据库实际 `onevue_menu` 行及父子关系、软删除/隐藏/停用状态。
- 每个租户/角色实际 `onevue_role_menu` 授权结果。
- 其余系统、文件、CMS、BPM、监控、数据治理菜单的运行时树与前端 route 对照。
- 后端迁移/seed 中可能仍存在但已隐藏/删除/重定向的历史菜单，以及孤儿 route/孤儿菜单。
- 按实际菜单节点逐项分配稳定 `feature_key`，并链接 `features/<module>/<feature-key>.md`。

## 8. 强制维护规则

每次新增/修改/删除菜单时，必须同步更新本文件、对应 feature contract、前端 route mapping、后端 menu migration/permission 和验收历史。变更记录必须注明仓库精确 SHA。不得只改菜单名而漏掉 i18n；不得只新增路由而漏掉后端菜单/权限；不得只新增数据库菜单而漏掉 React route/component。


## 9. AI canonical route → feature contract mapping

All 16 AI Studio / AI Dev canonical page routes have individual functional contracts:

| Module | path | feature_key | Contract |
|---|---|---|---|
| AI Studio | `/ai/studio/engines` | `ai-studio.engines` | `features/ai-studio/engines.md` |
| AI Studio | `/ai/studio/models` | `ai-studio.model-center` | `features/ai-studio/model-center.md` |
| AI Studio | `/ai/studio/ollama` | `ai-studio.ollama-management` | `features/ai-studio/ollama-management.md` |
| AI Studio | `/ai/studio/workflows` | `ai-studio.workflow-orchestration` | `features/ai-studio/workflow-orchestration.md` |
| AI Studio | `/ai/studio/executions` | `ai-studio.execution-history` | `features/ai-studio/execution-history.md` |
| AI Studio | `/ai/studio/versions` | `ai-studio.creative-version-workspace` | `features/ai-studio/creative-version-workspace.md` |
| AI Studio | `/ai/studio/assets` | `ai-studio.asset-library` | `features/ai-studio/asset-library.md` |
| AI Studio | `/ai/studio/model-profiles` | `ai-studio.model-resource-profiles` | `features/ai-studio/model-resource-profiles.md` |
| AI Dev | `/ai-dev/overview` | `ai-dev.overview` | `features/ai-dev/overview.md` |
| AI Dev | `/ai-dev/project-space` | `ai-dev.project-workspace` | `features/ai-dev/project-workspace.md` |
| AI Dev | `/ai-dev/sessions` | `ai-dev.session-management` | `features/ai-dev/session-management.md` |
| AI Dev | `/ai-dev/plans` | `ai-dev.task-plans` | `features/ai-dev/task-plans.md` |
| AI Dev | `/ai-dev/agents` | `ai-dev.agent-orchestration` | `features/ai-dev/agent-orchestration.md` |
| AI Dev | `/ai-dev/automation` | `ai-dev.automation-workflows` | `features/ai-dev/automation-workflows.md` |
| AI Dev | `/ai-dev/execution` | `ai-dev.execution-and-acceptance` | `features/ai-dev/execution-workspace.md` |
| AI Dev | `/ai-dev/delivery` | `ai-dev.code-delivery` | `features/ai-dev/code-delivery.md` |

AI Assistant `/ai/assistant` remains separate from AI Studio and AI Dev and requires its own feature contract. Root and folder nodes are documented as navigation containers rather than duplicate functional pages.


## 10. AI Assistant page
- `/ai/assistant` → `ai/AiAssistantPage` → `ai-assistant.chat` → `features/ai-assistant/chat.md`.
- V188 places AI Assistant under the `/ai` root; it is distinct from the AI Studio group and independent AI Dev root.


## 11. System / content / file / BPM seed inventory
- Detailed menu names, paths, React route mappings, group hierarchy, known permissions and hidden/merged legacy entries are catalogued in `knowledge/system-menu-seed-inventory.md`.
- This is source-seed evidence, not a live DB snapshot. Active runtime menu rows and role grants remain to be checked against the development database.


## 12. Non-AI canonical route → feature contract mapping

### System management and messaging
| React route key | feature_key | Contract |
|---|---|---|
| `dashboard` | `system.dashboard` | `features/system/dashboard.md` |
| `users` | `system.user-management` | `features/system/user-management.md` |
| `offices` | `system.office-management` | `features/system/office-management.md` |
| `companies` | `system.company-management` | `features/system/company-management.md` |
| `posts` | `system.post-management` | `features/system/post-management.md` |
| `menus` | `system.menu-management` | `features/system/menu-management.md` |
| `roles` | `system.role-management` | `features/system/role-management.md` |
| `permissions` | `system.permission-management` | `features/system/permission-management.md` |
| `tenants` | `system.tenant-management` | `features/system/tenant-management.md` |
| `dicts` | `system.dictionary-management` | `features/system/dictionary-management.md` |
| `employees` | `system.employee-management` | `features/system/employee-management.md` |
| `audit` | `system.audit-log` | `features/system/audit-log.md` |
| `sessions` | `system.online-session` | `features/system/online-session.md` |
| `config` | `system.parameter-config` | `features/system/parameter-config.md` |
| `areas` | `system.area-management` | `features/system/area-management.md` |
| `i18n` | `system.i18n-management` | `features/system/i18n-management.md` |
| `securityAudit` | `system.security-audit` | `features/system/security-audit.md` |
| `messages` | `message.push` | `features/message/message-push.md` |
| `internalMessage` | `message.internal-message` | `features/message/internal-message.md` |

### System data, monitoring and administration
| React route key | feature_key | Contract |
|---|---|---|
| `modules` | `system.module-management` | `features/system/module-management.md` |
| `secondAdmins` | `system.second-admin-management` | `features/system/second-admin-management.md` |
| `tenantAdmins` | `system.tenant-admin-management` | `features/system/tenant-admin-management.md` |
| `serverMonitor` | `system.server-monitor` | `features/system/server-monitor.md` |
| `cacheMonitor` | `system.cache-monitor` | `features/system/cache-monitor.md` |
| `dataMonitor` | `system.data-monitor` | `features/system/data-monitor.md` |
| `jobs` | `system.job-monitor` | `features/system/job-monitor.md` |
| `datasources` | `system.data-source-management` | `features/system/data-source-management.md` |
| `dbTables` | `system.database-table-management` | `features/system/database-table-management.md` |
| `entities` | `system.data-entity-management` | `features/system/data-entity-management.md` |
| `ioSheets` | `system.data-import-export` | `features/system/data-import-export.md` |
| `bizCategories` | `system.business-category-management` | `features/system/business-category-management.md` |
| `changeLogs` | `system.change-log` | `features/system/change-log.md` |

### CMS and files
| React route key | feature_key | Contract |
|---|---|---|
| `cmsTemplates` | `cms.template-management` | `features/cms/template-management.md` |
| `cmsSites` | `cms.site-management` | `features/cms/site-management.md` |
| `cmsCategories` | `cms.category-management` | `features/cms/category-management.md` |
| `cmsArticles` | `cms.article-publishing` | `features/cms/article-publishing.md` |
| `cmsLinks` | `cms.link-management` | `features/cms/link-management.md` |
| `cmsComments` | `cms.comment-management` | `features/cms/comment-management.md` |
| `files` | `file.file-management` | `features/file/file-management.md` |
| `fileShares` | `file.file-sharing` | `features/file/file-sharing.md` |
| `myFiles` | `file.my-files` | `features/file/my-files.md` |
| `fileTags` | `file.file-tags` | `features/file/file-tags.md` |

### BPM and mobile
| React route key | feature_key | Contract |
|---|---|---|
| `bpmTodo` | `bpm.todo-tasks` | `features/bpm/todo-tasks.md` |
| `bpmDone` | `bpm.done-tasks` | `features/bpm/done-tasks.md` |
| `bpmRelated` | `bpm.related-processes` | `features/bpm/related-processes.md` |
| `bpmLeave` | `bpm.leave-management` | `features/bpm/leave-management.md` |
| `bpmCategories` | `bpm.category-management` | `features/bpm/category-management.md` |
| `bpmModels` | `bpm.model-design` | `features/bpm/model-design.md` |
| `bpmDefinitions` | `bpm.definition-management` | `features/bpm/definition-management.md` |
| `bpmInstances` | `bpm.instance-management` | `features/bpm/instance-management.md` |
| `bpmTasks` | `bpm.task-management` | `features/bpm/task-management.md` |
| `bpmScripts` | `bpm.script-management` | `features/bpm/script-management.md` |
| `bpmForms` | `bpm.form-management` | `features/bpm/form-management.md` |
| `appVersions` | `mobile.app-version-management` | `features/mobile/app-version-management.md` |
| `appFeedback` | `mobile.app-feedback` | `features/mobile/app-feedback.md` |

### Security routes pending menu-source confirmation
| React route key | feature_key | Contract | Status |
|---|---|---|---|
| `ssoApps` | `security.sso-applications` | `features/security/sso-applications.md` | route registered; menu path/permission unknown |
| `oauth2Clients` | `security.oauth2-client-management` | `features/security/oauth2-client-management.md` | route registered; menu path/permission unknown |

### Canonical routes that are not independent visible menu functions
- `inbox`: `MessagePage(inboxOnly)` view of message data, not a separate business module.
- `cms`: legacy aggregate CMS route; current visible CMS menu is the six section routes above.
- `menuAudit` and `userAudit`: legacy routes hidden by security-audit merge; covered by `system.security-audit`.
- Legacy AI Dev aliases are already listed in section 4 and must not reappear as new menus.

**Coverage summary:** 78 canonical React route keys are now classified. Individual feature contracts exist for 74 route/page capabilities; 4 routes are views/legacy hidden entries rather than independent menus. Runtime database active menu rows and role grants remain the final verification gate.


## 13. AI Studio navigation correction in progress
- Current main (V188) still has separate model center + Ollama menu nodes and the old asset label.
- Paired Draft PRs implement the documented target:
  - Frontend #310 latest head `eb90e1f225d41b2a1874b0a7e51857b8e63e7a00`: old route/component/path map to unified Model Center; duplicate static menu removed; E2E updated.
  - Backend #1117 latest head `ceff85b2c9dd1fbb731178cc997c6529a49cb73f`: V249 hides old Ollama menu, preserves row/role grants, and renames asset label to `AI资产库`; FlywayMigrationIT asserts visible menu count and compatibility.
- Both PRs remain Draft; repaired frontend workflow and local acceptance are pending. Treat this as IN_PROGRESS, not COMPLETE.


## 14. AI Dev shared UI requirement
The eight AI Dev menu pages share `knowledge/ai-dev-ui-acceptance.md`: all tables paginate (10/20/50/100 + total), every page content area scrolls vertically, and long details have bounded internal scroll.


Expected post-merge route registry count for paired AI Studio consolidation PR #310/#1117: `aiStudioOllama` moves from canonical route to legacy alias, so the expected count becomes **77 canonical + 6 legacy aliases**. Until both PRs merge, the main-source baseline remains 78 + 5.


## 2026-12-04 AI 配置菜单精确源更新

本节以当前正式 React 路由与后端 V269 迁移为准，覆盖并修正此前“AI 配置菜单仍待拆分”的历史描述。

### AI 顶级菜单关系

- `/ai` 是 AI 业务根目录。
- AI 助手 `/ai/assistant`、AI Studio `/ai/studio`、AI 配置 `/ai/configuration` 是 AI 域内不同职责的入口。
- AI Dev 使用独立根节点 `/ai-dev`，不嵌套在 AI Studio 或 AI 配置目录中。
- AI 配置目录只管理共享 Provider、MCP、插件、向量库、工具清单和 ComfyUI 配置入口；不承载图片/视频生成页面或 AI Dev 项目/任务页面。

### 六个 AI 配置子菜单

| 菜单名称 | path | route key | React 页面 | permission |
|---|---|---|---|---|
| AI供应商 | `/ai/configuration/providers` | `aiConfigProviders` | `AiProvidersConfigurationPage` → `AiConfigurationPage(section=providers)` | `ai:config:provider:read` |
| MCP Server | `/ai/configuration/mcp-servers` | `aiConfigMcpServers` | `AiMcpServersConfigurationPage` → `AiConfigurationPage(section=mcp-servers)` | `ai:config:mcp:read` |
| 功能插件 | `/ai/configuration/plugins` | `aiConfigPlugins` | `AiPluginsConfigurationPage` → `AiConfigurationPage(section=plugins)` | `ai:config:plugin:read` |
| AI向量库 | `/ai/configuration/vector-stores` | `aiConfigVectorStores` | `AiVectorStoresConfigurationPage` → `AiConfigurationPage(section=vector-stores)` | `ai:config:vector:read` |
| 工具清单 | `/ai/configuration/tools` | `aiConfigTools` | `AiToolsConfigurationPage` → `AiConfigurationPage(section=tools)` | `ai:config:mcp:read` |
| ComfyUI配置 | `/ai/configuration/comfyui` | `aiComfyUi` | `AiComfyUiConfigurationPage` → `AiStudioEnginesPage(mode=comfyui)` | `ai:config:comfyui:read` |

目录节点：`/ai/configuration`，route key `aiConfiguration` 仅保留兼容聚合入口，旧 hash 会规范化到 AI 供应商，不作为新的独立菜单页面。

### 证据版本

- React main：`35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312`
- `src/pages/admin/routes.ts`：`1f5912a01ed19f5fbf4814e58837f7022a1b33df`
- `src/pages/admin/AdminLayout.tsx`：`9878506695e635c01bcac3595a959a12e039d1ea`
- `src/pages/admin/AiConfigurationPage.tsx`：以本轮读取的正式 main 文件为准（功能实现由共享 section 页面承载）。
- Backend main：`ccef2184ab86982d6abf764ab731fa2955f28133`
- 菜单/权限迁移：`V269__ai_configuration_navigation_modules.sql`，blob `188b3c2ca767a24f2d4875d84d716a4becc00ed3`

### 关键权限与兼容边界

- V269 创建 `ai:config:provider|mcp|plugin|vector|comfyui` 对应 read/write 权限，并迁移旧角色授权；MCP Tool Grant 另有 grant read/write 权限。
- 工具清单复用 MCP read/write 菜单权限；授权管理接口另行校验 grant 权限。
- ComfyUI 页面只读展示部署配置/运行状态；当前没有浏览器端写入部署 URL/凭据的能力。
- 当前菜单路由已拆分，不等于所有后端服务代码/数据库都已迁入 `onevue-ai-config`。MCP、Plugin、Vector 服务仍可在 `onevue-ai-dev` 源码中定位，ComfyUI 运行时归属 `onevue-ai-studio`；见 `features/ai-configuration/overview.md`。
- 前端配置表统一分页：默认每页 10 条，支持 10/20/50/100；真实本地 E2E 是否通过必须另有精确 SHA 证据。

### AI Studio Ollama 菜单兼容更新

- 当前正式 route registry 不再把 `aiStudioOllama` 当作 canonical route；旧 hash alias 规范化到 `aiStudioModels`。
- Ollama 库存、拉取/删除和详情操作归入统一模型中心；Ollama 是 AI Studio 本地模型运维能力，不属于 AI 配置目录中的 LLM Provider 凭证管理。


## 2026-12-04 AI 配置菜单精确源更新

本节以当前正式 React 路由与后端 V269 迁移为准，覆盖并修正此前“AI 配置菜单仍待拆分”的历史描述。

### AI 顶级菜单关系

- /ai 是 AI 业务根目录。
- AI 助手（/ai/assistant）、AI Studio（/ai/studio）、AI 配置（/ai/configuration）是 AI 域内不同职责的入口。
- AI Dev 使用独立根节点 /ai-dev，不嵌套在 AI Studio 或 AI 配置目录中。
- AI 配置目录只管理共享 Provider、MCP、插件、向量库、工具清单和 ComfyUI 配置入口；不承载图片/视频生成页面或 AI Dev 项目/任务页面。

### 六个 AI 配置子菜单

| 菜单名称 | path | route key | React 页面 | permission |
|---|---|---|---|---|
| AI供应商 | /ai/configuration/providers | aiConfigProviders | AiProvidersConfigurationPage → AiConfigurationPage(section=providers) | ai:config:provider:read |
| MCP Server | /ai/configuration/mcp-servers | aiConfigMcpServers | AiMcpServersConfigurationPage → AiConfigurationPage(section=mcp-servers) | ai:config:mcp:read |
| 功能插件 | /ai/configuration/plugins | aiConfigPlugins | AiPluginsConfigurationPage → AiConfigurationPage(section=plugins) | ai:config:plugin:read |
| AI向量库 | /ai/configuration/vector-stores | aiConfigVectorStores | AiVectorStoresConfigurationPage → AiConfigurationPage(section=vector-stores) | ai:config:vector:read |
| 工具清单 | /ai/configuration/tools | aiConfigTools | AiToolsConfigurationPage → AiConfigurationPage(section=tools) | ai:config:mcp:read |
| ComfyUI配置 | /ai/configuration/comfyui | aiComfyUi | AiComfyUiConfigurationPage → AiStudioEnginesPage(mode=comfyui) | ai:config:comfyui:read |

目录节点 /ai/configuration；route key aiConfiguration 仅保留兼容聚合入口，旧 hash 规范化到 AI 供应商，不作为新的独立菜单页面。

### 证据版本

- React main：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312。
- routes.ts blob：1f5912a01ed19f5fbf4814e58837f7022a1b33df。
- AdminLayout.tsx blob：9878506695e635c01bcac3595a959a12e039d1ea。
- Backend main：ccef2184ab86982d6abf764ab731fa2955f28133。
- 菜单/权限迁移 V269 blob：188b3c2ca767a24f2d4875d84d716a4becc00ed3。

### 权限与兼容边界

- V269 创建 ai:config:provider/mcp/plugin/vector/comfyui 对应 read/write 权限，并迁移旧角色授权；MCP Tool Grant 另有 grant read/write 权限。
- 工具清单复用 MCP read/write 菜单权限；授权管理接口另行校验 grant 权限。
- ComfyUI 页面只读展示部署配置/运行状态；当前没有浏览器端写入部署 URL/凭据的能力。
- 当前菜单路由已拆分，不等于所有后端服务代码/数据库都已迁入 onevue-ai-config。MCP、Plugin、Vector 服务仍可在 onevue-ai-dev 源码中定位，ComfyUI 运行时归属 onevue-ai-studio。
- 前端配置表统一分页：默认每页 10 条，支持 10/20/50/100；本地 E2E 是否通过必须另有精确 SHA 证据。

### AI Studio Ollama 菜单兼容更新

- 当前正式 route registry 不再把 aiStudioOllama 当作 canonical route；旧 hash alias 规范化到 aiStudioModels。
- Ollama 库存、拉取/删除和详情操作归入统一模型中心；Ollama 是 AI Studio 本地模型运维能力，不属于 AI 配置目录中的 LLM Provider 凭证管理。
