# OneVue 框架全流程手册与 GitHub 中文规范落地

- 日期：2026-12-10
- 仓库：`onevue-code-history`、`onevue-webflux`、`onevue-admin`
- 类型：文档与协作规范，不包含产品代码变更

## 本次变更

1. 新增 `knowledge/onevue-framework-development-lifecycle.md`，梳理系统模块职责、登录/请求生命周期、菜单与权限、租户安全、数据迁移、前后端开发、AI 子系统、Swagger/OpenAPI、验收、发布运维和文档治理。
2. Code History、Backend、Admin 三个 README 增加开发手册入口。
3. Backend PR #1601 标题与正文中的英文维护说明改为中文。
4. Backend Issue #1600 追加中文说明，明确中文协作规则、文档入口和当前 CI 状态。
5. 中文协作规范继续以 `knowledge/chinese-github-collaboration-standard.md` 为唯一权威来源；历史内容渐进治理，不重写历史提交。

## 本次精确提交

| 仓库 | 文件 | 提交 SHA |
|---|---|---|
| onevue-code-history | `knowledge/onevue-framework-development-lifecycle.md` | `25555751ccd57b10b72464c216249547b7a13472` |
| onevue-code-history | `README.md` | `21be21b5b4985402edb9ed8f05d3d2c7f94b609c` |
| onevue-webflux | `README.md` | `0178c77ff300ade3189c12df3b3fc8e0d14e7ba6` |
| onevue-admin | `README.md` | `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77` |

## 验收与边界

- 文档写入：GitHub Contents API 返回上述提交 SHA，属于已写入证据。
- Markdown 链接、命令和代码块：本轮未运行专门的 Markdown lint，标记 `NOT_RUN`。
- Backend PR #1601：HEAD `669e5527e8b79f761c847b0e95e4df9dd1e82624`；对应 CI Run `48382066393` 状态 `pending`，不是 PASS。
- Admin PR #434：已合并，merge SHA `c25184964625851e4fa1bc157b0e2149bee8a32f`；其 HEAD `aad8a067fbecd35dd0437789e43a4eadca8456e6` 对应 CI Run `48373662737` 状态 `queued`，不是 PASS。
- 本轮未执行 Java、前端构建、Playwright、PostgreSQL 或 Redis 验收；均为 `NOT_RUN`。
- 本文档是流程基线，不代表所有模块已完成源码核对或端到端验收。后续按 feature_key 补齐 API、表结构、菜单、按钮、权限与数据范围矩阵。
