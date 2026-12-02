# 作业监控

- feature_key: `system.job-monitor`
- menu: 作业监控
- path: `/system/jobs`
- component: `system/JobPage`
- permission: `system:job:list`
- status: IMPLEMENTED (route and menu seed exist)

## 目标
管理和监控调度作业、执行计划与运行记录。

## 安全约束
触发/暂停/恢复/删除作业属于高影响操作，应单独授权并记录操作者与执行结果。

## 验收
作业列表、cron 校验、启停、手动触发、运行历史、超时、并发锁、失败重试和权限。
## 待核实
当前可操作动作、调度引擎、API 和并发策略。
