# AI Dev：任务与计划

- feature_key: `ai-dev.task-plans`
- menu: 任务与计划
- path: `/ai-dev/plans`
- component: `ai-dev/AiDevTasksPage`
- permission: `ai:dev:task:read`
- status: IMPLEMENTED (menu and route registered; stage coverage and UI behavior require evidence)

## 目标
管理开发任务生命周期、需求分析结果、计划预览、阶段产物与任务事件。

## 功能边界
需求分析、TEST_DESIGN、人工评审、TEST_EXECUTION 和 ACCEPTANCE_ANALYSIS 是任务阶段/功能，不可将一个阶段页面误写成整个生命周期已完成。

## 关键约束
- READY plan 必须有稳定 digest；不可变 plan 与 runtime snapshot 绑定。
- 任务状态转换必须幂等、并发安全并记录事件。
- 只有接受的 TEST_DESIGN 才能提供执行 selector；没有可信 Runner evidence 时验收状态必须为 NOT_RUN。
- 不将模型生成文本作为 PASS 证据。

## 验收
创建/编辑、plan preview、READY gate、digest 变化、阶段流转、事件历史、取消/重试、租户隔离和权限。

## 待核实
完整 UI tabs、计划字段、API、事件 schema 和当前 local acceptance。
