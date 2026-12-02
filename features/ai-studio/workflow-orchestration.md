# AI Studio：工作流编排

- feature_key: `ai-studio.workflow-orchestration`
- menu: 工作流编排
- path: `/ai/studio/workflows`
- component: `ai/AiStudioWorkflowsPage`
- permission: `ai:studio:workflow:read`
- status: IMPLEMENTED (menu and route registered)

## 目标
创建、编辑、验证和管理图片/视频生成工作流，将节点、模型依赖、输入资产与执行计划绑定。

## 边界
工作流设计属于 AI Studio；AI Dev 自动化工作流是开发流程编排，二者不能共用菜单、权限或数据实体。

## 验收
节点 schema、边/端口类型、DAG/cycle 校验、模型依赖、模板权限、版本不可变、保存/发布、输入资产绑定、资源预算和租户隔离。

## 待核实
页面支持的节点类型、完整 API、版本模型、模板管理与当前 E2E/Provider 验收。
