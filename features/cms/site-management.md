# 站点设置

- feature_key: `cms.site-management`
- menu: 站点设置
- path: `/content/sites`
- component: `system/CmsPage` (section=sites)
- permission: `system:cms:list`
- status: IMPLEMENTED (menu seed and route section exist)

## 目标
维护 CMS 站点资料、域名/主题和站点级发布配置。

## 验收
站点 CRUD、域名唯一、主题/模板绑定、状态、租户隔离、发布配置和审计。
## 待核实
站点字段、域名校验、主题绑定和 API。
