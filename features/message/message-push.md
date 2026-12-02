# 消息推送

- feature_key: `message.push`
- menu: 消息推送
- path: `/content/messages`
- component: `system/MessagePage` / React `MessagePage`
- permission: `system:message:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理面向用户/租户的站内消息或消息推送任务。

## 验收
消息创建、受众范围、发送/撤回、已读状态、失败重试、重复发送防护、权限和审计。
## 待核实
消息通道、模板、实时推送机制和 API。
