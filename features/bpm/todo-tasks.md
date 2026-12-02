# BPM：待办任务

- feature_key: `bpm.todo-tasks`
- menu: 待办任务
- path: `/workflow/todo/todo`
- component: `bpm/TodoPage` / React `BpmTodoPage`
- permission: `bpm:task:handle`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
展示当前用户可办理的流程任务，并执行被授权的任务操作。

## 验收
候选任务过滤、办理人授权、任务领取/完成/退回（按流程定义支持）、表单校验、并发冲突、幂等、流程状态和审计。
## 待核实
当前可执行动作、任务表单协议和 API。
