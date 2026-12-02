# 站内消息

- feature_key: `message.internal-message`
- menu: 站内消息
- path: `/extension/internal-message`
- component: `system/InternalMessagePage` / React `InternalMessagePage`
- permission: `system:message:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理用户之间或系统发出的站内消息及阅读状态。

## 验收
收件人/发送人范围、已读/未读、归档、批量操作、租户隔离和审计。
## 待核实
与消息推送的实体边界、消息类型、API 和 inbox 视图过滤。
