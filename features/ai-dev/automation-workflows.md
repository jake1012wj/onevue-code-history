# AI Dev：自动化工作流

- feature_key: `ai-dev.automation-workflows`
- menu: 自动化工作流
- path: `/ai-dev/automation`
- component: `ai-dev/AiDevWorkflowsPage`
- permission: `ai:dev:workflow:read`
- status: IMPLEMENTED (menu and route registered; executable capabilities remain separately gated)

## 目标
配置和管理 AI Dev 多阶段开发工作流，按需求分析、代码编写、评审、测试与验收阶段分配 Agent/模型。

## 边界
此菜单属于 Java 开发编排；AI Studio 工作流编排是图片/视频生成节点图，不能复用同一业务菜单或状态机。

## 关键约束
- Agent role model、MCP、插件、向量库和项目工作区按租户/项目范围授权。
- Shell、网络和 Git 写入默认关闭，执行必须经隔离 Worker、grant 和审计。
- 超时/取消/失败不得被重试逻辑伪装成成功。

## 验收
工作流版本、节点依赖、角色绑定、MCP/插件授权、并发/取消、失败恢复、权限和审计。

## 待核实
当前支持的节点类型、工作流执行能力、API/持久化结构和当前 local acceptance。
