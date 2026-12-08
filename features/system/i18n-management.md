# 国际化管理

- feature_key: `system.i18n-management`
- menu: 国际化管理
- path: `/system/i18n`
- component: `system/I18nPage` / React `I18nPage`
- permission: `system:i18n:list`
- status: IMPLEMENTED（管理页面、运行时接口、后端语言资源文件已存在；完整迁移仍在验收）

## 目标

由后端按语言集中维护全局界面文案。前端只使用稳定国际化键，并通过运行时接口读取当前语言包；前端静态资源暂时保留为登录前和离线回退。

## 后端全局语言文件

目录：`onevue-system/src/main/resources/i18n/`

- `ui.properties`：默认中文回退语言包。
- `ui_zh_CN.properties`：简体中文界面语言包。
- `ui_en_US.properties`：英文界面语言包。
- `messages*.properties`：服务端异常、业务消息等后端消息资源，不得与 UI 语言包混用。

已将前端原 `src/i18n/locales/zh-CN.ts` 和 `en-US.ts` 的 2,517 个键值迁移到后端资源文件。迁移静态比对结果：中文、英文和默认文件键集合一致，命名占位符一致。当前已提供 `zh-CN`、`en-US` 两种语言。

## 运行时接口和覆盖顺序

- `GET /system/i18n/runtime?langCode=zh-CN`
- 需要已建立的租户上下文；缺少租户上下文时不得退化为全表查询。
- 运行时合并优先级（从低到高）：数据库 GLOBAL 历史条目 → 后端语言文件 → 当前租户 TENANT 覆盖。
- 新增全局 UI 文案必须维护后端语言文件；GLOBAL 数据库记录仅用于兼容尚未迁移的旧键。
- TENANT 数据库记录保留租户自定义译文能力。
- 运行时结果按租户和语言缓存 60 秒；数据库管理端保存、删除、导入后清理当前实例缓存。
- 未知语言回退为简体中文；语言专属资源缺失时回退 `ui.properties`。

## 国际化管理页面与数据表边界

`onevue_i18n` 表及既有管理 API 暂时保留，避免迁移期丢失历史数据。该表不再作为全局界面文案的主要编辑源：全局新文案由后端文件维护，数据库主要承担租户覆盖和旧数据兼容。按钮稳定编码与中文默认名称仍使用字典表；按钮的英文译文由后端英文资源文件维护。

## 关键约束

- 国际化键必须稳定且与语言无关，例如 `button.add`、`login.username`、`menu.system.user`。
- 不得将中文或英文文案直接作为 key。
- 各语言文件必须保持相同键集合与占位符集合。
- 新增语言时必须同步语言文件、后端语言编码白名单、前端语言选择注册表和回归测试。
- 前端静态语言资源在登录前、接口不可用和离线场景验收完成前不得删除。
- 默认文案、字典默认名称和备注统一使用中文；翻译内容放在对应语言资源中。

## 验收

- 语言文件 UTF-8 读取、键集合和占位符一致性。
- 数据库 GLOBAL 历史条目被文件覆盖；TENANT 条目可以覆盖文件。
- 运行时缓存、缓存失效和租户上下文隔离。
- 前端登录前回退、登录后加载、租户切换、登出清缓存和离线场景。
- 语言切换、动态菜单翻译、按钮编码映射和缺失 key 诊断。
- Maven/JUnit、WebFlux 接口和 PostgreSQL 租户覆盖集成测试必须有真实执行证据。

## 当前开发与验收状态

- main 已包含后端文件化语言包第一批 2,512 个键；后续补齐 5 个提示/确认键并收紧数据库 GLOBAL 写入边界的 PR：`onevue-webflux#1552`，Draft。旧 PR #1549 已关闭且未合并。
- 前端 main 已包含运行时 URL 与请求序号缓存修复；旧 PR `onevue-admin#407` 已关闭且未合并。国际化管理页只维护 TENANT 覆盖的改造在 `onevue-admin#408`，Draft；CI 当前仍有失败项，日志下载返回 BlobNotFound，失败根因未知。
- 本地 Maven/JUnit、PostgreSQL 集成验收：NOT_RUN；不得把源码回读或 CI queued/pending 记为 PASS。

## 相关文档

- [后端国际化资源文件架构](../../code/backend/i18n.md)
