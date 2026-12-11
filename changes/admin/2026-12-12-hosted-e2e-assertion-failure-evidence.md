# 2026-12-12 Admin Hosted E2E 断言级失败证据与并行推进记录

## 范围与证据来源

- 仓库：`jake1012wj/onevue-admin`
- Hosted workflow run：`48816391891`
- AI Studio/video job：`150128985926`，最终 `completed / cancelled`
- AI Dev isolation job：`150128985775`，本次刷新仍为 `queued`
- 证据：GitHub Actions job steps 与原始 job log；本记录不把日志线索等同于生产根因。
- 本地独立验收：`NOT_RUN`。本轮未执行本地 Runner、Playwright、TypeScript 或构建。

## 断言级失败

1. AI Chat per-conversation model picker：`e2e/ai-chat-per-conversation-model-picker.spec.ts:120` 等待 `Local Ollama · qwen3.5:latest` 选项，120 秒超时。结合 Admin #443 已关闭前的PR描述，当前最强线索是 AI Chat 页面没有发出 Provider registry 请求；#443 仅增加E2E断言、未修改生产代码，并于 2026-12-11 关闭（未合并）。因此优先追踪页面初始化/Provider catalog hook是否调用、功能开关/权限/路由是否阻断，再检查模型目录；不要把问题简化为选项渲染超时。
2. 视频末帧续接：`e2e/ai-studio-video-last-frame-continuation.spec.ts:181` 多种样例的预期计数保持 0，10 秒超时。需先确认计数器具体监听的请求/事件，再判断服务端路径。
3. AI 路由守卫：`e2e/ai-menu-route-guard.spec.ts:49` 的 `intercepted` 为 false；登录和菜单响应检查已通过。需检查路由拦截与监听挂载时序。
4. AI Studio menu HTTP health：`e2e/ai-studio-menu-http-health.spec.ts:56` 发现 HTTP 5xx；现有日志摘录未给出足够完整的 URL/状态码，不能猜测具体接口。
5. 统一模型中心 Modelfile：`e2e/ai-studio-menu-layout.spec.ts:213` 找不到 `qwen3.5:latest`。错误上下文显示 Ollama 与 ComfyUI 服务不可用、资源数量为 0；应先核对集成测试环境依赖健康。
6. 模型中心布局：同文件 `:289` 期待旧文案“ Ollama 模型下载”，实际页面呈现“统一模型中心”并报告运行时服务不可用。需要判断是过期断言还是页面缺少能力，不能简单延长超时。
7. 模型中心菜单去重：`e2e/ai-studio-model-center-menu-dedup.spec.ts:229` 的 `injectedDuplicateNodes` 为 false；登录与菜单响应通过，但预期注入的重复节点未出现。
8. 版本血缘：`e2e/ai-studio-version-lineage-inspector.spec.ts:83` 等待条件 10 秒未满足。
9. AI 顶层导航：`e2e/ai-top-navigation-root-compat.spec.ts:61` 前置条件失败，实际菜单没有测试要求的可剥离 `/ai` 根节点。

## 作业执行与证据归档

- Job 中多个 Playwright suite 确实执行并产生断言失败；图像编辑 round-trip 最终取消，后续 Wan scheduler、视频 live refresh recovery、视频运行中重试被跳过。
- `Preserve Playwright evidence` 步骤执行成功，但原始日志明确报 `Failed to CreateArtifact: Artifact storage quota has been hit`，因此 Run Artifacts API 为空。不得将“步骤成功”误读为 Artifact 已可下载。
- Runner 诊断显示任务在自托管 macOS Runner 执行；AI Dev job 仍 queued 属于另一条独立队列状态，不能与上述测试失败混为一谈。

## 同一 Run 的其他检查

以下 Hosted Jobs 均为 `completed / success`：
- Typecheck and build：`150093425231`，包含项目引用类型检查、全仓 lint、变更文件 ESLint、guard syntax/unit、BFF session expiry contract、页面标准与 Vite build。
- Changed admin page standard：`150093425673`。
- Admin page standard unit tests：`150093425863`。

这些结果仅代表对应 Hosted Job，不代表 AI Studio/AI Dev E2E 通过，也不代表 Local Runner 通过。

## 下一步分流

- AI Chat：Admin #443 已关闭且未合并，不能再等待其CI作为诊断结果。根据PR描述“AI Chat never requests its Provider registry endpoint”，优先追踪页面初始化到Provider registry API的调用链（组件挂载、权限/功能开关、catalog hook与API client），再检查模型目录；不要仅增加超时。
- 视频续接：检查测试监听器、端点请求与事件计数器的对应关系。
- 菜单路由、顶层导航、菜单去重：核对fixture构造和真实菜单API契约，区分产品回归与测试前置条件失效。
- 模型中心：先检查集成环境 Ollama/ComfyUI 健康与资产初始化，再决定页面实现或测试断言修复。
- HTTP 5xx、版本血缘、T2I/I2I：取得具体 URL、响应、请求链或 trace 后按失败项最小修复。
- 图像编辑、Wan、视频恢复/重试：对被取消/跳过的用例分别安排执行，不能用其他suite的PASS替代。
- Runner证据：配额恢复前采用不泄露认证状态/凭据的轻量日志摘要或受控外部归档方案；不因缩减Artifact而丢失断言信息。

## 验收纪律

Hosted 与 Local 两条泳道独立。Queued 不等于执行，步骤成功不等于整个 job 成功，部分suite成功不等于全套通过。所有未实际执行的新修复测试保持 `NOT_RUN`；不重跑同一 SHA 已成功的共享检查，除非差异路径或环境专属覆盖要求。
