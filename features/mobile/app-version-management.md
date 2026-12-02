# 移动端：APP版本管理

- feature_key: `mobile.app-version-management`
- menu: APP版本管理
- path: `/extension/mobile/versions`
- component: `mobile/VersionPage` / React `AppVersionPage`
- permission: `mobile:app:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理移动端应用版本、升级提示和发布信息。

## 验收
版本 CRUD、平台/版本号、下载地址校验、强制升级策略、发布状态和审计。
## 待核实
版本比较规则、灰度发布、下载存储和 API。
