# AI Dev：代码交付

- feature_key: `ai-dev.code-delivery`
- menu: 代码交付
- path: `/ai-dev/delivery`
- component: `ai-dev/AiDevDeliveryPage`
- permission: `ai:dev:delivery:read`
- status: PARTIAL / RESTRICTED (menu exists; safe Git lifecycle is not implied)
- source: Backend V212 migration explicitly says code delivery remains unavailable until Git authorization and evidence-backed lifecycle ship.

## 目标
在受控审批和审计下，将已验收代码变更交付到 Git 分支/PR。

## 前置门禁
- 目标仓库、分支、提交 SHA 和工作区快照必须绑定。
- 只有完整验收 receipt PASS 才可进入交付审批；NOT_RUN/FAIL 禁止交付。
- Git 凭证由平台安全配置提供；不得回显或写入日志。
- 创建分支/提交/PR 必须有明确审批、幂等 key、操作审计和回滚/补偿方案。

## 当前限制
V212 将该菜单直接加入 AI Dev 八大区域，但迁移注释明确指出在 Git 授权与证据化生命周期上线前，UI 不应开放实际交付能力。菜单存在不代表可用交付。

## 验收
无凭证、未授权仓库、目标分支冲突、重复提交、验收非 PASS、Git API 超时、部分成功补偿、审计与凭证泄露检查。

## 待核实
当前页面是否 fail-closed、Git provider/授权模型、交付 API 和安全验收结果。
