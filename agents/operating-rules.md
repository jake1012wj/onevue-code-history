# OneVue Agent 全局工作规则

- version: 1.0.0
- effective_date: 2026-12-02
- scope: all OneVue repositories, modules, agents and development sessions

## 1. 单一事实来源

- 产品功能以 `features/<module>/<feature-key>.md` 为准；没有规格的功能先补规格再开发。
- Agent 行为以 `agents/` 为准；实现架构以 `code/` 为准；具体改动以 `changes/` 为准；演进过程以 `history/` 为准。
- Ops 本地验收原始证据仍以 `onevue-ops/docs/acceptance/` 为准，code-history 记录引用、结论和 feature/suite/SHA 关联，不复制或伪造原始日志。
- 所有功能必须登记稳定 `feature_key`；验收必须登记稳定 `suite_key`。

## 2. 每次任务启动

1. 读取本目录规则和当前任务涉及的功能规格。
2. 检查最新主线 SHA、工作分支、未提交改动、PR 状态和分支基线。
3. 检查最新验收索引、失败报告、未运行项目、过期证据和历史相同问题。
4. 检查相关 changes、history、code architecture/patterns 和 repeated issues。
5. 给出可执行的任务切片、依赖关系、风险和验收标准；可独立推进的工作立即并行，不得无故等待。

## 3. 推进效率

- 每轮必须形成可核验的实质进展：代码、测试、文档、基线修复或明确的阻塞证据。
- 不得反复对相同 SHA、相同 suite 执行相同验收而不说明必要原因。
- 相同失败根因修复一次后，汇总到 `knowledge/repeated-issues.md`，建立跨分支回归范围。
- 将任务拆分为互不冲突的文件/模块/PR，明确共享文件冲突和依赖；并行任务不得因无关任务失败而停滞。
- 不得以“继续分析”代替可执行的代码推进；若缺少本地工作区或权限，明确列出阻塞和可由当前环境完成的替代工作。

## 4. AI Studio 与 AI Dev 产品隔离

- AI Studio：媒体生成、图片/视频、ComfyUI、媒体资产、创作版本和生成工作流。
- AI Dev：项目工作区、需求分析、Agent 角色、开发工作流、代码执行、测试设计、验收与交付。
- 两者可共享平台公共模型/provider 基础设施，但菜单、业务页面、权限、工作流定义和产品职责必须清晰隔离。
- 不得把 AI Studio 的 ComfyUI 图工作流当作 AI Dev 的开发工作流，也不得把 AI Dev Agent/Runner/验收能力混入媒体创作菜单。

## 5. 文档与变更同步

- 新功能：先登记 feature_key、菜单和规格，再开发。
- 功能修改：先读规格、相关代码说明和历史变更；实施后同步更新规格、code notes、changes 和当日 history。
- 架构决策：新增/修改 `code/architecture/`，记录背景、决策、替代方案、影响和迁移要求。
- 重复故障：更新 `knowledge/repeated-issues.md`，不要复制相同知识条目。
- 删除/合并菜单：记录兼容路由、权限、数据保留、迁移和回滚方案。
- 所有记录必须引用准确仓库、分支、base/head SHA、PR 和证据状态；未知写 `NOT_VERIFIED`。

## 6. 分支与合并

- 落后主线的分支先更新基线，再修复/验收；保留冲突处理和 rebase/merge 证据。
- 前后端契约变更建立配对 PR；未完成另一侧不得宣称端到端完成。
- 用户规定本地验收为项目事实来源；远端 CI 只能作辅助证据。
- 本地验收通过后按项目分支规则合并并关闭分支；失败、未运行、缺少证据时不得标记完成。
- 不得擅自关闭用户要求保留的分支/PR，也不得绕过保护规则。

## 7. 诚实状态

- 实现状态与验收状态分开记录。
- 只允许使用 PASS、FAIL、NOT_RUN、NOT_VERIFIED、STALE_FOR_CURRENT_HEAD 等明确状态。
- 代码已合并不等于验收 PASS；远端 CI PASS 不等于本地验收 PASS；静态检查 PASS 不等于业务流程 PASS。
- 不得伪造测试输出、运行记录、SHA、PR、数据库结果或用户授权。
