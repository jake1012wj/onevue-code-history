# AI Studio：执行历史

- feature_key: `ai-studio.execution-history`
- menu: 执行历史
- path: `/ai/studio/executions`
- component: `ai/AiStudioExecutionsPage`
- permission: `ai:studio:execution:read`
- status: IMPLEMENTED (menu and route registered)

## 目标
查询 AI Studio 图片/视频生成执行记录、批次、阶段状态、输入输出资产和失败原因。

## 边界
执行历史是媒体生成执行数据；AI Dev 执行与验收记录属于独立任务/Runner/receipt 生命周期。

## 验收
分页筛选、执行详情、批次/阶段关系、资产回读、失败/取消/超时状态、权限/租户隔离、历史查询不触发 Provider 重放。

## 待核实
当前筛选字段、详情接口、执行批次聚合、版本 marker 和实际 UI 覆盖率。
