# OneVue Agent 规则中心

本目录是 OneVue 所有开发 Agent、验收 Agent、审查 Agent 和文档 Agent 的统一规则来源。适用于 AI Dev、DSH、本地模型、ChatGPT 会话及后续接入的自动化 Agent。

## 阅读顺序

1. `operating-rules.md`：全局不可违反的工作原则。
2. `workflow.md`：任务启动、并行开发、验收修复、合并与收尾流程。
3. `roles.md`：Agent 角色、职责、输入输出和交接边界。
4. `security.md`：工具、代码、凭证、工作区和租户安全。
5. `verification.md`：本地验收、证据、失败处理和重复验收规则。
6. `handoff.md`：模型切换、会话切换、任务交接和恢复。

## 权威关系

- 产品目标和功能行为：`../features/`。
- Agent 行为和权限：本目录。
- 架构与实现依据：`../code/`。
- 单次代码变更：`../changes/`。
- 按时间排序的项目演进：`../history/`。
- 验收证据原件：`onevue-ops/docs/acceptance/`。

若仓库中的 `AGENTS.md`、本地提示词或旧 Agent 文档与本目录冲突，先记录差异，再以本目录已批准的规则为统一基线；不得静默丢弃仓库专有安全约束。需要修改全局规则时，必须更新本目录、版本和变更历史。

## 规则加载要求

每个 Agent 在执行任务前必须确认已读取本目录规则。若运行环境无法访问本仓库，必须明确报告规则未加载，不得声称已按规则执行。Agent 应将本目录规则摘要或版本写入任务交接记录。
