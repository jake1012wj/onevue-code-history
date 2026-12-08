# AI 配置中心前端导航与页面映射

日期：2026-12-04
Frontend main：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312

## 导航层级

AI (/ai) → AI 配置 (/ai/configuration) → 六个独立子菜单。AI Assistant 与 AI Studio 是 AI 域内独立入口；AI Dev 根节点为 /ai-dev。

| route key | path | 页面入口 | section/mode |
|---|---|---|---|
| aiConfigProviders | /ai/configuration/providers | AiProvidersConfigurationPage | providers |
| aiConfigMcpServers | /ai/configuration/mcp-servers | AiMcpServersConfigurationPage | mcp-servers |
| aiConfigPlugins | /ai/configuration/plugins | AiPluginsConfigurationPage | plugins |
| aiConfigVectorStores | /ai/configuration/vector-stores | AiVectorStoresConfigurationPage | vector-stores |
| aiConfigTools | /ai/configuration/tools | AiToolsConfigurationPage | tools |
| aiComfyUi | /ai/configuration/comfyui | AiComfyUiConfigurationPage | ComfyUI read-only |

## 兼容路由

- aiConfiguration 是旧聚合入口，规范化到 aiConfigProviders；不得新建同名独立菜单。
- aiStudioOllama 规范化到 aiStudioModels；不再保留单独 Ollama canonical route。
- AI Dev 五个旧书签 alias 规范化到当前八个 canonical route，不得重新生成旧菜单。

## 页面实现

- 五个配置 section 共用 AiConfigurationPage 和 src/api/aiConfiguration.ts，按 active section 只加载所属配置域。
- 独立 ComfyUI 页面复用 AiStudioEnginesPage(mode=comfyui)，并过滤 Ollama inventory、Provider capacity、Model Agent 等 AI Studio 专属请求。
- Provider 模型目录请求使用 per-provider request ID；完整刷新使旧请求失效；过期响应不得覆盖新目录或清除当前 loading 状态。
- 配置表分页默认 10，支持 10/20/50/100；表格区域应有纵向/横向滚动。
- 权限在菜单与 API 两侧校验；前端隐藏按钮不是安全边界。

## 关键源文件

- src/pages/admin/routes.ts blob 1f5912a01ed19f5fbf4814e58837f7022a1b33df。
- src/pages/admin/AdminLayout.tsx blob 9878506695e635c01bcac3595a959a12e039d1ea。
- src/api/aiConfiguration.ts blob 78e6a0594ced4c1e0fe468700b98f06620c6fb91。
- src/pages/admin/AiComfyUiConfigurationPage.tsx blob a3a0f9140be91d2ad6d029f880d054601804a967。
- Backend V269 migration blob 188b3c2ca767a24f2d4875d84d716a4becc00ed3。

## 验收

菜单树/权限、直接 hash fail-closed、六页面加载隔离、分页/滚动、Provider 请求竞态、ComfyUI 与 Ollama 隔离。当前本地 TypeScript/ESLint/Vite/Playwright NOT_RUN；CI 不可见步骤的 FAILURE 不作为源码失败或 PASS。
