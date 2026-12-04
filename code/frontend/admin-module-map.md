# onevue-admin：React 管理端模块与路由体系

- 仓库：jake1012wj/onevue-admin
- main SHA：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312
- 状态：SOURCE_RECONCILED（正式 route registry、AdminLayout 和管理 API 客户端已核对；全部页面与 API 的逐项映射仍需补齐）

## 应用职责

正式管理端使用 React/Vite/TypeScript，负责菜单渲染、页面路由、表单/表格交互、权限可见性、国际化和后端 API 调用。前端权限隐藏仅用于体验；后端 Controller 权限与租户隔离才是安全边界。

## 路由体系

- 路由注册文件：src/pages/admin/routes.ts，blob 1f5912a01ed19f5fbf4814e58837f7022a1b33df。
- 路由容器：src/pages/admin/AdminLayout.tsx，blob 9878506695e635c01bcac3595a959a12e039d1ea。
- 管理 API 客户端：src/api/admin.ts，blob e89159e20be88300f9c1ef82763ec0c9f999abd0。
- 当前 ROUTES 数组登记 89 个 route key，其中包含历史兼容 route；AI Studio Ollama 旧 alias 由 LEGACY_ROUTE_ALIASES 单独规范化，不再是 canonical route。
- 未知 hash route 回退 dashboard；浏览器前进/后退通过 popstate 订阅。
- AdminLayout 通过 fetchUserMenus 获取服务端菜单，PaneContent 根据 route key 映射页面；菜单点击可预加载对应页面 chunk。

## 页面功能域

| 功能域 | 代表 route key | 功能范围 |
|---|---|---|
| 平台总览/组织 | dashboard、users、offices、companies、posts、tenants、employees | 首页、用户、组织、岗位和租户 |
| 权限与配置 | menus、roles、permissions、config、dicts、areas、i18n、securityAudit | 菜单、角色、权限、配置、字典、区域、国际化和安全审计 |
| 消息与会话 | messages、internalMessage、inbox、sessions | 消息中心、收件箱和在线会话 |
| CMS | cms、cmsTemplates、cmsSites、cmsCategories、cmsArticles、cmsLinks、cmsComments | 站点、模板、栏目、文章、链接和评论 |
| 文件 | files、fileShares、myFiles、fileTags | 文件管理、分享、个人文件和标签 |
| 运维监控 | serverMonitor、cacheMonitor、dataMonitor、jobs、menuAudit、userAudit | 服务/缓存/数据监控、任务和审计 |
| 数据工具 | datasources、dbTables、entities、ioSheets、bizCategories、changeLogs | 数据源、表/实体、导入导出和变更日志 |
| BPM | bpmModels、bpmScripts、bpmCategories、bpmDefinitions、bpmInstances、bpmTasks、bpmForms、bpmTodo、bpmDone、bpmRelated、bpmLeave | 流程模型、脚本、定义、实例、任务、表单和业务流程 |
| 移动应用 | appVersions、appFeedback | 移动版本与反馈 |
| AI Assistant | aiAssistant | AI 对话入口 |
| AI Configuration | aiConfigProviders、aiConfigMcpServers、aiConfigPlugins、aiConfigVectorStores、aiConfigTools、aiComfyUi | 六个独立共享配置页面 |
| AI Dev | aiDevOverview、aiDevProjectSpace、aiDevSessions、aiDevPlans、aiDevAgents、aiDevAutomation、aiDevExecution、aiDevDelivery | 八个开发工作台页面 |
| AI Studio | aiStudioExecutions、aiStudioVersions、aiStudioAssets、aiStudioModelProfiles、aiStudioEngines、aiStudioModels、aiStudioWorkflows | 媒体创作、模型中心、工作流、执行、版本和资产 |
| SSO/OAuth | ssoApps、oauth2Clients | 单点登录应用和 OAuth 客户端 |

具体菜单名称、path、permission 以 knowledge/menu-inventory.md 和服务端菜单迁移为准；页面功能契约以 features/<domain>/ 为准。

## AI 路由兼容规则

- aiConfiguration → aiConfigProviders：旧聚合入口只跳转 Provider 页面。
- aiDevWorkspace / aiDevProjects → aiDevProjectSpace。
- aiDevTasks → aiDevPlans。
- aiDevWorkflows → aiDevAutomation。
- aiDevExecutions → aiDevExecution。
- aiStudioOllama → aiStudioModels。
- AI Assistant、AI Configuration、AI Studio 与 AI Dev 必须保持各自菜单/权限域，不得因页面共享组件而合并业务归属。

## 权限和菜单边界

- 菜单来自后端 fetchUserMenus；前端 route registry 不能自行创建权限。
- 若 /ai 根菜单缺失但授权后代存在，可依据真实授权菜单构造导航；若服务端明确标记隐藏/禁用，必须 fail closed。
- 直接输入 hash 不得绕过服务端权限；无权限 API 请求仍必须由后端拒绝。
- i18n key、菜单 path、route key 和 component 是四个不同概念，变更时需同步核对。

## 组件与 API 约束

- PaneContent 负责 route → page component 映射；ROUTE_LOADERS 负责 chunk 预加载。
- API 客户端集中在 src/api，使用统一 http client 和 unwrapEnvelope；错误码/traceId 保持可观测。
- 表格分页、纵向/横向滚动应使用统一组件契约；页面必须保留调用方明确传入的 scroll/pagination 配置。
- 模型推理类长请求需独立 timeout；普通 CRUD 保留短 timeout，避免全局放大请求超时。
- Provider 模型目录、版本列表、会话/项目切换等异步页面必须使用 request sequence/abort/identity guard，旧请求不得覆盖新状态。

## 验收

路由完整性、服务端菜单权限、直接 hash fail-closed、旧路由 alias、i18n 中英文、懒加载/预加载、表格分页/滚动、请求竞态、长请求 timeout、认证 E2E、TypeScript、ESLint、Vite build 和 Playwright。当前本地 TypeScript/ESLint/Vite/Playwright NOT_RUN。
