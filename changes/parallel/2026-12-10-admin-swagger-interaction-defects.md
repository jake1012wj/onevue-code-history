# 2026-12-10 前端 Swagger 接口交互文档缺陷复核

## 结论

Admin Swagger 页面 PR #433 已合并，但验收未通过/未完成。Admin main 静态源码存在可复现的状态一致性缺陷；后端主线服务文档入口覆盖也未能由 PR #1595/#1596/#1597 的关闭分支证明完成。已建立 Admin #437 跟踪修复，未修改产品代码、未创建 PR、未合并或部署。

## 精确源码证据

### Admin main

- `src/pages/admin/ApiDocsPage.tsx` blob SHA：`d2f40431c6c8e3d37a33fbf8762d021b7f3509e4`
- `src/pages/admin/routes.ts` blob SHA：`8f957c507e049ef9acd5cdf236c2323de856b7ae`
- PR #433 merge SHA：`fcc557386d2684c035f3e0ce97d64e392881d99d`
- 对 merge SHA 的 push workflow Run `48352181188`：查询状态 `completed/cancelled`，不能计为 PASS。

### 前端缺陷

1. 服务切换回调先写 selectedService/draft state，再校验两个 URL。Boot 4 实验服务默认空地址时校验抛错，已写入的选择和草稿不会回滚，当前 iframe 仍保留旧地址，形成 UI 状态错位。
2. 手动加载先更新 active Swagger URL，再校验 OpenAPI URL。第二个 URL 校验失败时，Swagger iframe 已切换而 OpenAPI URL 保留旧值，形成部分提交。
3. iframe src 只绑定 activeUrl；openApiUrl 仅用于外链查看 JSON，没有明确传递给 Swagger UI。因而手动覆盖 OpenAPI URL 并不能保证 Swagger UI/Try it out 使用该 JSON。
4. iframe 无可见的加载完成、超时、失败诊断；swagger-config、JSON、JS/CSS 或跨域拦截可能仅表现为空白。

## Backend main 配置抽查

| 服务 | 配置文件 blob SHA | 主配置中的 Springdoc 路径 |
|---|---|---|
| Gateway | `4212e7333e7336e6864b59a7eeec43289906e0c9` | `/swagger-ui.html`, `/v3/api-docs` |
| System | `761a8bf447b9f0e30c41564474e493c3357655f6` | `/system/swagger-ui.html`, `/system/v3/api-docs` |
| File | `d85b9191fe95029f26ec8cf439a37fb9f7d46955` | `/file/swagger-ui.html`, `/file/v3/api-docs` |
| BPM | `6957668afc4fac220a5ccda018273f3998f33c66` | `/bpm/swagger-ui.html`, `/bpm/v3/api-docs` |
| AI Dev | `482a861d34b89248e38b35d803401a26e2f9b786` | `/ai-dev/swagger-ui.html`, `/ai-dev/v3/api-docs` |
| AI Studio | `3bb903edb5e0bbda336f3dcbb5c6901288d08b6f` | `/ai/studio/swagger-ui.html`, `/ai/studio/v3/api-docs` |
| Auth | `1b713006e48d98357eb84217499831bae464b809` | 本次读取主配置未见 Springdoc 声明；需进一步检查 profile/Nacos/Java 配置，不据此断言运行时不可用 |

PR #1595/#1596/#1597 当前均 closed / not merged。它们不能作为主线交付证据。AI Chat 的实际服务配置和 Gateway 路由尚未核验；上述配置抽查不等于真实网关访问验证。

## 修复顺序

1. 将服务切换与双 URL 加载改为先完整 parse/validate，再一次性更新状态；空地址服务显示“需配置”而不是改写当前选择。
2. 明确 Swagger UI 对 OpenAPI JSON 的实际绑定方式和优先级；服务端 swagger-config 与页面手动地址不得相互覆盖或错配。
3. 增加 iframe loading/error/timeout/retry 状态和可观测诊断；区分 UI、swagger-config、JSON、静态资源和业务请求。
4. 统一服务注册表和 Gateway 路由映射，覆盖八个生产服务及实验服务。
5. 补充单测/Playwright：空配置、无效地址、双 URL 原子切换、跨域、404/超时、config/JSON 错配、菜单/路由。
6. 逐服务真实验证 Try it out 的 BFF Cookie、CSRF、Bearer/JWT、CORS 和业务授权边界；不放宽鉴权。

## 验收状态

- Admin TypeScript/build/unit/Playwright：NOT_RUN（当前工具未执行本地 runner）。
- Backend Maven/服务启动/网关联调：NOT_RUN。
- 八服务 Swagger UI/config/JSON/assets/Try it out：NOT_VERIFIED。
- PR #433 workflow Run `48352181188`：CANCELLED，不是 PASS。
- 跟踪 Issue：Admin #437（OPEN）。
- 本轮无产品代码变更；无 PR、merge、deploy。


## 2026-12-10 后续推进：前端原子切换修复分支

已从 Admin main 创建独立分支 `fix/swagger-api-docs-atomic-switch`，基于 main `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`，当前分支 ahead 2 / behind 0。仅修改 `src/pages/admin/ApiDocsPage.tsx`，当前 HEAD `57c3de1b353fe77e536cdb52736209d5efa32d9a`，文件 blob SHA `09becee4c24ba6f40e242fd4d2ce0b17b044d01c`。

实现内容：
1. `applyUrl` 先完整 normalize Swagger UI 与 OpenAPI JSON 两个 URL，二者都成功后才提交 active state，避免半更新。
2. 服务切换同样先校验两个 URL 再提交 selected service 和草稿；Boot 4 实验服务缺少任一地址时保持原服务/文档状态并显示错误。
3. 通过 Swagger UI `url` 查询参数显式传递当前 OpenAPI JSON 地址；新窗口打开也使用同一个最终 URL。
4. 分别提示 Swagger UI 与 OpenAPI JSON 跨域风险；不改变 API 鉴权/CORS 服务端策略。
5. 增加 iframe `onLoad` 的框架加载状态说明和真实重新挂载重试按钮。明确：iframe `onLoad` 只证明浏览器触发了 frame load，不证明 swagger-config、JSON、资源或 Try it out 成功；跨域下父页面不能读取内部网络结果。

验收边界：该改动尚未执行 TypeScript、lint、unit、Playwright，也未做真实 Swagger UI 兼容性验证；精确 HEAD push workflow 查询为 0。Swagger UI 是否按当前部署版本接受 `url` 查询参数、swagger-config 的优先级和 Try it out 实际请求地址仍需浏览器实测。当前不能标记 PASS。

## Auth 配置复核纠正

前一轮局部读取 Auth application.yml 时没有看到文件末尾，误将其记录为缺少 Springdoc 路径。重新读取完整主配置确认其末尾已明确配置 `/auth/v3/api-docs` 和 `/auth/swagger-ui.html`，与 Gateway 路由一致。Admin #437 已追加纠正评论（comment `7584131905`）；撤销 Auth 路径错配风险，不再将其视为当前发现的配置缺陷。运行时请求仍 NOT_VERIFIED。

## 当前状态

- Admin 产品代码：有独立修复分支，未创建 PR、未合并。
- Admin #437：OPEN；已记录缺陷、分支进度和 Auth 结论纠正。
- Admin push workflow：exact HEAD 查询 0 runs。
- TypeScript/build/unit/Playwright：NOT_RUN。
- Backend 服务启动、网关 HTTP、Swagger config/JSON/静态资源与 Try it out：NOT_VERIFIED。
- 未部署，未修改鉴权语义。
