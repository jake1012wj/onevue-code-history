# Backend 当前 Maven / AI Dev 模块验收基线核对（2026-12-05 21:05 +0800）

## 核对来源

本次通过 GitHub Contents API 读取 Backend 默认分支文件：
- `pom.xml`，blob SHA `326d32a3b96733afe4ac20ea4354103a45d83f95`
- `onevue-ai-dev/pom.xml`，blob SHA `b96cb8beca2ee420ee2fb0e02857e8b06a54934b`
- `onevue-system/pom.xml`，blob SHA `829c8f94e3bd95c45504a3198a49be16001f5076`
- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/worker/CanonicalGitTargetRef.java`，blob SHA `9538fd909f9e1b1c6d28897cfbf39c0f463e0eb5`

以上是源码读取/静态核对，不是本地构建或测试执行。

## 已确认的当前构建基线

根 POM 当前声明：
- Spring Boot parent：`4.0.9`
- `java.version=25`
- Maven compiler source/target/release 统一引用 Java 25 属性
- Maven Surefire 3.5.5
- 默认 Surefire 排除 `**/*IT.java`、`**/*IntegrationTest.java`，并排除 integration group
- `integration` profile 绑定 Maven Enforcer 与 Failsafe；需要显式配置隔离的 PostgreSQL 主/从/维护库、Redis 与文件存储环境变量。

AI Dev 是独立 Maven 模块 `onevue-ai-dev`，依赖 `onevue-ai-core`、`onevue-ai-config`、WebFlux、安全、Validation、公共数据库/框架和测试支持模块。System 模块显式包含 Flyway core、PostgreSQL database support、JDBC 与 PostgreSQL driver 相关依赖。

## 对既有验收计划的影响

1. 不再把历史会话中的 Java 21 / Spring Boot 3.x 当作当前 main 的构建真值；在运行 Maven 前必须使用仓库根 POM 的 Java 25 / Spring Boot 4.0.9 基线。
2. 普通单元测试与 PostgreSQL IT 是不同验收层。仅执行默认 `mvn test` 不足以证明 Flyway/PostgreSQL 集成通过；必须按根 POM `integration` profile 的环境要求运行隔离 IT。
3. 不应在缺少 Java 25 环境、隔离 DB/Redis/文件存储时尝试将 integration profile 的未执行状态标成失败或通过。
4. Backend PR #1400 的 V278 migration 必须在真实 PostgreSQL/Flyway migration chain 中验证；migration source contract test 只能作为静态/单元层补充。
5. 本轮没有本地 checkout、Java 25、Maven 或 PostgreSQL 执行环境，因此 Maven/JUnit/Flyway/PostgreSQL 仍全部 NOT_RUN。

## 当前 AI Dev 目标 Ref 约束核对

当前 main 的 `CanonicalGitTargetRef` 已显式拒绝：
- 非 `refs/heads/` 完整 Ref；
- 超过 512 字符、空白/控制字符；
- Git 禁止字符 `~ ^ : ? * [ \\\\ `；
- 连续点/斜杠、`@{`、尾部斜杠/点；
- 以点开头/点结尾的路径段、独立 `@` 路径段；
- 大小写不敏感的 `.lock` 后缀。

Backend PR #1400 的 V278 目标是让 PostgreSQL CHECK 与上述 Java 语义一致。仍需真实 PostgreSQL 正负样例证明，不能以静态对照代替执行验收。

## 结论

- 已纠正项目交接文档中的过期 Java/Spring Boot 版本假设。
- 明确普通单测、集成测试、迁移回放的不同执行门槛。
- 没有修改产品代码，也没有执行 Maven、JUnit、Flyway 或 PostgreSQL 测试。
- PR #1400 继续 Draft，直到 exact-head CI 有可见 steps/logs、且真实 PostgreSQL/Flyway 验收通过。
