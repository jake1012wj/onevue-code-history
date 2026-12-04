# AI 配置：功能插件

- feature_key：ai-configuration.plugins
- route：/ai/configuration/plugins
- route key：aiConfigPlugins
- 页面：AiPluginsConfigurationPage → AiConfigurationPage(section=plugins)
- permission：ai:config:plugin:read / ai:config:plugin:write
- API：/ai/v1/config/plugins
- 状态：PARTIAL（插件注册表配置存在；插件实际加载与调用未开放/未验收）

## 功能范围

登记插件 key、显示名、版本、适配器类型、Worker Profile、能力 Manifest、Secret 引用/版本和启用状态。当前适配器类型为 WORKER_PROFILE。

## API

- GET /ai/v1/config/plugins：列表，可选 projectId。
- POST /ai/v1/config/plugins：注册。
- PUT /ai/v1/config/plugins/{pluginId}：更新并传入版本。

## 安全与数据

- Controller/Service 当前位于 onevue-ai-dev 的 Plugin Registry 域，尚未物理迁入 Config 模块。
- 列表和写入按租户及可选项目范围校验。
- capability manifest 是声明元数据，不是可执行代码或已授予权限。
- 当前 registry 状态只有 NOT_TESTED / DISABLED 语义；executionEnabled 不应被 UI 伪造成 true。
- Secret 只保存引用和版本，不允许把凭证写入 capability manifest。

## 验收

租户/项目隔离、重复插件版本、Manifest schema 校验、Worker Profile 存在性、Secret redaction、启停状态、版本并发和禁止未授权执行。真实插件加载/调用 NOT_RUN。
