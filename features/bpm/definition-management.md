# BPM：流程定义管理

- feature_key: `bpm.definition-management`
- menu: 流程定义管理
- path: `/workflow/control/definitions`
- component: `bpm/DefinitionPage` / React `BpmDefinitionPage`
- permission: `bpm:definition:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理已部署流程定义及其版本、启停状态。

## 验收
部署、版本查询、激活/挂起、模型来源、定义校验、实例引用保护和审计。
## 待核实
部署/回滚策略、版本比较和 API。
