# BPM：流程实例管理

- feature_key: `bpm.instance-management`
- menu: 流程实例管理
- path: `/workflow/control/instances`
- component: `bpm/InstancePage` / React `BpmInstancesPage`
- permission: `bpm:instance:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
查询和管理已启动的流程实例及其执行轨迹。

## 验收
实例查询、状态筛选、流程图轨迹、终止/挂起（若授权）、任务关联、并发一致性和租户隔离。
## 待核实
支持的管理操作、API 和历史实例数据。
