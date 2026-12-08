# onevue-common 聚合模块

- Maven 路径：onevue-common/pom.xml
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 状态：SOURCE_RECONCILED（已核对根 POM、聚合 POM 和三个子模块目录；模块级测试未运行）

## 模块组成

- onevue-common-core：基础 DTO、统一结果、异常、请求上下文、签名和 WebSocket 协议。
- onevue-common-database：R2DBC 多数据源、路由连接、JSON 转换器、历史实体/Repository/Service、数据源健康状态。
- onevue-common-file：文件存储 Provider 抽象、UEditor 插件和文件 DTO。

## 设计边界

common 只放确实被多个业务域复用的基础契约与适配器。不得将某个业务模块的实体、Repository 或业务规则继续塞入 common；跨域共享数据库实体属于历史兼容，不是新模块解耦的目标结构。

## 验收

三个子模块独立 Maven 构建、依赖树扫描、包 API 兼容性、R2DBC 主从/读写路由、JSONB converter、文件 range read 和存储 Provider 行为均需单独验收。本轮仅静态源码核对，Maven NOT_RUN。
