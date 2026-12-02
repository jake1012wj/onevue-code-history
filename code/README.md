# OneVue 代码知识库

本目录保存跨 PR、跨会话可复用的代码架构和实现说明。它不是逐次变更流水；单次改动仍写入 `changes/<repo>/`，按日期写入 `history/`。

## 分类

- `architecture/`：系统边界、模块依赖、关键架构决策（ADR）。
- `backend/`：Spring Boot/WebFlux 服务结构、公共框架和响应式实现约定。
- `frontend/`：路由、菜单、页面、状态和组件实现约定。
- `database/`：Flyway、表结构、租户数据、迁移兼容与回滚约定。
- `integration/`：AI Provider、MCP、插件、向量库、Worker 和跨服务协议。
- `patterns/`：重复使用的代码模式、反模式和已知陷阱。

每份说明应写明适用仓库/模块、依据文件与 SHA、状态（VERIFIED/PARTIAL/NOT_VERIFIED）、适用范围、约束、示例、测试方式和关联 feature_key。不要把未经验证的推断写成事实。
