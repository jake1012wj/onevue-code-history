# Backend 职责分层包命名规则：单例包收敛

日期：2026-12-08  
适用范围：OneVue Backend，尤其是 `onevue-system` 模块。

## 1. 核心规则

包结构按职责组织：`controller`、`service`、`repository`、`config`、`dto`、`domain`、`mapper` 等。是否增加业务领域子包，必须在**每个职责层内独立统计类数量**，不能按业务领域整体统一决定。

- 同一业务领域在某职责层有多个 Java 类：在该职责包下建立领域子包，例如 `controller.cms`、`service.cms`。
- 同一业务领域在某职责层只有一个 Java 类：直接放在职责根包，类名使用领域前缀，例如 `controller.CmsController`、`dto.CmsDtos`。
- 不要求同一领域的所有职责层目录保持对称。某领域 Controller 有多个类而 DTO 只有一个类时，允许 `controller.<领域>` 与 `dto` 根包并存。
- 不为单个类创建只有一个类的领域子包，也不创建空包来追求目录对称。

## 2. 示例

| 领域 | 职责层 | 类数量 | 目标包 |
|---|---|---:|---|
| CMS | Controller | 1 | `com.onevue.system.controller` |
| CMS | DTO | 1 | `com.onevue.system.dto` |
| CMS | Service | 多个 | `com.onevue.system.service.cms` |
| SSO | Controller | 2 | `com.onevue.system.controller.sso` |
| SSO | DTO | 1 | `com.onevue.system.dto` |
| SSO | Service | 2 | `com.onevue.system.service.sso` |
| Codegen | Controller | 1 | `com.onevue.system.controller` |
| Codegen | DTO | 1 | `com.onevue.system.dto` |
| Codegen | Domain | 1 | `com.onevue.system.domain` |
| Codegen | Service | 2 | `com.onevue.system.service.codegen` |
| Files | Controller/DTO/Config/Service | 各 1 | 各自职责根包 |
| Jobs | Config | 1 | `com.onevue.system.config` |
| Jobs | Controller/DTO/Service | 多个 | 各自 `jobs` 子包 |

## 3. 迁移验收要求

每次调整必须真实移动 Java 源文件，而不是只增加 `package-info.java` 或文档目录。同步检查：

1. package 声明、生产代码 import、测试 package/import。
2. Spring 组件扫描、配置属性绑定、Bean 注册与注入。
3. OpenAPI/Swagger 路由和接口文档是否保持稳定。
4. 权限注解、租户上下文、事务边界、SQL 和业务行为是否发生非预期变化。
5. Git compare 是否将文件识别为 rename；旧路径是否删除。
6. 记录精确 base/head SHA、测试执行命令与结果、CI Run 状态。

## 4. 核心业务保护

职责分层迁移默认只调整包路径和引用，不借机重构登录、Session、TenantContext、RBAC evaluator 或授权写路径。确需修改核心行为时，先给出完整方案、影响范围、兼容策略和专项验收，再实施。

## 5. 验收状态口径

- CI `queued`/`pending` 不得标记 PASS。
- Maven 未实际执行必须记为 `NOT_RUN`。
- 只以当前 main tree/commit 中的真实路径判断主线是否包含变更；PR 的 `merged` 字段、关闭状态或历史 compare 单独都不足以证明代码进入主线。
- Draft PR 未合并，不计入主线完成数量。
