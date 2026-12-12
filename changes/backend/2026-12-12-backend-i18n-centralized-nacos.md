# 后端固定提示国际化集中化与 Nacos 动态覆盖

日期：2026-12-12

## 背景

后端服务端提示资源原先分散在 `onevue-auth` 与 `onevue-system` 模块的 `src/main/resources/i18n`，公共解析入口却位于 `onevue-framework`。认证和系统服务还存在同名消息码、不同英文语义的情况，不能将所有消息简单合并为一个无差别全局字典。

系统管理页面的 `ui_*.properties` 是另一套运行时界面语言包，仍由 `onevue-system` 的 `I18nRuntimeService` 提供；本次不将 UI 语言包和服务端异常消息混用。

## Backend PR #1689

PR：[#1689](https://github.com/jake1012wj/onevue-webflux/pull/1689)

分支：`refactor/backend-i18n-centralize-message-bundles-20261212`

最新 Head：`d10cfa144df145a5b27921a4abde3117dc0b8cd5`

基线：`e704e7e2e6e3af6af8364e220a18bdb9b8b0492b`

### 代码结构

统一服务端消息资源目录：

`onevue-framework/src/main/resources/i18n/`

- `messages-common.properties` / `messages-common_zh_CN.properties` / `messages-common_en_US.properties`：公共消息域。
- `messages-auth*.properties`：认证服务消息域。
- `messages-system*.properties`：系统服务消息域。

按服务加载，服务专属资源优先、公共资源兜底。保留 auth/system 同名但语义不同的 `BIZ-USER-ERROR`，不将其放入公共消息域。公共资源中英文键集合经静态核对均为 10 项，auth 为 42 项，system 为 40 项；三种资源文件（默认、zh_CN、en_US）各自键集合一致，占位符索引无差异。

### Nacos 动态覆盖

- Nacos Data ID：`common-i18n.yaml`。
- 通过 `GlobalConstant.DEFAULT_SHARED_CONFIGS` 与 `DEFAULT_AUTH_SHARED_CONFIGS` 导入所有使用公共框架的后端服务；Gateway 不导入。
- `NacosAwareMessageSource` 按当前服务、请求语言读取 Nacos 覆盖；每次从 Spring Environment 获取值，支持配置刷新后动态生效。
- 同语言优先级：服务域覆盖 → common 域覆盖 → 服务包内资源 → 公共包内资源。
- 配置按 locale 隔离：`onevue.i18n.messages.{domain}.{locale}.{messageCode}`，避免中文覆盖泄漏到英文响应。
- Nacos 缺失、未配置或 MessageFormat 格式无效时回退到包内资源；包内资源仍是离线运行兜底。
- 参数格式采用 Java `MessageFormat`，例如 `{0}`。

配置模板：`doc/nacos/common-i18n.yaml`。

### 测试覆盖

新增/更新配置测试覆盖：
1. 公共消息加载。
2. auth/system 同名异义消息码隔离。
3. 服务专属资源优先、公共资源兜底。
4. Nacos 服务域覆盖优先于 common 覆盖。
5. Nacos common 覆盖。
6. zh-CN 与 en-US 覆盖隔离。
7. MessageFormat 参数格式化。
8. Environment 更新后读取新值。
9. 无效 MessageFormat 覆盖回退到包内消息。
10. 未配置 Nacos 时仍可使用包内资源。

## 验收状态

最新已查询 CI：
- Run：`48971996638`（Run #10065）
- Head：`fbb4e165c41ed266f4ca09ed519758e11f4b2612`；后续资源一致性修复将 PR Head 更新为 `d10cfa144df145a5b27921a4abde3117dc0b8cd5`，需以新 SHA 对应的最新 workflow 为准。
- 查询时 Run #10065：`pending`，尚无分配的 Job。
- 本地 Maven/JUnit：`NOT_RUN`。
- Nacos 实例级发布/热刷新验收：`NOT_RUN / NOT_VERIFIED`。
- PR #1689：Draft/Open，未合并、未部署。

不能将源码静态核对或未启动的 CI 视为测试通过。后续必须对最新 Head 重新核对 workflow，确认 unit tests 实际执行；并在可用 Nacos 测试环境验证配置更新、实例间传播和回滚。

## 后续工作

1. 扫描所有后端 Java 模块中直接返回给用户的固定提示字符串，按业务语义分类为消息码；不处理日志、SQL、内部诊断文本和协议字段。
2. 逐模块迁移硬编码提示，补齐消息资源和参数占位符。
3. 建立 CI 消息资源治理检查：消息码引用存在性、默认/中文/英文键集合一致、占位符一致、重复键/跨域冲突检测。
4. 增加 Nacos 配置发布前校验工具：未知消息码、语言域错误、占位符不一致拒绝发布；保留版本回滚记录。
5. 在真实 Nacos 环境验收动态刷新，不依赖应用重启。
6. 保持 `ui_*.properties` 的现有界面语言包机制独立，避免将数据库租户级覆盖与服务端异常消息混为一谈。

## 操作边界

本轮仅创建 PR 和文档记录，没有合并、部署或修改 Nacos 线上 Data ID。所有验收状态以实际运行 SHA 和日志为准。
