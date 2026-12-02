# 国际化管理

- feature_key: `system.i18n-management`
- menu: 国际化管理
- path: `/system/i18n`
- component: `system/I18nPage` / React `I18nPage`
- permission: `system:i18n:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理界面语言资源和多语言文案，保持菜单、页面、表单和错误提示的一致性。

## 关键约束
新增/改名菜单必须同步中英文 key；不能用仅兼容旧 label 的映射代替数据库菜单名称和翻译资源的正式更新。

## 验收
语言资源 CRUD、key 唯一、缺失翻译回退、zh/en 切换、动态菜单翻译、重复 key 和缓存刷新。
## 待核实
资源存储方式、导入导出、覆盖优先级和 API。
