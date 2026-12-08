# OneVue Agent 验收规则

## 1. 证据最低要求

每个验收结果绑定：
- feature_key、suite_key；
- 仓库、分支、精确 HEAD SHA、base SHA；
- Runner/运行环境、OS、JDK/Node/Python/Maven 等版本；
- 实际命令、开始结束时间、退出码；
- 原始日志、结构化结果、报告路径；
- PASS/FAIL/NOT_RUN/NOT_VERIFIED 状态及失败摘要。

## 2. 验收层次

按功能风险选择并记录：
1. 格式、静态检查、类型检查、编译；
2. 单元测试；
3. 模块集成测试；
4. 数据库/Flyway/PostgreSQL/Redis 等真实依赖测试；
5. API/权限/租户隔离测试；
6. 前端 E2E 与跨前后端契约；
7. 本地 Worker、沙箱和签名证据链验收；
8. 关键业务端到端验收。

低层通过不能替代高层验收。

## 3. 本地证据与远端 CI

- 项目本地 Runner/本地 CI 是验收事实来源。
- 远端 CI 结果单独标记 HOSTED_CI，不可改写成本地 PASS。
- 连接器未实际执行命令时写 NOT_RUN。
- 仅静态读取代码时写 SOURCE_REVIEW，不得写 PASS。
- 证据缺少精确 SHA 或原始日志时写 NOT_VERIFIED。

## 4. 重复验收策略

以 `feature_key + suite_key` 归并：
- REUSE：同一精确 SHA、同一环境和未变化依赖，历史证据仍有效。
- TARGETED：仅重跑受变更影响的 suite 和相关回归。
- FULL：基线变化、依赖升级、架构/数据迁移或影响面不明时完整验收。
- 新 SHA 的旧 PASS 只能作为历史参考；不能标记当前 SHA PASS。
- 同一失败根因跨多个 PR/分支时，建立一条 repeated-issue 主条目并关联所有实例。

## 5. 失败处理

- 记录首次失败的精确 SHA、suite、日志和根因。
- 修复后更新主线基线，执行针对性回归；旧失败不可删除或改写为通过。
- 失败分支和独立开发并行，不得让单一失败阻塞无依赖工作。
- 数据库/安全/多租户/Worker 签名相关失败按高风险处理，禁止降级绕过。

## 6. 验收状态

PASS、FAIL、NOT_RUN、NOT_VERIFIED、STALE_FOR_CURRENT_HEAD。实现状态另用 PLANNED、PARTIAL、IMPLEMENTED、DEPRECATED、REMOVED。
