# BPM：已办任务

- feature_key: `bpm.done-tasks`
- menu: 已办任务
- path: `/workflow/todo/done`
- component: `bpm/DonePage` / React `BpmDonePage`
- permission: `bpm:task:handle`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
查询当前用户已办理的流程任务及处理结果。

## 验收
办理人范围、流程/任务状态筛选、处理时间、详情只读、分页、租户隔离和历史数据。
## 待核实
历史任务字段、导出和详情权限。
