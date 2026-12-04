# OneVue 后端模块职责与依赖地图

日期：2026-12-04
Backend main：964229da7c01119952fe0f4b7b44790997cbb01d

## Maven 模块结构

根 POM 当前包含：onevue-common、onevue-auth、onevue-gateway、onevue-framework、onevue-system、onevue-file、onevue-ai-core、onevue-ai-config、onevue-code/backend/ai-test-support.md、onevue-ai-chat、onevue-ai-studio、onevue-ai-dev、onevue-bpm、onevue-code/backend/fencing.md。

onevue-common 聚合模块下包含 onevue-common-core、onevue-common-database、onevue-common-file。

## 产品与基础设施模块分层

| 层级 | 模块 | 代码历史要求 |
|---|---|---|
| 公共基础 | code/backend/common-core.md、common-database.md、common-file.md | 记录跨模块共享类型、数据库/文件 Port 与依赖方向；不得把业务实体放入 common |
| 平台安全 | code/backend/auth.md、gateway.md、framework.md | 记录认证授权、网关过滤器、租户上下文、统一响应和服务间安全链 |
| 平台业务 | code/backend/system.md、file.md、bpm.md | 以菜单 feature_key 为入口，逐项登记 Controller/API/DTO/表/迁移/权限/状态机 |
| AI 基础 | ai-core / ai-config / ai-test-support | Core 提供稳定协议；Config 拥有配置数据；test-support 只提供测试设施 |
| AI 产品 | ai-chat / ai-studio / ai-dev | 三个产品分别拥有对话、媒体创作、软件开发业务；不得互相依赖业务实现 |
| 并发基础 | fencing | 单独核对 fencing token、租约和防旧持有者写入语义；未读源码前不推断具体能力 |

## AI 模块依赖方向

- ai-chat、ai-studio、ai-dev 依赖 ai-core 稳定契约。
- ai-config 实现 ai-core Provider 配置 Port；ai-core 不反向依赖 ai-config。
- ai-test-support 只能作为测试依赖，禁止生产运行时模块依赖。
- ai-studio 拥有 ComfyUI 媒体执行；ai-dev 拥有 Worker/代码执行；二者不得共用业务数据库实体。
- MCP/Plugin/Vector 当前仍有实现留在 ai-dev，迁出前必须先提取中立契约并同步更新本图。

## 待完成源码盘点

system、file、bpm 等业务模块仍需按当前 main SHA 读取模块 README、包结构、配置类、Controller、Repository、Flyway 与测试，逐模块补充专属 code/ 文档。common、auth、gateway、framework、fencing、test-support 已建立源码级模块说明，但尚未完成运行验收。本文是模块地图，不代替逐项功能契约或验收。
