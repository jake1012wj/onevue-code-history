# AI 配置：AI 向量库

- feature_key：ai-configuration.vector-stores
- route：/ai/configuration/vector-stores
- route key：aiConfigVectorStores
- 页面：AiVectorStoresConfigurationPage → AiConfigurationPage(section=vector-stores)
- permission：ai:config:vector:read / ai:config:vector:write
- API：/ai/v1/config/vector-stores
- 状态：PARTIAL（连接配置和参数模型存在；索引构建/检索执行链未完成验收）

## 功能范围

配置 Provider 类型、Worker Profile、Collection、Embedding 模型引用及版本、维度、chunk size/overlap、距离度量、topK、score threshold、Secret 引用和启用状态。

支持的向量库类型：QDRANT、PGVECTOR、MILVUS、WEAVIATE。距离度量：COSINE、DOT_PRODUCT、EUCLIDEAN。

## API

- GET /ai/v1/config/vector-stores：列表。
- POST /ai/v1/config/vector-stores：创建。
- PUT /ai/v1/config/vector-stores/{configId}：更新。
- POST /ai/v1/config/vector-stores/{configId}/test-connection：连接检查。

## 数据与边界

- 当前服务 VectorStoreService 位于 onevue-ai-dev，不能据菜单位置声称数据已经迁入 ai_config。
- 字段包含 embedding model/version 与 dimension；变更 embedding 维度或模型版本需要显式重建索引策略。
- 连接状态、索引状态和执行能力是三个独立状态；连接成功不代表向量索引 READY，也不代表检索已开放。
- Secret 只保存引用与版本；按租户及项目范围隔离。

## 验收

连接检查、租户隔离、embedding 维度兼容、chunk overlap 边界、索引状态转换、重建失败恢复、topK/score threshold 边界和真实向量库联调。真实索引构建/检索 NOT_RUN。
