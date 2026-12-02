# AI Dev：Agent 角色与开发工作流编排

- feature_key: `ai-dev.agent-orchestration`
- module: `ai-dev`
- status: PLANNED_OR_PARTIAL (configurable role model is a product requirement; actual menu/API state must be verified)
- menu_key / route / component: UNKNOWN
- source: AI Dev product boundary and project requirements; exact source SHA NOT_VERIFIED

## 目标
通过可配置角色协同完成 Java 开发任务，角色包括需求分析、代码编写、验收/评审和测试；编排与工具授权必须可控。

## 角色配置边界
- 需求分析模型
- 代码编写模型
- 验收/评审模型
- 测试模型
- 每个角色记录 provider/model、能力约束、上下文/输出限制、超时与回退策略；凭证由平台公共配置提供，不在 AI Dev 重复管理。

## 编排依赖
MCP 配置、插件配置、向量数据库配置、项目工作区配置和受控 Worker。每种工具必须声明权限、输入输出 schema、租户范围、审计和失败策略。

## 安全约束
Agent 默认无 Shell/网络/Git 写入权限；通过明确授权和隔离 Worker 执行。模型输出不能直接作为已验收结果或可信 Runner 证据。

## 验收
角色隔离、模型切换、MCP/插件授权、工具 schema、超时/取消、上下文隔离、审计、拒绝越权、失败恢复和多 Agent 并发。

## 待核实
实际 Agent/工作流菜单、配置持久化实体/API、MCP/插件/向量库集成现状及当前验收证据。
