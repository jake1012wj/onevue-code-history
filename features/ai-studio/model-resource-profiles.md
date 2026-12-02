# AI Studio：模型任务资源画像

- feature_key: `ai-studio.model-resource-profiles`
- menu: 模型任务资源画像
- path: `/ai/studio/model-profiles`
- component: `ai/AiStudioModelProfilesPage`
- permission: `ai:studio:model:inventory:read`
- status: IMPLEMENTED (menu and route registered)

## 目标
管理不同模型/任务/环境下的资源估算画像、校准候选、审核与生效快照，为执行调度提供预算依据。

## 边界
资源画像不是普通模型列表字段；已审核的 profile/revision/environment fingerprint 必须可追溯、不可被后续观测静默改写。

## 验收
资源估算、环境指纹、校准候选、人工审核/撤销、profile revision、执行快照绑定、预算 admission、租户/权限隔离和审计。

## 待核实
页面功能矩阵、API/表结构、字段口径、各任务类型覆盖率和当前本地 IT。
