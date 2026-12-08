# onevue-webflux / main / ccef2184

- 时间：2026-12-04（本轮读取时）
- 仓库：jake1012wj/onevue-webflux
- 分支：main
- 精确 HEAD：ccef2184ab86982d6abf764ab731fa2955f28133
- PR：本条为主线功能基线盘点，不对应单一 PR。
- 修改文件：无（仅代码历史文档化）；盘点源文件见下方。
- 问题现象：AI 配置菜单已拆分，但历史功能文档仍把配置能力混写在 AI Dev/AI Studio 中，且 Provider 迁移状态描述滞后。
- 根因：菜单/API 路径统一快于服务代码和数据库所有权迁移，旧契约未同步更新。
- 修复/当前事实：
  - onevue-ai-config 已有 Provider 独立 R2DBC/Flyway 连接、Provider Port 实现和 V1–V5 迁移结构。
  - Provider Controller、MCP、Plugin、Vector 相关服务仍有实现位于 onevue-ai-dev；不能宣称全部配置能力已物理迁出。
  - ComfyUI Provider/运行时配置属于 onevue-ai-studio；配置页只读。
  - Provider Migration Executor 仍全量 collectList；V5 schema 不等于分页恢复完成。
- 主要源码：onevue-ai-config/README.md、DatabaseProviderConfigurationManagement.java、AiConfigFlywayConfiguration.java、ProviderMigrationExecutor.java、ModelProviderController.java、McpServerController.java、PluginRegistryController.java、VectorStoreController.java、ComfyUiRuntimeConfigurationController.java。
- 验证命令：未执行本地构建/测试。
- 验证结果：源码静态核对；Maven、PostgreSQL、Flyway、服务启动和真实 Provider/Worker 联调均 NOT_RUN。
- 证据：Backend main ccef2184ab86982d6abf764ab731fa2955f28133；V269 blob 188b3c2ca767a24f2d4875d84d716a4becc00ed3；V5 引入 commit d7ffb2bcb105bec10f940871892e8c2a43b0f6aa。
- 是否重复问题：是（AI 配置菜单/数据所有权文档滞后；后续继续按 feature_key 维护）。
