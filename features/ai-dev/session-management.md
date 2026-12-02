# AI Dev：开发会话

- feature_key: `ai-dev.session-management`
- module: `ai-dev`
- status: PARTIAL (module-level capability documented; UI/menu contract not verified)
- menu_key / route / component: UNKNOWN
- source: `onevue-webflux/README.md` module definition; exact source SHA NOT_VERIFIED

## 目标
以项目为上下文管理连续开发会话，保留需求、决策、Agent 运行和交付关联。

## 功能边界
- 会话必须绑定 tenant/project/workspace。
- 会话上下文、任务计划、代码变更和验收回执之间应有可追溯关系。
- 会话切换不得改变原任务的目标 SHA、权限或 Runner 授权。
- AI Studio 的聊天/创作会话不复用此会话数据边界。

## 功能契约（待代码核实）
会话创建/恢复/归档、上下文摘要、任务关联、消息历史、权限校验、并发更新和审计。

## 验收
租户隔离、项目权限、会话切换、上下文恢复、消息顺序、归档恢复和并发冲突。

## 待核实
菜单或项目详情页入口、路由/API、消息持久化模型、上下文压缩和当前实现状态。
