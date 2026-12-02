# BPM：请假单管理

- feature_key: `bpm.leave-management`
- menu: 请假单管理
- path: `/workflow/todo/leave`
- component: `bpm/LeavePage` / React `BpmLeavePage`
- permission: `bpm:leave:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理请假流程业务记录及其审批状态。

## 验收
请假单查询、日期/时长校验、流程实例关联、审批状态、撤回权限、租户隔离和审计。
## 待核实
业务字段、请假类型、日历/节假日计算和 API。
