# BPM：与我相关流程

- feature_key: `bpm.related-processes`
- menu: 与我相关流程
- path: `/workflow/todo/related`
- component: `bpm/RelatedPage` / React `BpmRelatedPage`
- permission: `bpm:instance:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
查询由当前用户发起、参与、审批或被关联的流程实例。

## 验收
关联人范围、流程状态、发起人/时间筛选、流程轨迹、权限控制和租户隔离。
## 待核实
“相关”关系规则、查询 API 和实例详情跳转。
