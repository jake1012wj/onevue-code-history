# BPM：流程任务管理

- feature_key: `bpm.task-management`
- menu: 流程任务管理
- path: `/workflow/control/tasks`
- component: `bpm/TaskPage` / React `BpmTaskPage`
- permission: `bpm:task:handle`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
从管理视角查询和处理流程任务，受流程定义和任务授权约束。

## 验收
任务查询、分配/转办/委派（若支持）、完成/退回、并发锁、权限和审计。
## 待核实
任务管理页相较待办页的额外操作和 API。
