# 2026-12-10 Swagger 三轮后端 PR 未合并原因与当前收敛方案

## 一、核查范围与实时基线

本记录核对 GitHub PR 元数据、Backend main 分支、分支 compare、工作流和当前 Admin 修复分支。

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- Admin Swagger 修复分支：`fix/swagger-api-docs-atomic-switch`
- Admin 修复 HEAD：`eb142a90d970e64c950dfed39adbfcc94a5ce191`

## 二、三个后端 PR 为什么没有合并

| PR | 分支 / HEAD | 当前状态 | 实际原因 |
|---|---|---|---|
| Backend #1595 | `fix/system-openapi-gateway-paths` / `ef358740fd4f6bb60a7063cb1b5295307f0d874c` | CLOSED，MERGED=false，Draft | PR 正文明确说由 #1596 替代；没有独立验收/合并。 |
| Backend #1596 | `feat/all-services-openapi` / `60ea6a543a15feec36e2a494c8f36036bdc35c43` | CLOSED，MERGED=false，Draft | PR 正文明确分支落后 main 18 commits 且分叉，剩余变更重整到 #1597。 |
| Backend #1597 | `feat/all-services-openapi-current` / `95bb3a9db8f27d802528edaa7585c0847c3a06ca` | CLOSED，MERGED=false，Draft | PR 正文称当前 main 合并后无剩余 diff，但实时 compare 不支持该结论。 |

### #1597 的关键状态矛盾

2026-12-10 实时执行 Backend 当前 main 与 #1597 HEAD compare：

- status：`diverged`
- ahead_by：14
- behind_by：131
- merge-base：`c7c0be95ad941f68cf328be0febc3050fc1533b0`
- 差异文件：14 个，涉及多个服务 OpenApiConfiguration、Gateway SecurityHeadersWebFilter、测试和 Nacos 配置。

因此：
- #1597 的 CLOSED 不等于 MERGED。
- PR API 的 merge_commit_sha 字段不能单独作为 merged 证据；其 merged=false 才是权威状态。
- PR 正文“no remaining diff”与实时 compare 不一致，需要纠正历史记录。
- 旧分支不应原样合并或整批重放，因为当前 main 已经含有多项 Swagger 实现。

### CI 证据如何理解

#1597 HEAD 的 backend-ci Run `48350748649` 当前查询为 completed/success，包含 Unit tests、PostgreSQL integration tests，并运行了 `SecurityHeadersWebFilterTest` 相关覆盖。它是有效的旧 HEAD CI 成功证据，但并不证明：
- 八服务 Swagger UI HTML/redirect 都可访问；
- swagger-config、JS/CSS、OpenAPI JSON 通过 Gateway 完整加载；
- operation-level security 与实际接口策略一致；
- BFF Cookie + CSRF 和 Bearer/JWT Try it out 成功且不绕过授权。

因此不能用“CI success”替代 Swagger 专项端到端验收，也不能把它写成当前 main 的 PASS。

## 三、前端分支状态

### 已合并的初始页面

Admin PR #433 已于 2026-12-09 合并：
- merge SHA：`fcc557386d2684c035f3e0ce97d64e392881d99d`
- merge SHA push workflow Run `48352181188` 为 cancelled；当时三个 job 未形成可核验测试 PASS。
- 页面存在不代表八服务后端 Swagger 链路已验收。

### 当前修复分支

- 分支：`fix/swagger-api-docs-atomic-switch`
- HEAD：`eb142a90d970e64c950dfed39adbfcc94a5ce191`
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- compare：ahead 12 / behind 0，未分叉。
- 页面文件 blob：`4a95c08746430eb4de7c2385e2b99194ffda5894`
- E2E 文件 blob：`f2af64dcab7d173d28a1d9391db38656136ed28f`
- push workflow 查询未返回该 HEAD 的可核验 run。

该分支修复了服务切换双地址原子校验、无效配置回滚、自定义地址标识、iframe 状态提示/重载，并新增 Playwright。仍未取得 TypeScript/ESLint/build/authenticated Playwright 运行证据。

### 必须遵守的 Swagger UI 语义

- 外层 OpenAPI JSON 链接是独立查看原始 JSON，不代表它控制 iframe 内 Swagger UI 的 spec。
- 内嵌 Swagger UI 实际加载哪个 spec，由目标服务的 `swagger-config` 决定。
- 不使用 `?url=` / 不开启 `queryConfigEnabled` 作为任意 spec 覆盖捷径。
- iframe onLoad 仅表示 frame 导航完成，不等于 swagger-config、OpenAPI JSON、接口调用成功。

## 四、为什么会形成三次分支而不是一个可合并结果

综合 PR 元数据、compare 和 diff，主要过程性问题是：

1. #1595 被关闭替换前，没有形成可持续集成的主线分支。
2. #1596 直到落后 18 commits 且分叉才被发现并替换，说明同步 main 与差异复核不够及时。
3. #1597 继续依赖旧基线；后续 main 大幅前进，最终出现 14 ahead / 131 behind。关闭说明与实时 compare 不一致。
4. 多服务 Swagger 改动同时涉及依赖、服务路径、Gateway 路由、安全头、OpenAPI security、前端 iframe；没有把“配置接通”与“真实接口安全可交互”分成明确验收层。
5. 仅注册 SecurityScheme 不等于 operation-level security；全局声明 bearer/session 也不能准确表示公开 Auth 端点与写请求 CSRF 差异。
6. 过滤器单测和通用 CI 成功不能替代八服务 Gateway HTTP 集成测试。

## 五、唯一后续工作流

Backend 跟踪 Issue：`onevue-webflux#1610`
Admin 跟踪 Issue：`onevue-admin#437`

### Backend #1610

以 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` 重新做八服务矩阵：
1. 检查依赖、UI/JSON 路径、Gateway route、服务安全链；
2. 逐文件区分已存在、缺失、冲突，禁止原样重放旧 14 文件；
3. 根据真实 Controller/Router 安全策略绑定 operation-level security；
4. 公开 Auth endpoints 保持公开；读写操作分别标注；只对实际 BFF CSRF 写请求要求 CSRF；
5. Gateway IT 覆盖 HTML、redirect、swagger-config、JS/CSS、JSON 和安全响应头；
6. 真实 Cookie/BFF + CSRF、Bearer/JWT Try it out 和业务授权拒绝；
7. 八服务 Gateway HTTP smoke。

### Admin #437

1. 保持当前 12 commits、behind=0 的单一修复分支；
2. 执行本地 exact SHA TypeScript、ESLint、build；
3. 运行 authenticated Playwright，验证双地址原子切换、服务选择、自定义地址、iframe reload；
4. 与 Backend #1610 的服务目录和实际 swagger-config 语义联调。

### 分支治理规则

- 不再连续创建“替代 PR”而不记录旧 PR 未合并的原因。
- 每个任务只保留一个活跃集成分支；从最新 main 创建，变更期间定期 compare。
- 分支超过可控漂移时先停止堆叠，先 rebase/重放差异，再继续。
- PR close 不等于 merge；以 merged=true 和真实 merge commit 为准。
- CI success 仅代表实际执行的 jobs；不把通用 CI 代替专项 E2E。
- exact SHA 记录命令、退出码、测试数、失败摘要和日志路径；未执行 NOT_RUN，未验证 NOT_VERIFIED。
- 不自动创建 PR、不合并、不部署，需用户明确批准。

## 六、状态汇总

| 项目 | 状态 |
|---|---|
| #1595/#1596/#1597 合并 | 均未合并 |
| #1597 旧 HEAD backend-ci | CI completed/success；仅覆盖实际 jobs |
| 八服务 Swagger Gateway 完整链路 | NOT_VERIFIED |
| Admin #433 初始页面 | 已合并；精确 merge SHA workflow cancelled |
| Admin atomic-switch 分支 | ahead 12 / behind 0 |
| Admin exact-SHA build/E2E | NOT_RUN |
| 真实 Cookie/CSRF/JWT Try it out | NOT_VERIFIED |
| 创建新 PR / 合并 / 部署 | 未执行 |
