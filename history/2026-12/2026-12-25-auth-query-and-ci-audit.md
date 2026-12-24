# OneVue 认证查询与跨仓库验收盘点

日期：2026-12-25  
主题：PR #2582 状态复核、Auth Repository SQL 风险盘点、跨仓库 CI 状态核对

## 1. Backend PR 与分支基线

仓库：`jake1012wj/onevue-webflux`  
PR：[#2582](https://github.com/jake1012wj/onevue-webflux/pull/2582)  
分支：`architecture/domain-record-persistence-separation-20261224`  
HEAD：`1b6739485f8f76541ce8bec8b6b6d801dce35135`  
main：`97569d0b1df09beabf14c34bcb2aae03e1ec8a85`

- PR 曾关闭但未合并；本轮重新打开，保持 Draft。
- PR 分支相对 main ahead 56 / behind 8，merge-base 为 `99aef880444067767e23057f29312e80ea4caebe`。
- main 新增的 8 个提交包含 Membership Port 接线、Auth Snapshot/Port 修复、#2580/#2581/#2582 验证修复与合并提交。
- 分支文件存在重叠，当前会话无本地 checkout，不能安全地盲目 rebase、cherry-pick 或伪造冲突解决。
- PR pull_request Run `51643871659` 处于 QUEUED；不得记为通过。

## 2. Auth Repository 查询审查

只读审查基线：main `97569d0b1df09beabf14c34bcb2aae03e1ec8a85`。

### 2.1 已确认实现

- `findByPhoneAndTenantId` 返回 Flux，按 ACTIVE Membership、用户 ACTIVE、未软删除过滤；Auth Adapter 收集所有匹配并拒绝重复候选。
- `findByUsernameAndTenantId` 返回 Flux，按 ACTIVE Membership、用户 ACTIVE、未软删除过滤；Auth Adapter 收集所有匹配并拒绝重复候选。
- `findNotDeletedByUsername` 和 `findNotDeletedById` 的 SQL 过滤软删除；权威认证路径显式使用 master，普通 OAuth userinfo 路径使用 slave。
- Adapter 单元测试验证部分 master/slave Reactive Context 行为，但 Mockito 测试不能证明真实 PostgreSQL SQL、JOIN、索引约束和事务/路由装配。

### 2.2 待修风险

- Auth persistence 测试目录目前仅有 `R2dbcAuthUserLookupAdapterTest.java` 和 `R2dbcAuthUserSecurityAdapterTest.java`，未发现对应的 PostgreSQL user lookup IT 源文件。
- `UserRepository.findByEmailAndTenantId` 目前使用 `Mono` + `LIMIT 1`，SQL 没有显式限制用户 `status = 1`。这会吞掉重复候选，且与 username/phone 的 fail-closed 查询契约不一致。
- 默认分支 Code Search 返回 `incomplete_results=true` 且未返回调用点，不能据此声称没有调用方；因此本轮不改变方法签名或调用契约。
- 下一步先取得完整调用点清单，再将 email lookup 统一为返回全部候选、校验 ACTIVE/未软删除并拒绝歧义的语义。

### 2.3 待新增真实 PostgreSQL IT

覆盖 username、userId、phone+tenant、username+tenant、email+tenant；用户软删除/停用；Membership 非 ACTIVE；重复候选；主库权威认证读取和 slave 普通资料读取。测试必须进入 Workflow 的实际 Maven module/suite，并由本地 Workflow Runner 动态发现执行。

状态：`NOT_IMPLEMENTED / LOCAL_NOT_RUN`。没有本地 checkout，没有执行测试；不得标记通过。

## 3. 跨仓库 CI 复核

- Admin：最新已知 commit `c399a3c9ede73cff055a2807017ed39748dfbcf0`，Push Workflow `51495946684` 为 completed/failure。
- Ops：最新已知 commit `c79f9790a2edf76ad056f008d64380ea800ade4e`，Push Workflow `51410482220` 为 completed/failure。
- Backend main：Workflow `51643392105` 仍 queued。
- Code History：最新已知 commit `390b204ff38034c5c77949d535caf034fcc79a99`；本记录为新增盘点记录。
- Admin/Ops 当前无 open PR。
- 此前 Admin/Ops Job 的 runner_id 为 0/null、steps 为空且日志归档 BlobNotFound；根因仍 NOT_VERIFIED。不能把它们解释成源码测试失败，也不能据此宣称通过。

## 4. 执行边界

- 未修改 Backend main、Admin、Ops 代码；未制造新的 CI 队列。
- 未执行本地 Python、Bash、Maven、Docker、PostgreSQL/Redis 验收；状态 LOCAL_NOT_RUN。
- PR #2582 保持 Open + Draft，不合并。
- PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。
- `frontend-vben` 继续暂停。

## 5. 下一步

1. 在真实本地 checkout 安全整合 main 的 8 个提交，逐文件审查 Auth/Membership 冲突。
2. 获取 email lookup 全部调用者，统一 ACTIVE、租户成员资格和歧义处理。
3. 实现 Auth user lookup PostgreSQL IT 并纳入 Workflow/local runner。
4. 修复并验证 GitHub Actions 启动前失败根因；分别记录本地和 Hosted 验收证据。
5. 继续并行盘点 Admin、Ops、AI Dev、AI Studio、AI Chat 与公共模块，不因 Backend 单一分支受阻而停摆。


## 6. 2026-12-25 后续复核更正

本节更正前文第 1 节“分支文件存在重叠”的表述。重新读取 main 相对 merge-base 的 8 个提交变更文件，并与 PR #2582 的 11 个变更文件路径逐一比对后，**未发现两组变更存在同路径文件冲突**。此前“文件存在重叠”缺少证据，予以撤回。

- PR #2582 仍为 Open + Draft，HEAD 仍为 `1b6739485f8f76541ce8bec8b6b6d801dce35135`；main 仍为 `97569d0b1df09beabf14c34bcb2aae03e1ec8a85`。
- PR 与 main 的相关 Workflow 分别为 #15649、#15650；两者 Architecture Guard Job 均为 completed/failure，步骤数组为空，日志归档不可取得（BlobNotFound）；其余 Job queued。根因仍为 `NOT_VERIFIED`。
- 当前执行容器根目录及常见挂载位置均未发现 OneVue checkout。因此本轮不能完成分支合并同步、不能运行本地测试，也不能声称完成冲突解决。
- GitHub PR API 当前报告 `mergeable=true`，这仅是 GitHub 对可合并状态的估计，不等于已同步 main，也不替代本地完整构建与验收。
- Auth 邮箱查询风险仍待处理：需先取得完整调用点，再统一多候选、ACTIVE、软删除和租户 Membership 语义；PostgreSQL IT 尚未实现。
- PR 评论 `8042723642` 已更正“文件路径重叠”结论。

本轮状态：分支同步 `NOT_RUN`；本地验收 `LOCAL_NOT_RUN`；Hosted Architecture Guard `FAILURE / ROOT_CAUSE_NOT_VERIFIED`。继续保持 PR Draft、PEP OFF；不执行 Backfill、不启用 Outbox Worker、不部署。


## 7. 2026-12-25 Workflow 调度边界复核

重新读取 Backend main 的 `.github/workflows/backend-ci.yml` 和 PR #2582 当前描述，补充调度边界：

- `architecture-guards` Job 使用 GitHub-hosted `ubuntu-latest`。
- `linux-compile`、`unit`、`alert-channel` 与 `integration` 使用 `[self-hosted, macOS, ARM64, onevue-mac]` 标签。
- PR Run `51643871659` 当前 Job 列表：Architecture and authorization source guards 为 completed/failure；Alert smoke、PostgreSQL integration、Linux Java 25 compile、Unit 均 queued。
- main Run `51643392105` 此前同样未完成验收。Queued 不等于 runner 已执行或检查通过。
- Architecture Guard 的 Job steps 查询为空、日志归档不可取得；Workflow YAML 已确认该 Job 声明了 checkout、多个独立 guard/test steps 及诊断上传/摘要步骤。仅凭当前证据不能断定失败发生在 checkout、runner provisioning、GitHub Actions 服务端还是 job 容器初始化。
- 因为 Architecture Guard 使用 GitHub-hosted runner，而其余主要 Job 使用专用 macOS self-hosted runner，必须分别调查两类调度路径，不能将全部异常归为单一 Runner 池问题。
- PR 描述已同步更正：main 的 8 个提交与 PR 11 个变更文件未发现同路径冲突；这不等于分支已同步。
- 本地工作区仍未发现 OneVue checkout；没有执行本地测试、编译或数据库集成验收。

状态仍为：分支同步 `NOT_RUN`；本地验收 `LOCAL_NOT_RUN`；Hosted Architecture Guard `FAILURE / ROOT_CAUSE_NOT_VERIFIED`；其他 Hosted Jobs `QUEUED`。不合并 Draft PR、不部署；PEP OFF；不执行 Backfill；不启用 Outbox Worker。


## 8. 2026-12-25 Auth / 邮箱租户查询调用链复核

本次通过 Backend main 的完整 Git Tree 与实际源码 Blob 复核，修正此前将邮箱查询直接归类为认证入口风险的表述：

### 已确认调用链

- `UserController.getByEmail`：`GET /system/user/email/{email}`，要求 `system:user:list`。
- Controller 实际调用 `AdminService.findUserByEmailForManagement`，不是直接调用 `UserService`。
- `AdminServiceImpl.findUserByEmailForManagement` 在 REPEATABLE_READ 只读事务中校验邮箱非空，然后通过 `userService.getByEmail(email.trim(), snapshot.tenantId())` 定位目标。
- 随后执行 membership 校验、目标访问限制与用户目录查询可见性判断。
- `UserServiceImpl.getByEmail(email, tenantId)` 调用 `UserRepository.findByEmailAndTenantId`。
- `UserRepository.findByEmailAndTenantId` 当前 SQL：INNER JOIN `onevue_user_tenant`，限定目标 tenant、`m.status = 1`、`u.is_deleted = 0`，但未限定 `u.status = 1`，并使用 `LIMIT 1` + `Mono`。
- 该调用链属于租户内用户目录/管理邮箱定位，不是 Auth 登录凭据验证入口；不得把它描述为当前 Auth password/SSO 登录绕过。
- `UserService` 与 `UserServiceImpl` 的 Javadoc 仍声称 UserController 直接调用 `UserService.getByEmail`，与当前 Controller 实际实现不一致，需要后续同步调用来源文档。

### 风险与下一步

- `LIMIT 1` 隐藏同租户内重复邮箱或重复 ACTIVE Membership JOIN 行；服务层无法知道是否存在歧义。
- 缺少 `u.status = 1`，可能先定位停用但未软删除的用户，再进入管理可见性判断。是否应排除停用目标需结合用户目录语义确认；不得仅为“修复”而擅自改变管理端对停用用户的可见性。
- 下一步先检查邮箱/成员关系唯一约束与停用用户目录产品语义，再将仓储查询改为返回全部候选，由管理服务明确要求唯一结果；若停用用户仍可被管理员检索，则 ACTIVE 过滤应放在认证入口而非无差别目录入口。
- 补充真实 PostgreSQL IT：跨租户同邮箱隔离、同租户重复邮箱、重复 ACTIVE membership 行、软删除用户、停用用户、唯一用户，以及 REPEATABLE_READ 事务内 membership/target visibility 约束。
- 当前 `UserServiceImplTenantTest` 仅覆盖空结果与租户参数传递；Auth adapter 仅有 Mockito 测试，未发现 Auth user lookup 专用 PostgreSQL IT。已有 `OnevueUserTenantRepositoryPostgresIT` 覆盖的是成员关系仓储，不覆盖邮箱用户 JOIN 查询。
- GitHub Code Search 对该方法返回 `incomplete_results=true` 且 0 项，不能据此宣称完成全仓调用点检索。以上调用链仅以直接读取的 Controller、AdminServiceImpl、UserServiceImpl、UserService、UserRepository 源码为证。
- 没有本地 checkout；本轮未改业务代码、未执行测试。状态：源码审查 `READ_ONLY_CONFIRMED`；修复 `NOT_IMPLEMENTED`；本地验收 `LOCAL_NOT_RUN`。

## 9. 2026-12-25 邮箱查询唯一性与目录状态语义复核

本节基于 Backend main `97569d0b1df09beabf14c34bcb2aae03e1ec8a85` 的实际 Git Blob，继续复核第 8 节待确认事项。

### 数据库约束

- `V1__baseline_schema.sql` 中 `onevue_user.email` 为可空字段，没有邮箱唯一约束，也没有按 tenant/email 的唯一索引。
- `onevue_user_tenant` 存在 `uk_user_tenant UNIQUE (user_id, tenant_id)`，因此同一个 user 在同一个 tenant 不可能存在两条 membership 记录；“重复 ACTIVE membership JOIN 行”在当前基线约束下不是可构造的数据状态。
- 该约束不阻止同一 tenant 内不同 user 使用相同 email。故邮箱定位仍可能出现多个不同用户候选，不能以 `LIMIT 1` 静默选取其中之一。

### 停用用户目录语义

- `UserDirectoryBaseSqlBuilder` 固定要求当前 tenant 的 membership `m.status = 1` 与用户 `u.is_deleted = 0`。
- 用户 `u.status` 是可选筛选条件；调用方传入 status 才追加 `u.status = :status`。因此默认用户目录查询包含未软删除但已停用的用户，管理员可以通过状态筛选进一步查询。
- `findUserByEmailForManagement` 在目标可见性查询中传入空 status，当前语义同样允许停用但未软删除的目标用户继续进入管理授权判断。
- 因此不能简单在管理邮箱定位 SQL 增加 `u.status = 1`；那会造成邮箱定位与用户目录不一致，并可能隐藏管理员需要管理的停用用户。ACTIVE 用户过滤应保留在认证入口，而非无差别应用到管理目录。

### 已有新 RBAC 定位原语

- `UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail` 已实现精确邮箱匹配、ACTIVE Membership、未软删除、`FOR SHARE OF u, m`、最多读取两条并对重复候选 fail-closed。
- 其 Javadoc 明确说明这是后续 New RBAC 邮箱 READ 执行器使用的定位原语，当前未接入旧生产入口；不能把它误报为已修复当前 `AdminServiceImpl -> UserService -> UserRepository` 调用链。
- 该 helper 不过滤 `u.status`，与当前管理目录包含停用用户的语义一致。
- `UserDirectoryQueryRepositoryEmailTargetTest` 已覆盖零条、唯一、重复、读取到第二条即拒绝、非法输入；但它是 Mockito SQL 行为测试，不是真实 PostgreSQL IT。

### 修复方案收敛

1. 不增加管理邮箱查询的 `u.status = 1` 条件。
2. 将 `UserRepository.findByEmailAndTenantId` 从 `Mono + LIMIT 1` 改为可暴露全部候选的查询契约（例如 `Flux<OnevueUser>`），在 `UserService/AdminService` 管理边界明确处理 0/1/多条：0 条维持未找到语义，1 条继续 membership/目标权限/目录 Fence，2 条及以上拒绝歧义；不能静默选择。
3. 在同一 `REPEATABLE_READ` 事务中保留租户 membership、软删除、目标授权和目录可见性检查；不要将邮箱命中本身视为 READ 授权。
4. 增加真实 PostgreSQL IT：跨租户同邮箱隔离、同租户重复邮箱 fail-closed、唯一邮箱、停用用户仍可被管理目录定位、软删除用户不可定位、非 ACTIVE membership 不可定位、REPEATABLE_READ 下目标可见性一致性。
5. `onevue_user_tenant` 的重复 membership 用例应验证数据库唯一约束拒绝重复插入，而不是构造不可能的双行 JOIN 结果。

### GitHub Actions annotation 取证

- Backend main Run `51643392105` 与 PR Run `51643871659` 的 Architecture Guard Check Run 均显示 `conclusion=failure`、`annotations_count=1`；其余主要 jobs 仍 queued。
- 通过 GitHub Fetch connector 读取 Check Runs 的 `/annotations` 子资源返回 `400 URL not allowed`；Job steps 仍为空，日志归档仍不可取得。因此 annotation 正文和服务端失败原因继续为 `NOT_VERIFIED`，不能猜测为代码 guard、checkout 或 runner provisioning 的具体故障。
- 本轮没有重跑任何 queued/failed job，也没有触发新 Workflow。

本轮结论：邮箱管理查询的停用用户语义已确认；重复 ACTIVE membership 行由数据库唯一约束排除；真实缺陷是同租户不同用户重复邮箱会被 `LIMIT 1` 隐藏。修复仍 `NOT_IMPLEMENTED`，本地验收 `LOCAL_NOT_RUN`。PR 保持 Draft，不合并；PEP OFF，不执行 Backfill，不启用 Outbox Worker，不部署。
## 10. 2026-12-25 AI Dev / AI Studio / AI Chat 模块边界盘点

本节基于 Backend main `97569d0b1df09beabf14c34bcb2aae03e1ec8a85` 的根 POM、五个 AI 模块 POM、模块 README 与 Git Tree 进行只读审查。当前 GitHub 账户可见仓库清单中没有独立的 AI Dev、AI Studio、AI Chat 仓库；三者当前位于 `onevue-webflux` 多模块仓库。

### 模块发现与隔离现状

- 根 `pom.xml` 将 `onevue-ai-core`、`onevue-ai-config`、`onevue-ai-chat`、`onevue-ai-studio`、`onevue-ai-dev`、`onevue-ai-test-support` 分别列为独立 Maven modules。
- `onevue-ai-dev` 的直接业务模块依赖是 `onevue-ai-core` 与 `onevue-ai-config`，没有直接依赖 `onevue-ai-chat` 或 `onevue-ai-studio`；其 `onevue-auth` 仅在 test scope。README 将其描述为独立 Spring Boot 服务，并明确不扫描/导入 Studio/ComfyUI 组件。这符合“AI Dev 不调用 AI Studio/旧 AI 产品模块”的方向。
- `onevue-ai-studio` 依赖共享 AI Core/Config、平台 common/framework、OneVue File；没有直接依赖 AI Dev 或 AI Chat。其 README 声明独立启动类、独立服务名和独立 Bean 扫描范围。
- `onevue-ai-chat` 依赖共享 AI Core/Config 与平台 common/framework；未发现对 AI Dev/Studio 产品模块的直接 Maven 依赖。
- `onevue-ai-test-support` 是独立测试支持模块，依赖平台 test-support 和 R2DBC/PostgreSQL 驱动；应只作为测试范围复用，不成为产品运行时依赖。

### 发现的共享 Core 边界问题

- 当前 `onevue-ai-core` 并非纯共享契约模块：POM 直接依赖 `onevue-common-database`、`onevue-framework`，并引入 Spring WebFlux/Security/Cache/R2DBC、Micrometer、LoadBalancer、Netty DNS、Milvus SDK、exp4j 等运行时/平台/持久化/向量数据库依赖。
- `onevue-ai-core` 的 212 个主 Java 文件不仅包含 `framework/contract` records，还包含 JWT/Token Authentication、Spring Security 配置、WebClient 配置、LLM provider adapters、tenant runtime 等。它把纯领域契约、推理运行时、网络适配、认证与平台基础设施放在同一模块，不能视为完全中立、轻量、无平台耦合的 Core。
- `onevue-ai-config` 依赖 `onevue-ai-core`、`onevue-common-database`、`onevue-framework`，并承载 Provider 管理、数据库/Flyway、Provider migration、Local Environment 网络安全策略。它目前不是单纯的配置 DTO/契约包，而是平台级 Provider/Secret/网络策略配置能力所在模块。
- `onevue-ai-dev/README.md` 已明确指出 Provider/MCP/Plugin/Vector Controller、Service、Secret Resolver 与部分动态 Runtime 仍在 AI Dev；共享表与路由别名不代表抽取完成。其 `PlatformAiRuntime` 仍由 AI Dev 自己完成 Provider transport，后续应通过共享 Core SPI 抽取，而不是让 Chat/Studio 依赖 AI Dev。

### 收敛后的依赖目标

1. 保留 AI Dev、AI Studio、AI Chat 三个独立产品模块/服务；产品模块之间零依赖，不允许相互扫描组件或共享产品数据库 Repository。
2. 将共享层按职责拆分为轻量 `ai-contract`（Java records、API-independent commands/results/events/provider model contracts；不依赖 Spring/DB/ORM）与 `ai-runtime-spi`（Provider transport、secret resolution、streaming、budget、model catalog 等稳定接口）。
3. Provider 配置/凭据/模型目录的管理能力放在中立平台配置模块；产品运行时仅通过共享契约和受控接口读取，不允许 AI Dev 成为其他产品的 Provider 配置中枢。
4. 将当前 AI Core 中认证转换、Spring Security、WebClient/Netty、数据库、Milvus 等具体适配器按归属拆到平台认证/基础设施或对应 Runtime Adapter；只有确有多产品共享价值的实现才保留在运行时模块。
5. AI Studio 独有的 ComfyUI、diffusion、VAE、LoRA、ControlNet、媒体资产和创作工作流保持 Studio 所有；不可混入 LLM Provider catalog。
6. 先做依赖图与组件扫描/自动配置审计，再逐步拆分；每步保持 API/行为不变，增加 Maven Enforcer/ArchUnit 依赖边界测试和独立服务上下文启动测试。当前未做代码迁移、未运行 Maven，状态为 `READ_ONLY_AUDIT` / `LOCAL_NOT_RUN`。

### 本轮结论

三产品的直接 Maven 产品依赖边界目前基本分离，AI Dev 没有直接依赖 AI Studio/Chat；但 `onevue-ai-core` 与 `onevue-ai-config` 仍承载过多平台/运行时/持久化职责，是下一阶段真正需要拆分的共享边界。不能仅凭模块拆分或 README 声明就认定 AI 体系已经完全解耦。
## 11. 2026-12-25 AI Core 类级归属与重复适配器复核

审查基准仍为 Backend main `97569d0b1df09beabf14c34bcb2aae03e1ec8a85`。本节读取了 Core 关键 Java 源码、AI Config 的 Provider 实现，以及 AI Dev/Studio 各自的 HTTP Factory。

### A. 必须从 Core 移出的平台适配器

- `TenantProviderConfigurationStore`：直接依赖 `DatabaseClient`、R2DBC PostgreSQL Json、`TenantContext`、Spring Component/Conditional、HTTP Status。它是迁移期 legacy 数据库 Adapter，不属于 Core；应移到 AI Config 的 legacy persistence adapter 包，并继续受独立连接 fallback 条件保护。
- `TenantProviderRegistry`：同样直接依赖 R2DBC `DatabaseClient` 和 `TenantContext`，属于 Provider Runtime Lookup 的持久化 Adapter，应与配置 Store 同归 AI Config，而非 Core。
- `LegacyProviderConfigurationManagementAdapter`：是连接新 Port 与旧 Store 的迁移桥接，依赖 Spring Conditional/Component，随 Store 一并移入 AI Config；迁移结束后删除 fallback，而非永久保留在 Core。
- `ProviderRuntimeDescriptor.adapterFamily()` 直接抛 Spring `ResponseStatusException`，使本应为不可变运行时快照的 record 依赖 Web 层。应将 adapter type 校验移入 adapter/应用边界，领域/契约层只返回类型或使用不依赖 Spring 的领域异常。
- `JwtAuthConverter`、`TokenAuthConverter`、`SecurityConfig`、`AiTenantContextWebFilter` 属于服务认证/HTTP 过滤器适配。Auth 是 OneVue 唯一认证入口；AI 产品只能消费平台认证后的主体/租户上下文，不应在 AI Core 复制 JWT 认证转换或独立认证策略。需按 AI Dev、AI Studio、AI Chat 服务安全配置逐一核对，再迁移到服务组合层或平台认证适配器，避免破坏资源服务器的 JWT 验证。

### B. 运行时 SPI 与具体实现边界

- `ProviderConfigurationManagement`、`ProviderRuntimeLookup`、`ProviderSecretResolver`、`ProviderModelCatalog` 与 `TenantLlmRuntime` 是可保留的共享接口候选；但当前均使用 Reactor `Mono/Flux`，因此不是纯 Java `ai-contract`，应归 `ai-runtime-spi`（反应式运行时接口）而非无框架的纯契约包。
- `ProviderConfigurationManagement` 的 Command/View 使用 Java records，方向正确；但 `InferenceRequest`、`InferenceResponse`、`LlmRequest`、`LlmResponse`、`RuntimeContext` 仍是 Lombok `@Data/@Builder` 可变 class。应先明确 API DTO、领域输入输出、运行时上下文的边界，再按不可变 record 迁移；不能简单全量替换而丢失 builder、默认值、集合防御性拷贝或序列化兼容。
- `ProviderHttpClientFactory`、`ProviderHttpClientTransport`、DNS/IP pinning、Netty Resolver 和 WebClient 是网络运行时实现，保留在受控的 `ai-runtime-adapter`/平台 Provider 网络适配层；纯契约模块不得依赖这些实现。
- Provider 厂商实现（OpenAI、Claude、Gemini、DeepSeek、Qwen、Ollama 等）是 Provider adapter，不是基础契约。应从共享接口按插件/适配器注册，不应让纯契约层包含厂商 DTO、HTTP Client、编译器实现。

### C. 新发现的重复与无效工具

- AI Dev 与 AI Studio 各自实现 `ProviderHttpClientFactory` 和 `ProviderAddressResolverGroup`，逻辑高度重复；两者都依赖平台 `ProviderNetworkPolicySnapshotReader` 和 Core `ProviderHttpClientTransport`。应抽取共享的无状态传输构造/解析策略实现，产品差异（Ollama loopback、LM Studio、private LAN）作为显式策略输入，避免两套安全实现长期漂移。
- AI Studio 的 Factory 仍保留 `ignoredLegacyPinnedLanFlag` 参数并按其选择 LM Studio resolver，参数名表明兼容历史但实际影响路由；应在调用点迁移后删除旧重载，不能继续保留误导性参数。
- Core `MysqlQueryTool` 当前仅读取 SQL 字符串并返回空 `rows`；`WebSearchTool` 返回硬编码 Spring 文档链接，均不是可执行工具实现。它们不应以真实工具能力注册给 Agent。应删除占位实现或明确标记为 disabled/unavailable，工具注册必须只暴露有真实执行器、权限、超时、审计与数据边界的实现。

### D. 推荐拆分顺序

1. 先把 `TenantProviderConfigurationStore`、`TenantProviderRegistry`、`LegacyProviderConfigurationManagementAdapter` 从 Core 移到 AI Config；保持 Port 与数据库行为不变，并增加 fallback / 独立连接上下文 IT。
2. 将 `ProviderRuntimeDescriptor` 的 Spring 异常移出契约 record；增加未知 adapter type 的 fail-closed 单测。
3. 抽取 AI Dev/Studio 重复 Provider HTTP transport 策略，先统一测试矩阵（公网 DNS rebinding、loopback、RFC1918、CIDR 快照变化、IPv4/IPv6、资源关闭），再移除重复实现。
4. 从 Core 移除认证转换/服务过滤配置，明确 AI 产品仅消费平台 Auth 的认证主体与 tenant context；分别验证三个产品的独立 Security Context 启动。
5. 将纯 records/commands/results/events 迁移到 `ai-contract`；Reactor SPI 迁移到 `ai-runtime-spi`；Provider 厂商 DTO/转换/HTTP 客户端放到 adapter 层；DAG/Node/Tool 执行器根据实际调用方决定共享 runtime 或产品私有。
6. 禁止占位 Mysql/WebSearch 工具进入工具注册表；增加工具可用性、授权、审计和失败关闭测试。

### 状态与限制

本节是类级只读审查，尚未移动源码或修改 POM；没有执行 Maven、启动测试上下文或验证网络安全回归。代码迁移 `NOT_IMPLEMENTED`，本地验收 `LOCAL_NOT_RUN`。以上建议不得被描述为已完成重构。
## 12. AI Dev / Studio Provider DNS 适配器二次核验与第 11 节修正

进一步读取 `ProviderAddressResolverGroup`、`ProviderAddressPolicy`、`ValidatedProviderAddressResolverGroup` 和 `ProviderHttpClientTransport` 后，修正第 11 节关于重复安全实现的表述：

- AI Dev 与 AI Studio 的 `ProviderAddressResolverGroup` / `ProviderAddressPolicy` 确实存在同包结构的薄适配器重复，但二者均委托 `onevue-ai-core` 的 `ValidatedProviderAddressResolverGroup` 与 `ProviderAddressPolicy` 执行核心校验；不能说两边各自实现了独立 DNS/IP 验证算法。
- 真正重复的是产品级 resolver/factory 组合和策略 API 包装。AI Dev 提供 public、Ollama loopback、LM Studio loopback、private LAN 四种 resolver；AI Studio 同样提供四类，但保留额外旧构造签名/重载。应共享 resolver policy factory 或以不可变策略 record 表达允许项，同时保留产品显式策略差异。
- Core `ValidatedProviderAddressResolverGroup` 在一次 `resolveAll` 中创建一次策略谓词，对整组 DNS 答案逐个校验；拒绝空结果/任何不允许地址，并返回已解析 socket addresses 以 pin 住通过校验的 IP。Core `ProviderHttpClientTransport` 使用 `HttpClient.newConnection()`，注释说明每次 Provider 请求重新执行 DNS 策略，避免复用旧连接绕过 CIDR 撤销。
- AI Dev/Studio 的 resolver adapters 均从 `ProviderNetworkPolicySnapshotReader.current()` 捕获一次快照，private-LAN 仅接受规范 RFC1918 IPv4 literal 且解析地址与 literal 一致，并命中当前快照；域名解析到已允许私网地址不会自动获得 private-LAN literal 权限。
- AI Studio Factory 的 `create(builder, allowLoopbackOllama, ignoredLegacyPinnedLanFlag)` 第三个参数虽然名称为 ignored，但实际参与 resolver 选择（选择 LM Studio resolver），属于 API 命名与语义不一致；应先迁移调用点再删旧 overload，不能据名称推断它完全无效。

因此第 11 节的准确结论是：DNS/IP 核心安全校验集中在 Core，Dev/Studio 仍有重复的产品策略包装与 Factory wiring；下一步应抽取共享策略组合并用同一安全回归矩阵验证，而不是重写或分叉核心校验算法。未发现本轮证据足以确认可利用的 DNS 安全绕过，不应将重复代码直接描述为漏洞。
## 13. 2026-12-25 AI 产品启动扫描与 Config Flyway 生命周期审查

审查基准：Backend main `97569d0b1df09beabf14c34bcb2aae03e1ec8a85`。本节读取 AI Dev、AI Studio、AI Chat 的启动类、AI Config 数据库配置、三个模块 POM，以及现有 Boundary/Flyway Context 测试。

### A. 三个产品实际装配路径

- AI Dev：`AiDevApplication` 只扫描 `com.onevue.ai.dev`，但显式 `@Import` `AiConfigDatabaseConfiguration`、`AiConfigFlywayConfiguration`、`DatabaseProviderConfigurationManagement`、网络策略与本地环境配置；同时显式导入 `LegacyProviderFallbackConfiguration`。它还通过 `AiDevSecurityConfiguration` 装配平台 `JwtAuthConverter` / `TokenAuthConverter`。
- AI Studio：`AiStudioApplication` 扫描 `com.onevue.ai.studio`、`com.onevue.ai.framework`、`com.onevue.ai.config`、`com.onevue.ai.authentication`、`com.onevue.ai.tenant`、`com.onevue.framework`。扫描 `com.onevue.ai.config` 会包含 AI Config 的数据库与 Flyway Configuration；扫描 Core framework 会包含 Provider legacy fallback configuration 与 Core 适配器。它未显式 import Dev/Chat 产品包。
- AI Chat：`AiChatApplication` 扫描 Chat controller/service/websocket、`com.onevue.ai.config`、`com.onevue.ai.authentication`、`com.onevue.ai.framework`、`com.onevue.ai.tenant`、数据库与平台 framework。它同样扫描 AI Config 数据库/Flyway Configuration 和 Core fallback wiring；未扫描 Dev/Studio 产品包。
- 三个 POM 都依赖 `onevue-ai-config`；Studio/Chat 的 `scanBasePackages` 把整个 `com.onevue.ai.config` 当成共享基础设施包，而不是只装配明确需要的 Provider Port、网络策略与 Repository Adapter。

### B. 已确认的 Flyway 多服务启动迁移问题

- `AiConfigFlywayConfiguration` 定义 `@Bean(name="aiConfigFlyway", initMethod="migrate")`，使用独立 JDBC 凭据，对同一 `ai_config` schema、同一 `flyway_schema_history_ai_config` 表执行 migration。
- `AiConfigConnectionsReadyCondition` 只检查六项 datasource 与 flyway 凭据是否齐全，不区分当前应用是否是迁移所有者。
- AI Dev 显式 import Flyway Configuration；AI Studio/AI Chat 扫描整个 `com.onevue.ai.config`，因此也会发现该 Configuration。三个服务在完整配置条件成立时都可能创建 `aiConfigFlyway` Bean 并在启动时调用 migrate。
- Flyway 自身 schema lock 可串行化迁移，不等于职责设计合理：产品服务因此都需要 migration 凭据/DDL 权限，服务扩容或滚动重启也会反复触发迁移检查。当前没有唯一 migration owner 的条件或独立迁移任务边界。
- 这是源码装配路径可确认的生命周期/最小权限问题；尚未启动三个应用上下文观察真实 Bean 图，故不声称已发生生产环境并发 DDL。

### C. 现有边界测试不足

- `AiChatApplicationBoundaryTest` 与 `AiStudioApplicationBoundaryTest` 仅断言 `@SpringBootApplication.scanBasePackages` 数组和若干字符串，不验证实际 Spring Context 最终 Bean 图，也不验证 Config/Flyway Bean 是否被意外装入。
- AI Dev 当前未发现对应的 Application Boundary Test。
- `AiConfigFlywayConfigurationTest` 验证缺少六项凭据时不创建 Flyway，并验证非法 JDBC URL；没有验证只有 migration owner 才能创建 Flyway，也没有覆盖三个产品上下文的 Flyway Bean 数量。
- `DatabaseProviderConfigurationManagementContextTest` 只验证单个 Configuration 类在完整凭据/缺失凭据下的条件行为，不验证多个产品上下文的装配。

### D. 修复方向与验收要求

1. 为 AI Config 数据迁移定义唯一 owner（独立 migration job 或明确的 config 管理服务）；产品服务运行账号只保留必要的运行时 DML/只读权限，不持有 Flyway migration credentials。
2. 从 AI Dev/Studio/Chat 产品启动扫描中移除整个 `com.onevue.ai.config` 包扫描；以明确配置类/Port Adapter 组合装配所需组件。禁止依靠宽泛包扫描隐式加载 Flyway、迁移执行器或不属于该产品的管理 Controller。
3. 对共享 Provider 配置明确写入所有者与运行时读取边界：管理端口只由授权的配置管理服务暴露；产品运行时只取得最小化 Provider runtime descriptor/secret resolution 能力，不因依赖 `onevue-ai-config` 自动拥有全部配置管理能力。
4. 增加三个独立 `ApplicationContextRunner`/启动上下文测试，断言产品 Bean allowlist/denylist、Flyway Bean 所有权、无 Dev/Studio/Chat 交叉组件、缺少独立 Config DB 时 fail-closed（不回退默认共享连接）。
5. 对 migration job 做重复执行、锁竞争、权限最小化和 schema version 验收；产品应用重启/扩容不得触发 Config schema migration。

### 状态

本节为只读源码与测试审查；没有修改 Backend 源码/POM，没有启动应用上下文或执行 Maven。Flyway 唯一 owner 尚未实现；产品真实 Bean 图验收 `NOT_RUN`；本地验收 `LOCAL_NOT_RUN`。不将源码推断描述为运行时已复现。
## 14. AI Config Flyway 与 Provider Backfill 开关语义复核（修正第 13 节）

继续读取三个产品的 `application.yml`、`application-local.yml`、`ProviderMigrationExecutor` 与 `ProviderMigrationLeaseStore` 后，补充以下关键限定，避免把两种迁移混为一谈：

- `AiConfigFlywayConfiguration` 的 Bean 使用 `initMethod="migrate"`，且其条件是六项独立 Config DB + Flyway 凭据齐全。AI Dev 显式 Import 此配置；AI Studio/Chat 扫描 `com.onevue.ai.config`，因此三个产品均具备发现该 Flyway Configuration 的路径。
- 三个仓库内 application YAML 未直接配置这六项独立凭据；AI Dev/Studio/Chat 默认启用 `dev` profile，Nacos 配置也开启。是否在真实运行时满足条件，取决于外部 Nacos/环境属性，当前 Git 源码不足以确认运行环境是否注入。因此第 13 节结论应表述为：三个产品均可能在凭据被注入时自动执行 AI Config Flyway migration；不是已证实每次启动都执行。
- `ProviderMigrationExecutor` 与 `ProviderMigrationLeaseStore` 均有 `@ConditionalOnProperty(prefix="onevue.ai.config.migration", name="enabled", havingValue="true")`，默认未开启。它们执行的是从平台 Provider Registry 到 AI Config DB 的数据 Backfill，与 Flyway Schema DDL migration 是两件不同的事。
- 因此本轮没有执行 Provider Backfill，也没有证据表明 Backfill 被启用。用户当前要求保持 Backfill 不执行的限制继续有效。
- 当前 `onevue-ai-config` 没有独立 Spring Boot Application 入口；它是被三个产品复用的配置/持久化模块。若建立唯一 migration owner，优先采用独立的一次性 migration runner/job（显式 profile/命令、单独数据库角色、审计和退出码），而不是未经设计就把整个 AI Config 变成第四个长期在线产品服务。
- 迁移职责需要拆成两条：A) Schema Flyway DDL 由唯一 migration job 执行；B) Provider 数据 Backfill 由独立受控的 migration executor 执行，当前保持 disabled，待审批和单独验收后才可显式启动。产品服务不应持有 Flyway 凭据。

本节修正第 13 节“可能都执行迁移”的精确含义：源码证明的是 Bean 装配路径和满足凭据条件后的自动迁移行为，不证明运行环境已提供凭据，也不证明迁移已实际运行。
## 15. Auth 邮箱仓储契约迁移前复核（Backend main `97569d0`）

再次读取 `UserRepository`、`UserServiceImpl`、`AdminServiceImpl.findUserByEmailForManagement`、`UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail` 和现有单测，形成可执行的最小改动边界：

- `UserRepository.findByEmailAndTenantId` 当前仍是 `Mono<OnevueUser>`，SQL 有 `LIMIT 1`，JOIN ACTIVE tenant membership 且排除软删除，但没有 user status 条件。
- 同一仓储接口中的 `findByPhoneAndTenantId` 与 `findByUsernameAndTenantId` 已采用 `Flux<OnevueUser>`、ACTIVE Membership、`u.status = 1`、未软删除、按 ID 排序；因此邮箱查询可沿用“仓储返回全部候选，Service 做唯一性判定”的已存在项目惯例，但邮箱管理入口不能直接照搬 phone/username 的 status=1 语义。
- `UserServiceImpl.getByEmail(email, tenantId)` 目前只做空结果映射，没有唯一性判定；`getByPhone` 已通过 `collectList()` 区分 0/1/多条，可抽取相同语义但需用邮箱专属错误码/异常语义，避免把多条当作任意首条。
- 生产调用链仍是 `UserController.getByEmail` → `AdminServiceImpl.findUserByEmailForManagement` → `UserService.getByEmail` → `UserRepository.findByEmailAndTenantId`。AdminService 以 `REPEATABLE_READ` 执行并继续检查 ACTIVE membership、目标用户授权、目录可见性。修改必须保留整条授权事务和顺序，不能改成只调用 `locateUniqueTargetUserIdByEmail` 就返回用户。
- `UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail` 已经 `FOR SHARE OF u, m`、`take(2)` 并对 0/多条 fail-closed，但它是后续 New RBAC 邮箱 READ 原语，当前没有接入旧管理入口；不能因为该类已有测试就声称当前邮箱管理查询已修复。
- 该 New RBAC 定位原语还过滤 ACTIVE Membership 和未软删除，但不检查 `u.status`；当前旧管理目录允许停用但未软删除用户，因此保留邮箱管理查询不检查 `u.status` 是正确的兼容语义，而不是遗漏。
- `UserServiceImplTenantTest` 目前只覆盖空结果和 tenant 参数传递，没有覆盖唯一候选、重复候选或停用用户。现有 New RBAC Mockito 测试覆盖定位器 0/1/2+ 候选与精确邮箱语义，但不是当前调用链的回归测试。

建议实施时采用：`findByEmailAndTenantId` 返回 `Flux<OnevueUser>`，SQL 删除 `LIMIT 1`、保留 `m.status = 1` 与 `u.is_deleted = 0`、保留精确 `u.email = :email`（大小写语义不变）；Service 使用 `take(2).collectList()` 区分 0/1/2+，只有 1 条返回，2+ 使用稳定的 ambiguity error；AdminService 的 REPEATABLE_READ、membership、target authorization、directory fence 原样保留。PostgreSQL IT 覆盖同租户重复邮箱 fail-closed、跨租户隔离、停用用户仍可定位、软删除/非 ACTIVE membership 不可定位，并验证唯一 membership 约束拒绝重复 `(user_id, tenant_id)`。

状态：只读复核完成；未修改 Backend 源码；未确认 `UserService.getByEmail(email, tenantId)` 全仓所有调用方（GitHub Code Search 对本次查询返回空结果，不能视为完整检索）；本地验收 `LOCAL_NOT_RUN`。
## 16. AI Config 唯一迁移执行器缺口与测试覆盖复核

本轮进一步读取根 POM、AI Config/Dev/Studio/Chat 四个 POM、Flyway 配置、三个产品 Application、现有 Boundary Tests 与 Config Migration Tests，结论如下：

### 16.1 当前没有独立 Schema migration runner
- 根聚合 POM 只有 `onevue-ai-config`、`onevue-ai-chat`、`onevue-ai-studio`、`onevue-ai-dev` 等模块；递归 Git Tree 未发现 AI Config migration 专用 Spring Boot Application 或独立启动入口。
- `onevue-ai-config/pom.xml` 是普通 jar 模块，依赖 AI Core、common/database、framework、WebFlux、R2DBC、`spring-jdbc`、Flyway Core/PostgreSQL 驱动；没有 Spring Boot repackage/startup main 入口。
- Dev/Studio/Chat 三个产品 POM 都直接依赖 `onevue-ai-config`。因此即使将扫描范围从 `com.onevue.ai.config` 收窄，只要产品仍直接依赖这个 jar，仍需审查其传递类路径与显式 Import，不能把“缩小扫描范围”误认为移除了 Flyway 类和 JDBC migration 凭据依赖。

### 16.2 当前 Flyway 的执行条件与权限边界
- `AiConfigFlywayConfiguration` 由 `AiConfigConnectionsReadyCondition` 控制；Condition 要求 R2DBC app datasource 三项和 JDBC Flyway migrator 三项全部非空。Flyway Bean 使用 `initMethod="migrate"`。
- Dev Application 显式 `@Import(AiConfigFlywayConfiguration.class)`；Studio 与 Chat 扫描整个 `com.onevue.ai.config`，均会发现该配置。源码证明的是满足条件时具备自动迁移路径，不证明当前环境已注入凭据或已执行迁移。
- 现有条件把运行时读写账号和 schema migrator 账号绑在同一个 Condition 上：如果产品服务只应运行 Provider 配置读写而不应迁移 Schema，那么当前配置粒度无法单独表达“只启用 R2DBC runtime adapter、禁止 Flyway”。这正是需要拆分的边界。

### 16.3 产品 Bean 边界测试覆盖不足
- Studio/Chat `*ApplicationBoundaryTest` 只反射断言 `@SpringBootApplication.scanBasePackages` 字符串数组，没有启动产品 ApplicationContext，也没有断言 `aiConfigFlyway` Bean 不存在、Config JDBC 凭据不被读取、Config Flyway 不会执行。
- 本轮查阅的 AI Dev 测试树中未发现 `AiDevApplicationBoundaryTest`；不能声称三个产品都有启动边界测试。
- `AiConfigFlywayConfigurationTest` 只在单配置 `ApplicationContextRunner` 中检查凭据缺失时不创建 Bean、只有 Flyway 凭据不创建 Bean、非法 URL 失败；没有产品上下文级别的 denylist 测试。
- `AiConfigDatabaseConfigurationTest` 验证独立 R2DBC 连接工厂与默认应用连接不相同；这是有价值的连接隔离测试，但并不验证 Flyway owner。

### 16.4 与 Provider Backfill 分离
- `ProviderMigrationExecutor` 和 `ProviderMigrationLeaseStore` 各自受 `onevue.ai.config.migration.enabled=true` 控制；它们是跨源/目标数据库 Provider 数据迁移，不是 Schema Flyway DDL。
- `ProviderMigrationExecutor.migrate()` 是显式方法；本轮没有调用它，也没有执行任何 Provider Backfill。不得因类在组件扫描范围内就推断数据 Backfill 已经运行。
- Backfill 的执行授权、来源 Schema、租约/Fencing、账本和检查点测试继续独立保留；它不能成为 Flyway Schema migration 的触发入口。

### 16.5 实施拆分建议（按最小权限）
1. 从运行时 `onevue-ai-config` 中拆出 Flyway JDBC 配置和 migration 执行依赖，避免产品服务类路径必须携带 `spring-jdbc`、Flyway、JDBC PostgreSQL 驱动；运行时 R2DBC adapter 与 DDL migration job 分开。
2. 新增一次性 `onevue-ai-config-migration` 启动模块/可执行任务，只有它装配 Flyway 配置、接受 `onevue.ai.config.flyway.*` 凭据，并在显式 migration 命令/Job 中执行；普通应用启动不得触发 DDL。
3. 产品运行角色只获得其实际需要的 `ai_config` DML/SELECT 权限，不持有 schema CREATE/ALTER/DROP 权限；migration 角色仅由受控 Job 使用。不得把 migration secret 注入 Dev/Studio/Chat。
4. 为 Dev/Studio/Chat 分别建立真实 ApplicationContextRunner/启动装配测试：断言不存在 `aiConfigFlyway`、Flyway migrator、migration datasource；同时断言产品必需的 Provider runtime Port/Adapter 存在。单独测试 migration runner 能创建 Flyway Bean、校验配置并显式执行 migration；普通 context refresh 不触发 `migrate()`。
5. 为三产品增加扫描/Bean allowlist 与 denylist 测试，防止继续宽泛扫描整个 `com.onevue.ai.config`；同时核对 Dev 的显式 Import 和 Studio/Chat 的自动扫描都被覆盖。
6. 迁移执行采用一次性 Job：部署系统负责串行调度和单实例约束，Flyway schema history/lock 负责数据库侧协调；Job 输出版本、执行时间、退出码和迁移日志。产品服务滚动重启/扩容不参与 schema migration。

状态：只读源码、POM、资源树和测试审查；未修改 Backend 源码或 POM；未创建 migration runner；未运行 Maven/应用上下文测试；Backfill 未执行；本地验收 `LOCAL_NOT_RUN`。

## 17. 2026-12-25 PR #2582 最新运行状态复核

本轮再次读取 PR、PR HEAD 对应的 Workflow Runs、Run Jobs 与 Artifacts：

- PR #2582 仍为 Open + Draft，未合并；HEAD 仍为 `1b6739485f8f76541ce8bec8b6b6d801dce35135`，Base SHA 仍为 `97569d0b1df09beabf14c34bcb2aae03e1ec8a85`。
- PR Run `51643871659` 仍为 `queued`。Job 列表显示 Architecture and authorization source guards 为 `completed / failure`，其余 Alert adapter security smoke、PostgreSQL integration tests、Linux Java 25 compile and architecture checks、Unit tests 均为 `queued`。
- 失败 Job `159632936914` 的 Jobs API 仍未提供 steps 或 logs URL；本次重新查询 Run Artifacts，返回空列表。失败 annotation 正文与实际执行日志仍不可用。
- 因此不能判断 Architecture Guard 的任何具体命令是否运行，也不能将 failure 归因于源码或某项测试。状态维持 `HOSTED_FAILURE / NO_STEP_OR_LOG_EVIDENCE / ROOT_CAUSE_NOT_VERIFIED`；其余 Job 是 `QUEUED`，不是通过。
- 本轮没有触发 rerun，没有创建新 Workflow，没有修改 Backend 源码或 PR 分支。GitHub Actions 执行前/执行层级的根因仍需通过仓库管理员可见的 Actions 服务端诊断或可读取的 Check Run annotation 确认。
- PR 描述中的分支差异仍为 ahead 56 / behind 8；本地 checkout 不可用，因此分支同步、冲突审查和本地验收均未执行。

本轮执行边界：`LOCAL_NOT_RUN`；PR 保持 Draft，不合并；PEP OFF；不执行 Provider Backfill；不启用 Outbox Worker；不部署。


## 18. 2026-12-25 本地 Workflow Job 发现器回归测试与映射表不一致

审查 Backend PR #2582 当前 HEAD `1b6739485f8f76541ce8bec8b6b6d801dce35135` 的以下文件：

- `.github/workflows/backend-ci.yml`
- `scripts/acceptance/workflow-job-map.json`
- `scripts/acceptance/discover_workflow_jobs.py`
- `scripts/acceptance/tests/test_discover_workflow_jobs.py`
- `scripts/ci-local.sh`
- `scripts/acceptance/run-local-architecture-guards.sh`

### 已确认的静态矛盾

1. 当前 Workflow 的顶层 Job IDs 是 `architecture-guards`、`linux-compile`、`unit`、`alert-channel`、`integration`；映射表也包含这五项，没有 unmapped 或 stale Job。
2. 当前映射表把五项全部标记为 `executable: true`，其中 integration 标记 `IMPLEMENTED_NOT_VERIFIED`，含义是实现存在但未验收。
3. 但 `test_discover_workflow_jobs.py` 的 `test_json_mode_keeps_stdout_valid_json` 断言当前真实映射有 `non_executable_job_count == 1`，并断言 stderr 输出 `LOCAL_WORKFLOW_DISCOVERY=PARTIAL`。
4. 同一测试文件的 `test_require_executable_rejects_partial_real_workflow_mapping` 仍断言 `--require-executable` 返回 1，并要求输出 `integration: MAPPED_NOT_IMPLEMENTED executable=false`。
5. 这两条测试断言与当前映射表直接冲突。按当前发现器实现，五个映射项均 executable=true 且无 unmapped/stale 项时，默认发现结果应为 COMPLETE；`--require-executable` 不应因 integration 而失败。这是可静态证明的测试 fixture/断言漂移，但尚未运行 Python 测试，不能报告具体实际退出码或测试失败数量。
6. Workflow 的 Architecture Guard 明确执行 `python3 -m unittest scripts.acceptance.tests.test_discover_workflow_jobs -v`。因此该矛盾是本次 `Architecture and authorization source guards` failure 的一个具体待核实候选原因，但因 GitHub Job 无 steps、无 logs、无 annotation，不能断言它就是本次 Hosted failure 根因。

### 本地执行闭环的另一处边界

- `scripts/ci-local.sh` 先执行发现器，但随后仍由脚本硬编码顺序调用 architecture、Linux compile、unit、alert、PostgreSQL integration 等命令。
- `workflow-job-map.json` 的 `local_commands` 没有被 `ci-local.sh` 读取；发现报告与实际执行计划没有程序化绑定。新增/删除 Workflow Job 时，映射和实际 runner 命令可能再次漂移。
- `run-local-architecture-guards.sh` 执行发现器测试，但本身仍是固定命令列表。它没有消费发现器 JSON 来核对本地 Job 执行覆盖率。
- 因此“Job 发现”“映射表”“本地实际执行计划”目前是三个可独立漂移的维护点。长期修复应由单一解析结果生成执行计划，或至少在执行前对 Workflow Job IDs、mapping IDs、local command registry 做严格集合/覆盖率校验；未支持 Job 必须显式 NOT_IMPLEMENTED 并使完整本地验收失败，不能只报告 PARTIAL 后继续声称完整。
- 不应简单把 `--require-executable` 加到现有发现步骤就认为问题解决；还必须确认映射命令被实际调度、执行顺序/依赖与 Workflow 语义一致，并对本地不支持的 Hosted-only 目标（例如 native Linux x86_64）单独记录为 NOT_RUN/NOT_SUPPORTED，而不是用 ARM64 容器结果替代。

### 处理状态

本轮为 PR HEAD 静态文件审查，未修改 Backend 文件、未触发 rerun、未执行 Python unittest/Bash/Maven/Docker。状态为 `STATIC_CONTRADICTION_CONFIRMED / LOCAL_NOT_RUN`。下一步需在真实 checkout 中先修复过期测试断言或明确映射语义，再新增测试验证 Workflow→mapping→executor 的端到端覆盖率，并实际运行 Architecture Guard 测试。


## 19. 2026-12-25 Workflow Job executable 声明与本地命令覆盖校验缺口

继续静态审查 Backend PR #2582 HEAD `1b6739485f8f76541ce8bec8b6b6d801dce35135` 的发现器、映射表和执行脚本，确认上一节记录的执行计划漂移之外，还存在发现器自身的完整性校验缺口。

### 已确认问题

1. `scripts/acceptance/discover_workflow_jobs.py` 的 `build_report()` 对已映射 Job 直接读取 `bool(item.get("executable", False))`，没有验证 `local_commands` 字段是否存在、是否为非空数组、命令项是否为空字符串。
2. `--require-executable` 的失败条件仅包含 `non_executable_job_count > 0`，没有将缺失/空命令、命令注册缺失或本地执行计划覆盖率不足纳入判定。
3. 因此映射项即使声明 `executable: true`，但没有有效的本地命令，也可能被报告为 executable；在没有额外执行器校验时，发现器可能输出 `LOCAL_WORKFLOW_DISCOVERY=COMPLETE`，形成“发现完整”但不能证明任务可执行的假完整状态。
4. `scripts/ci-local.sh` 仍然硬编码调用各本地 Job 命令；`workflow-job-map.json` 的 `local_commands` 并未被它消费。
5. `scripts/acceptance/run-local-architecture-guards.sh` 也有独立硬编码的 guard 命令列表。因此仅让顶层 `ci-local.sh` 消费映射表仍不足以证明 Architecture Guard 内部每个检查均已被执行。

### 修复要求

1. 发现器必须校验映射结构：每个声明 executable 的 Job 都必须有非空 `local_commands` 数组，且每条命令必须是非空、可解析的命令定义；无效项应报告明确原因并使 `--require-executable` 返回非零。
2. 分离“有映射”“有实现”“本地已验证”语义。Integration 的 `IMPLEMENTED_NOT_VERIFIED` 不应被误读为已验收通过；executable 也不能仅由配置布尔值单方面证明。
3. 将 Workflow Job IDs、映射 IDs、命令注册表和实际调度计划做严格集合及覆盖率校验；发现未映射、过期映射、空命令、重复执行映射、命令无消费者等情况均应 fail-closed。
4. 对 Architecture Guard 内部检查建立独立的命令注册与覆盖校验，或让其执行计划也由唯一清单生成；不能保留第二份未经核对的固定列表。
5. 增加回归测试：缺失 `local_commands`、空数组、空字符串、重复命令、未知命令注册、Workflow 新增 Job 未映射、映射中存在 stale Job、声明 executable 但没有调度消费者时必须失败；有效映射则验证计划中的每个命令均被准确调度一次。
6. 端到端验收必须验证实际命令执行记录，而不仅是发现器 JSON 中的静态字段。

### 本轮执行边界

本轮只读取 PR HEAD 静态文件并确认上述逻辑缺口；没有修改 Backend 源码、没有提交 PR 修复、没有运行 Python unittest/Bash/Maven/Docker，也没有触发新的 GitHub Actions Run。当前执行环境仍无 Backend 仓库 checkout，状态为 `STATIC_GAP_CONFIRMED / LOCAL_NOT_RUN`。Architecture Guard Hosted Failure 的根因仍为 `NOT_VERIFIED`，不能将本节静态发现等同于已定位 Hosted failure。PR #2582 继续保持 Draft；PEP OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 20. 2026-12-25 PostgreSQL 本地 Runner 超时与中断清理语义缺口

本轮只读复核 Backend PR #2582 HEAD `1b6739485f8f76541ce8bec8b6b6d801dce35135` 的 `.github/workflows/backend-ci.yml`、`scripts/acceptance/run_postgres_workflow_locally.py` 与 `scripts/acceptance/run-local-postgres-integration.sh`，发现两项新的本地验收可靠性缺口：

### 20.1 Job 超时未被本地 Runner 执行

- GitHub integration Job 明确设置 `timeout-minutes: 60`。
- 本地 Runner 的 `execute_steps()` 使用 `subprocess.run(...)`，没有 timeout 参数；`main()` 也未解析或执行 Job 级超时。
- 因此本地 PostgreSQL 集成验收可能无限等待，而 GitHub Hosted Job 最迟按 60 分钟终止；两边执行语义不一致，也无法保证本地执行器自身有界。
- 修复应读取 Workflow Job 的 timeout-minutes，建立单调时钟总 deadline，并将剩余时间传给每个 step；超时后记录专用状态/退出码、终止当前 shell 进程组并进入资源清理。不得将 timeout 记为 PASS 或普通 SKIPPED。

### 20.2 本地进程被中断时没有保证 Compose 清理

- Workflow 定义 `Stop CI dependencies`，使用 `if: always()`，正常失败路径会执行当前 Compose 项目的 down/volumes 清理。
- 本地 Runner 没有 SIGINT/SIGTERM 处理、没有顶层 try/finally 清理路径；`execute_steps()` 对 KeyboardInterrupt/外部终止没有恢复逻辑。
- 本地 Compose project 默认包含当前 Python PID。若用户中断本地 CI 或进程被外部终止，后续 `Stop CI dependencies` step 不会运行；下一次启动使用新 PID 的 project 名，正常启动前的清理也不会命中旧 project，可能遗留容器、网络和卷。
- 修复应在 Runner 生命周期建立可恢复的 cleanup guard：捕获可处理信号、记录中断状态、停止/等待当前 step 子进程、对本次唯一 project 执行限定范围的 Compose down；正常退出与失败退出共用 finally 清理。SIGKILL/主机掉电无法保证即时清理，应额外写入带 project 名、run metadata 和状态的残留登记，并提供只清理明确登记且确认归属的 stale-project 回收命令；严禁全局 prune 或清理其他任务资源。

### 验收要求

1. 测试 Job deadline 到期时 step 进程被终止、后续清理仍运行、最终状态为 TIMEOUT/FAILURE。
2. 测试 SIGINT/SIGTERM 时记录中断、停止子进程并仅清理当前 project。
3. 测试清理失败必须保留明确失败证据与残留 project 登记；不得覆盖原始测试失败。
4. 测试并发两个本地 project 时，中断其中一个不会清理另一个。
5. 本地报告需记录配置超时、实际耗时、超时 step、终止结果、cleanup 退出码及残留资源标识。

### 执行边界

本节为 PR HEAD 静态源码审查；没有 Backend checkout，未修改 Backend 源码，未运行 Python/Bash/Maven/Docker/PostgreSQL/Redis 测试，未触发 Hosted rerun。新发现状态：`STATIC_GAP_CONFIRMED / LOCAL_NOT_RUN`。它们不是当前 Architecture Guard Hosted failure 的已证实根因。PR #2582 保持 Open + Draft；PEP OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 21. 2026-12-25 本地 PostgreSQL Runner Compose 项目名可被外部环境覆盖

本轮继续静态审查 Backend PR #2582 HEAD `1b6739485f8f76541ce8bec8b6b6d801dce35135` 的本地 PostgreSQL Runner 与 shell wrapper，发现一项资源隔离安全缺口：

### 已确认调用链

1. `scripts/acceptance/run-local-postgres-integration.sh` 直接继承调用者环境，没有清除或拒绝外部传入的 `COMPOSE_PROJECT_NAME`。
2. `scripts/acceptance/run_postgres_workflow_locally.py::main()` 使用 `os.environ.get("COMPOSE_PROJECT_NAME", f"onevue-local-{os.getpid()}")` 选择 Compose 项目名，因此调用者环境中的同名变量会覆盖本应自动生成的本地隔离名称。
3. Workflow 的 `Clean only this run's Compose project` 与 `Stop CI dependencies` 都执行带 `down --volumes --remove-orphans` 的 Compose 清理，目标完全由 `COMPOSE_PROJECT_NAME` 决定。
4. 因而，如果运行者环境残留了其他开发任务、共享服务或部署项目的 Compose 项目名，本地验收启动前的清理可能删除该项目的容器、网络和卷。代码注释声称项目名独立隔离，但当前实现没有强制保证。

### 修复要求

- 本地 Runner 必须自行生成不可与 Hosted 命名空间混淆的项目名，例如带固定 `onevue-local-` 前缀、随机/进程唯一后缀的名称；默认不得信任调用者提供的 `COMPOSE_PROJECT_NAME`。
- 如确需支持显式覆盖，必须要求专用 `ONEVUE_LOCAL_COMPOSE_PROJECT_NAME` 参数，并严格校验允许前缀、字符集、长度、非空及禁止 Hosted/共享项目命名空间；不满足条件直接拒绝运行，不能回退到不安全名称。
- Runner 启动前输出并持久化项目名及隔离校验结果；所有 Compose 命令只能使用经验证的项目名。
- 增加回归测试：外部 `COMPOSE_PROJECT_NAME` 指向已有共享项目时，Runner 不得使用该值；非法显式名称必须在任何 Docker 命令执行前失败；并发本地 Runner 必须得到不同项目名；清理只能命中当前 Run 登记的项目。
- 增加无 Docker mock 的命令构造测试，断言清理命令中的 project 参数始终为经过隔离验证的本地名称；另增加可选 Docker IT 验证其他 project 的容器/卷保持不变。

### 执行边界

本节是 PR HEAD 的只读源码审查；没有 Backend checkout，未修改 Backend 源码，未运行 Python/Bash/Docker/PostgreSQL 测试，未执行任何 Compose 清理命令，也未触发 Hosted rerun。状态：`STATIC_SECURITY_GAP_CONFIRMED / LOCAL_NOT_RUN`。这是新增的本地资源隔离风险，不是当前 Architecture Guard Hosted failure 的已证实根因。PR #2582 保持 Open + Draft；PEP OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 22. 2026-12-25 本地 PostgreSQL 验收证据未绑定干净工作树与目标 SHA

继续只读审查 Backend PR #2582 HEAD `1b6739485f8f76541ce8bec8b6b6d801dce35135` 的 `scripts/acceptance/run_postgres_workflow_locally.py`，发现本地验收证据的源码归属尚未被强制保证：

### 已确认事实

- `main()` 将 `GITHUB_EVENT_NAME` 固定设置为 `local`；`condition_skip_reason()` 对 `github.event_name == 'workflow_dispatch'` 返回 `manual dispatch only`，因此 Workflow 中的 `Verify exact source SHA for manual acceptance` 步骤在本地 Runner 中总是被跳过。
- 本地 Runner 没有 `--expected-sha` 参数，也没有在启动任何 Compose/DB 操作前执行目标 SHA 比较。
- `run-metadata.json` 只记录 `git rev-parse HEAD` 和 branch；没有采集 `git status --porcelain`、tracked diff、staged diff、untracked 文件，也没有拒绝 dirty working tree。
- 因此开发者可以在存在未提交/未跟踪修改的工作树运行完整 PostgreSQL 验收，而报告仍只标记 HEAD SHA。该证据不能证明被验收的实际文件树等于报告记录的 commit。
- 目前 Hosted manual dispatch 的 SHA guard 不能补足本地缺口：本地 Runner 明确将事件类型设为 `local`，并跳过该步骤。

### 修复要求

1. 增加必填 `--expected-sha`（或等价明确参数）；在启动 Docker、Compose 清理、数据库操作之前，比较 expected SHA 与 HEAD，缺失/不匹配直接退出并写入失败证据。
2. 默认要求 Git 工作树干净：检查 staged、unstaged、untracked 文件；发现任意变化即拒绝完整验收。若未来确需验证工作树补丁，必须将 patch/diff 内容摘要、文件清单、状态和独立工作树标识写入证据，并明确标记为非 commit-exact 验收，不得与精确 SHA 通过记录混同。
3. 报告同时记录 expected SHA、actual HEAD、branch、dirty flag、porcelain 状态摘要、tracked diff hash、untracked 文件列表及 Runner 脚本自身版本；验证在任何资源副作用前完成。
4. 增加测试：缺少 expected SHA、不匹配 SHA、staged/unstaged/untracked 变更均在调用 Docker 前失败；干净且 SHA 匹配才允许继续；测试报告不能将 dirty tree 记为 commit-exact PASS。
5. 将 Hosted 与本地的验收证据 schema 统一，分别保留 execution environment，不允许仅凭 HEAD 字段宣称相同源码树。

### 执行边界

这是 PR HEAD 的静态审查；没有 Backend checkout，未修改 Backend 源码，未运行 Python/Bash/Maven/Docker/PostgreSQL 测试。状态：`STATIC_EVIDENCE_INTEGRITY_GAP_CONFIRMED / LOCAL_NOT_RUN`。不代表 Hosted Architecture Guard failure 的已证实根因。PR #2582 继续 Open + Draft；PEP OFF；不执行 Backfill；不启用 Outbox Worker；不部署。



## 23. 2026-12-25 Backend PR #2582 Hosted CI 失败与自托管 Runner 排队阻塞的进一步证据

本轮通过 GitHub Actions Run、Jobs、Check Runs 与分支 API 重新核验 Backend PR #2582，HEAD 为 `1b6739485f8f76541ce8bec8b6b6d801dce35135`，Run 为 `51643871659`。

### 已确认的执行事实

1. Workflow Run 创建时间为 `2026-12-24T18:28:08Z`，本轮查询时仍为 `queued`，没有形成完整的 Run 结论。
2. 五个 Job 中，`Architecture and authorization source guards` 使用 `ubuntu-latest`，在 `18:28:14Z` 已结束且结论为 `failure`，运行窗口约 6 秒。
3. 其余四个 Job（Unit、PostgreSQL integration、Linux Java 25 compile、Alert smoke）使用自托管标签 `[self-hosted, macOS, ARM64, onevue-mac]`，均仍为 `queued`。Jobs API 对这四项返回 `runner_id=0`、空 `runner_name`、空 `runner_group_name`，表明本次任务没有分配到 Runner；这属于执行基础设施/Runner 可用性阻塞，不是测试通过，也不能据此判定测试代码失败。
4. Architecture Guard Check Run 返回 `annotations_count=1`，但 Check Run 详情与 annotations endpoint 在当前 GitHub 连接中不可读取；Job steps 为空、日志下载返回 BlobNotFound、Run artifacts 数量为 0。因此实际失败命令和 annotation 正文仍未取得。
5. 已读取 Workflow，Architecture Guard 的第一个执行步骤先运行 `discover_workflow_jobs.py --json`，再运行 `test_discover_workflow_jobs`。PR HEAD 的映射表五项均声明 `executable=true`，但该测试文件仍断言真实映射有 1 个 non-executable Job，且 `--require-executable` 必须失败。按当前源码逻辑，这两条断言与映射表矛盾，是确定的测试代码缺陷；由于 Hosted 日志不可读，不能将其写成唯一且已证实的 Hosted failure 根因。
6. Branch API 对该 PR 分支返回 `protected=false`、`protection.enabled=false`、required status checks enforcement 为 `off`。这说明该分支当前未显示经典 Branch Protection/必需状态检查约束；不能据此推断 Repository Rulesets 状态。项目仍必须遵守本地验收完成后才能合并的工程规则。

### 后续处理要求

- 先修正发现器测试断言与状态语义，再扩展命令映射有效性、调度消费和实际执行覆盖率测试；不能只把预期值机械改成当前输出。
- 检查并恢复 `onevue-mac` 自托管 Runner 的在线/可接单状态；确认四个 queued Job 有实际 Runner 分配后，才可将 Hosted 运行视为有效验收执行。
- 获取 Architecture Guard 的完整 Check Run annotation/step log，确认失败命令与实际根因；不可仅根据 6 秒耗时或静态测试缺陷猜测。
- 在本地与 GitHub 两侧分别记录命令、退出码、测试数量、失败/跳过、日志路径、环境、branch、SHA 和时间；未运行不得记为通过。
- 为 PR 分支建立与项目合并规则一致的保护/必需检查机制；在规则确认前，不得依赖 PR 页面上的 mergeable 状态代替验收门禁。

### 执行边界

本节是 GitHub 元数据与 PR HEAD 静态源码复核，没有重跑任何 Job、没有创建新 Workflow Run、没有修改 Backend 源码，也没有执行本地测试。状态：`HOSTED_FAILURE_CONFIRMED / SELF_HOSTED_RUNNER_UNASSIGNED / ROOT_CAUSE_NOT_FULLY_VERIFIED / LOCAL_NOT_RUN`。PR #2582 保持 Open + Draft；不合并、不部署；PEP OFF；不执行 Backfill；不启用 Outbox Worker。



## 24. 2026-12-25 PR 分支保护与 Runner 管理接口可见性核验

本轮针对 PR #2582 的合并门禁与自托管 Runner 调度继续做只读核验，避免把不可见状态当成已配置。

### 已确认

1. PR #2582 仍为 Open + Draft，HEAD 未变化，仍为 `1b6739485f8f76541ce8bec8b6b6d801dce35135`；Run `51643871659` 中 Architecture Guard 为 failure，其余 4 个 Job 仍 queued。
2. Branch API 对 PR head branch `architecture/domain-record-persistence-separation-20261224` 返回 `protected=false`、`protection.enabled=false`、required status checks enforcement 为 `off`。因此该 PR head branch 当前没有启用经典 Branch Protection 必需检查门禁。
3. 尝试读取仓库 Rulesets API 时返回 GitHub 403，响应指出当前仓库/账户方案不支持该接口；因此无法确认是否存在 Rulesets。读取 main 分支 protection endpoint 也因当前 GitHub integration 权限不足返回 403。不得将 PR head branch 的结果外推为 main branch 或全仓保护状态。
4. 尝试读取 Actions Runner 管理 API 时，当前 GitHub connector 拒绝该 endpoint（URL not allowed）。因此可以确认本次四个 self-hosted Job 没有分配 Runner（runner_id=0、runner_name 为空），但不能从当前接口读取 Runner 注册、在线/离线、标签匹配或组授权的直接状态。
5. 当前 PR branch 列表接口能读取到大量历史/功能/验收分支；仅列出分支不代表它们有开放 PR、已运行测试或验收通过。分支状态必须逐一关联 PR/commit/workflow evidence，不得以分支存在作为测试状态。

### 后续门禁要求

- 在 GitHub 仓库设置侧人工/有权限接口核验 self-hosted Runner 的在线状态、标签、组授权、并发容量和仓库访问范围；恢复 runner 接单前，不要重复创建等价 Workflow Run。
- 由仓库管理员确认 Rulesets 与 main branch protection 实际配置；若当前方案无法使用 Rulesets，应采用可用的分支保护与 CI 门禁方案，明确必需检查，并避免仅靠 Draft 描述作为保护。
- PR head branch 与 main branch 分别记录保护状态；权限不足必须标记 `NOT_VERIFIED`，不能推断为关闭或开启。
- 所有开放分支应按 branch→PR→HEAD SHA→workflow runs→job conclusions→本地证据链逐一核验。没有可验证成功记录的分支不得标记通过。

### 执行边界

本节只记录 GitHub API 只读结果与访问限制；没有更改分支保护、Rulesets、Runner、PR 或 Workflow，没有重跑任务，也没有修改 Backend 源码。PR #2582 继续 Open + Draft；不合并、不部署；PEP OFF；不执行 Backfill；不启用 Outbox Worker。



## 25. 2026-12-25 CI 日志可恢复性与 main 漂移文件范围复核

本轮重新读取 PR #2582 的 changed files、commit comparison、Workflow Run、五个 Job 的 steps/logs，目的是判断是否出现可执行的新证据，以及 main 漂移是否触及 PR 当前变更路径。

### 复核结果

1. PR #2582 的 11 个 changed files 仍为：
   - `.github/workflows/backend-ci.yml`
   - `doc/code-history/2026-12-25-local-ci-independent-step-evidence.md`
   - `docs/development/CONTINUATION-ENGINEERING-RULES.md`
   - `scripts/acceptance/run-local-architecture-guards.sh`
   - `scripts/acceptance/run-local-postgres-integration.sh`
   - `scripts/acceptance/run_postgres_workflow_locally.py`
   - `scripts/acceptance/tests/test_run_postgres_workflow_locally.py`
   - `scripts/acceptance/tests/test_verify_postgres_workflow_module_references.py`
   - `scripts/acceptance/verify_postgres_workflow_module_references.py`
   - `scripts/acceptance/workflow-job-map.json`
   - `scripts/ci-local.sh`
2. Compare PR branch（base）到 main（head）仍为 diverged：main 比 PR branch 多 8 commits，PR branch 比 main 多 56 commits。main 侧 8 commits 的 24 个文件均位于 Auth、System Membership/Authorization 和相关 PostgreSQL 测试路径；与 PR 的 11 个 changed paths 没有同路径重叠。该结果只降低直接文本冲突风险，不能证明语义兼容，仍需真实 Git merge/rebase 后审查最终树。
3. PR HEAD 的 pull_request Workflow Run 仍只有 `51643871659`，状态 queued、无 conclusion；本轮没有观察到新 Run 或新 HEAD。
4. 再次分别请求五个 Job（Architecture Guard、Alert Adapter、PostgreSQL Integration、Linux Java 25 Compile、Unit）的 steps 和 logs。五个 steps 响应均为空数组；五个 logs 下载均返回 Azure `BlobNotFound`。因此当前连接器无法恢复该 Run 的 Job 日志，且不是只对失败 Job 单独发生。没有新增证据可确认 Architecture Guard 的失败命令，也无法从日志判断其他 queued Job 是否曾开始执行。
5. 不触发任何 rerun，也不创建新 Workflow Run；不把空 steps / BlobNotFound 解释成 Job 未执行、成功或代码根因。

### 处理结论

- Hosted failure 根因仍为 `NOT_VERIFIED`；之前发现的过期断言仍是高优先级静态缺陷候选，但不是已证实的实际失败点。
- self-hosted Job 的 runner 分配阻塞仍未解除；本轮没有 Runner 管理 API 权限。
- main 漂移需整合的 8 commits / 24 files 已明确到 Auth、Membership、Authorization、PostgreSQL IT 范围；整合时应重点做领域边界、事务/锁顺序、租户 membership 与 PEP OFF 的语义回归。
- 由于没有本地 checkout，本轮仍不能修改或测试 Backend 源码。所有本地验收保持 `LOCAL_NOT_RUN`。

### 执行边界

本节为只读复核记录；没有改动 Backend PR、分支、Workflow、Runner 或保护规则，没有重跑任务、合并或部署。PR #2582 继续 Open + Draft；PEP OFF；不执行 Backfill；不启用 Outbox Worker。



## 26. 2026-12-25 管理邮箱查询未接入唯一目标定位器

本轮继续只读追踪 Backend `main` 分支的邮箱管理查询调用链，确认此前实现的唯一邮箱定位器仍未接入生产入口；当前 PEP OFF 路径也继续经过旧的 `Mono + LIMIT 1` 查询。

### 已确认的生产调用链

1. `onevue-system/.../controller/UserController.java` 的 `GET /system/user/email/{email}` 调用 `AdminService.findUserByEmailForManagement(email)`。
2. `AdminServiceImpl.findUserByEmailForManagement` 在 `REPEATABLE_READ` 事务中调用 `executeUserDirectoryWithPep(READ_ACTION, ...)`，回调内仍执行 `userService.getByEmail(email.trim(), snapshot.tenantId())`。
3. `executeUserDirectoryWithPep` 在 `userDirectoryPepEnabled == false` 时走既有租户快照路径，再执行同一回调；因此 PEP OFF 并不会绕过或修复该邮箱查询。
4. `UserServiceImpl.getByEmail(String, Long)` 直接调用 `UserRepository.findByEmailAndTenantId(email, tenantId)`，只对空结果转换业务错误，没有检查多条结果。
5. `UserRepository.findByEmailAndTenantId` 返回 `Mono<OnevueUser>`，SQL 使用当前租户 ACTIVE Membership 和未软删除过滤，但包含 `LIMIT 1`，未提供唯一性/歧义检测，也没有明确排序。相同租户邮箱出现多条候选时，生产链会静默取得至多一条候选。
6. AdminService 后续仍检查目标 Membership、目标权限和用户目录 SQL 可见性；因此本发现确认的是目标选择歧义及错误目标选择风险，不据此宣称已经发生越权。

### 已有定位器与测试为何没有形成修复

- `UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail(email, tenantId)` 已实现：精确邮箱（仅 trim）、租户 ACTIVE Membership、主体未软删除、按 ID 排序、`FOR SHARE OF u, m`，并通过 `.take(2)` 区分 0/1/多条。
- `UserDirectoryQueryRepositoryEmailTargetTest` 已有 Mockito 单元测试，覆盖唯一结果、无结果、多结果、第二条后停止读取和无效输入不访问数据库。
- 但该方法的 Javadoc 明确写明调用来源为“后续 New RBAC 邮箱 READ 执行器”，且当前 `AdminServiceImpl.findUserByEmailForManagement` 没有调用它。该测试只验证未接入生产调用链的 helper，不构成生产入口回归测试。
- 现有 `UserServiceImplTenantTest.emailLookupUsesTenantAndHidesMissingRows` 仅验证租户参数和空结果错误，未验证重复邮箱拒绝。
- 当前检索到的 `UserDirectoryQueryRepositoryPepPostgresIT` 覆盖用户目录 count/page 与 PEP 测试事务，不覆盖邮箱定位器的真实 PostgreSQL 行为；未发现该定位器的 PostgreSQL IT 证据。

### 修复要求

1. 将管理邮箱入口迁移到唯一目标定位边界，删除该生产调用链对 `Mono<OnevueUser> + LIMIT 1` 的依赖；不要仅修改未被调用的 helper。
2. 对 0、1、多条候选分别定义稳定的业务错误语义；多条必须拒绝歧义，不得静默选择。保留租户 ACTIVE Membership、软删除、主体状态、目标用户权限和用户目录数据范围校验。
3. 明确邮箱大小写/规范化语义，保持与既有契约一致；不能在没有数据迁移与唯一约束评估时擅自改成大小写不敏感。
4. 让邮箱定位、目标 Membership/权限/范围校验处于同一个受控 `REPEATABLE_READ` 事务；审查 `FOR SHARE` 锁与 read-only 事务、并发成员关系撤销的数据库语义。
5. 增加真实 PostgreSQL IT：唯一命中、无命中、同租户重复邮箱、跨租户同邮箱、软删除主体、停用 Membership、主体停用及并发 Membership 撤销；验证不会因第一条候选不可见而静默选择或遗漏其他候选。
6. 增加 AdminService 生产入口测试，断言它确实调用唯一定位器；不能只测试 helper 本身。
7. 全仓检索并迁移 `findByEmailAndTenantId` 的调用点；保留旧 API 前必须证明没有认证/管理入口继续依赖 `LIMIT 1`。

### 执行边界

本节基于 GitHub `main` 分支文件的只读源码检查，未修改 Backend 源码、未运行单元测试或 PostgreSQL IT，也没有更改 PR。状态：`PRODUCTION_CALL_CHAIN_GAP_CONFIRMED / DATABASE_IT_NOT_VERIFIED / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。



## 27. 2026-12-25 唯一邮箱定位器的行锁与只读事务冲突

在继续评估第 26 节建议的生产接入方式时，进一步对照 `AdminServiceImpl.findUserByEmailForManagement` 的事务属性与 `UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail` 的 SQL，发现一个必须先解决的数据库执行冲突。

### 已确认的源码事实

1. `AdminServiceImpl.findUserByEmailForManagement` 标注：
   `@Transactional(transactionManager = "transactionManager", readOnly = true, isolation = Isolation.REPEATABLE_READ)`。
2. 唯一邮箱定位器 SQL 使用：
   `FOR SHARE OF u, m`，意图锁定用户与 Membership 行，防止同一事务内定位后主体/Membership 被并发变更。
3. 该定位器当前只有 Mockito/StepVerifier 单元测试；测试检查 SQL 字符串包含 `FOR SHARE`，没有在真实 PostgreSQL read-only transaction 中执行。
4. PostgreSQL 对只读事务中的行锁命令拒绝执行；`SELECT ... FOR SHARE` 会报 `cannot execute SELECT FOR SHARE in a read-only transaction`。PostgreSQL 社区提交记录明确说明只读事务的行锁路径会被拒绝；实际数据库错误行为仍须在项目所用 PostgreSQL 版本上做 IT 复核。

### 风险与影响

- 如果直接把第 26 节唯一定位器接入当前管理邮箱入口，调用仍处于 read-only `REPEATABLE_READ` 事务，则预计在执行 `FOR SHARE` 时失败，而不是完成唯一定位。
- 不能简单删除 `FOR SHARE` 来绕过错误，因为这会改变原定位器试图提供的并发 Membership/主体状态 Fence。
- 也不能只把方法改成 `readOnly = false` 就视为完成；必须审查锁顺序、事务持续时间、并发 Membership 撤销/用户停用、所有后续权限查询是否处于同一事务，以及锁冲突和死锁风险。
- 当前尚未证明该冲突已在运行环境实际触发，因为 helper 尚未接入该入口且没有真实 PostgreSQL 执行证据；状态为静态兼容性冲突已确认、运行时复现待做。

### 修复与验收要求

1. 在项目实际使用的 PostgreSQL 版本上增加真实 IT：read-only + `FOR SHARE` 必须验证为预期数据库错误；read-write + `FOR SHARE` 验证锁行为。
2. 设计并明确该管理 READ 用例的事务访问模式。若需要悲观行锁，使用明确的 read-write 事务并审查其副作用/路由；若不需要行锁，则设计可证明安全的替代并发控制，不得静默删锁。
3. 维持单一事务内的唯一邮箱定位、Membership 状态检查、目标权限、数据范围 Fence；定义并验证并发撤销与停用时的可线性化语义。
4. 增加两个以上事务并发 IT：邮箱定位与 Membership 撤销竞争、邮箱定位与用户停用竞争；检查结果只能成功于一个定义明确的顺序，或明确失败重试，不能返回已失效目标。
5. 为死锁/序列化失败定义有限重试边界和证据；不可无限重试，也不可把冲突降级为普通未找到。
6. 在真实 PostgreSQL IT 通过之前，不将唯一定位器接入视为已完成，也不修改现有生产事务属性来掩盖失败。

### 执行边界

本节由 GitHub `main` 源码静态对照与 PostgreSQL 官方/社区资料交叉确认；没有本地 Backend checkout，未运行 PostgreSQL SQL/IT，未修改 Backend 源码。状态：`STATIC_TRANSACTION_MODE_CONFLICT_CONFIRMED / POSTGRES_RUNTIME_IT_NOT_RUN / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。



## 28. 2026-12-25 用户目录只读事务契约与邮箱行锁测试缺口

继续审查 Backend `main` 的用户目录事务测试，发现第 27 节的事务冲突与现有测试契约直接关联；同时现有 PostgreSQL 代理 IT 并未验证 read-only 属性，也未执行邮箱查询 SQL。

### 已确认的测试约束

1. `UserDirectoryReadTransactionBoundaryTest` 明确将 `findUserByEmailForManagement(String)` 纳入“用户目录所有读取入口必须使用只读可重复读事务”断言，验证：
   - transaction manager qualifier = `transactionManager`
   - isolation = `REPEATABLE_READ`
   - `readOnly = true`
2. `UserDirectoryReadTransactionalProxyTest` 通过 Spring 响应式事务代理，验证包含邮箱管理查询在内的七个入口全部向事务管理器传递 `REPEATABLE_READ + readOnly=true`。
3. `UserDirectoryReadTransactionalProxyPostgresIT` 使用真实 PostgreSQL 和真实 `R2dbcTransactionManager`，但它通过 mock 的 `AdminServiceImpl` 目标方法替换业务逻辑，仅执行两次查询读取 `transaction_isolation` 和 transaction ID；没有断言 `transaction_read_only`，没有执行 `locateUniqueTargetUserIdByEmail`，也没有实际执行 `FOR SHARE`。
4. `UserDirectoryQueryRepositoryPepPostgresIT` 使用真实 PostgreSQL 验证 count/page 和部分 PEP 测试隔离路径，但当前内容没有邮箱唯一定位 SQL，也没有只读 + `FOR SHARE` 的测试。

### 结论

- 把邮箱入口改为 read-write 事务会与既有显式事务契约冲突，必须先进行架构决策并同步更新契约和测试，不能作为局部修复。
- 保持 read-only 又直接调用 `FOR SHARE`，则 PostgreSQL 会拒绝执行该行锁 SQL。PostgreSQL 历史回归输出及社区提交讨论中有明确错误示例：`cannot execute SELECT FOR SHARE in a read-only transaction`。
- 现有真实 PostgreSQL IT 没有覆盖该 SQL/事务属性组合，因此目前属于“源码事务属性和 SQL 锁语义冲突已确认、项目集成测试未复现”。
- PostgreSQL 文档指出，`FOR SHARE` 会阻塞同一行的 UPDATE/DELETE 等冲突操作；必须明确需要锁住哪些行、锁的生命周期及并发撤销语义，不能为了测试通过任意删锁或放宽事务边界。

### 下一步工程要求

1. 保留当前 read-only + REPEATABLE_READ 用户目录契约，先评估不使用行锁的安全唯一定位方案，或明确提出需变更事务契约的架构决策及影响面。
2. 在真实 PostgreSQL IT 中读取 `SHOW transaction_read_only` / `current_setting('transaction_read_only')`，并执行目标 `FOR SHARE` SQL，验证当前 PostgreSQL 版本的实际行为。
3. 将唯一邮箱定位器纳入真实 PostgreSQL IT，覆盖 0/1/多条、同租户重复、跨租户同邮箱、软删除和 Membership 状态。
4. 若选择 read-write + 行锁，更新 `UserDirectoryReadTransactionBoundaryTest`、`UserDirectoryReadTransactionalProxyTest`、PostgreSQL 代理 IT 和调用方事务语义文档；并证明该变更不会让纯查询入口错误地获得写事务权限。
5. 若选择 read-only + SERIALIZABLE/谓词锁或其他乐观策略，必须对 phantom/并发新增重复邮箱及 Membership 撤销建立可重复的并发 IT，不能仅凭 REPEATABLE_READ 快照推断唯一性。
6. 对 `FOR SHARE` 的锁定范围、事务时间、锁顺序和序列化失败重试建立明确定义，真实并发 IT 通过后才能接入生产入口。

### 执行边界

本节基于 GitHub `main` 只读读取以下源码/测试：`UserDirectoryReadTransactionBoundaryTest`、`UserDirectoryReadTransactionalProxyTest`、`UserDirectoryReadTransactionalProxyPostgresIT`、`UserDirectoryQueryRepositoryPepPostgresIT`。未修改 Backend 源码，未运行 Maven/PostgreSQL IT。状态：`READ_ONLY_TRANSACTION_CONTRACT_CONFIRMED / EMAIL_LOCK_SQL_IT_MISSING / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 29. 2026-12-25 邮箱定位缺少数据库唯一性约束与查询语义不一致

继续审查 Backend `main` 的邮箱查询仓储、领域定位器和基线数据库结构，确认邮箱歧义不仅是 `LIMIT 1` 的调用层问题，数据库基线也没有为邮箱提供唯一性约束。

### 已确认源码事实

1. `UserRepository.findByEmailAndTenantId` 按 `u.email = :email`、`m.tenant_id = :tenantId`、`m.status = 1`、`u.is_deleted = 0` 查询，使用 `LIMIT 1` 并返回 `Mono<OnevueUser>`；同租户多条匹配时会静默选取一条。
2. `UserServiceImpl.getByEmail(email, tenantId)` 直接委托该仓储方法；`AdminServiceImpl.findUserByEmailForManagement` 当前生产路径仍调用该方法，之后才检查 Membership、目标权限和目录数据范围。
3. `UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail` 使用 Flux 读取最多两条，能够区分无结果、唯一和歧义；但它使用 `FOR SHARE OF u, m`，且尚未接入旧生产入口。
4. `V1__baseline_schema.sql` 的 `onevue_user.email` 是可空的 `varchar(255)`。该基线定义的用户唯一约束/索引包括 username 等字段，但没有 email 唯一约束或 email 索引。
5. 基线 `onevue_user_tenant` 具有 `UNIQUE(user_id, tenant_id)`，保证同一用户与同一租户的 Membership 关系唯一；它不约束同一租户下不同用户的 email 唯一。

### 风险边界

- 当前证据确认：应用层 `LIMIT 1` 会隐藏同租户重复邮箱；基线数据库不阻止重复邮箱，因此不能依赖数据库唯一约束保证唯一目标。
- 这是目标定位歧义和错误目标选择风险；后续权限检查仍然存在，不能据此宣称已发生跨租户越权或权限绕过。
- 不能直接新增 `UNIQUE(tenant_id, email)`：租户资格以 Membership 为准，用户主体可跨租户；email 可空；软删除和 inactive Membership 也影响唯一性语义。必须先定义唯一性范围、大小写/规范化策略、软删除后是否可复用、历史重复治理及并发写入行为。
- 仅把读路径改成“取两条拒绝歧义”不能阻止并发写入继续产生歧义；必须同时设计邮箱写入约束或冲突工作流。

### 下一步工程要求

1. 明确 email 是全局主体标识、租户内标识，还是仅可重复的联系资料；禁止从旧 `tenant_id` 推导 Membership 唯一性。
2. 定义大小写/Unicode/空白规范化与数据库 collation/索引表达式的一致策略，保持认证与管理查询语义一致。
3. 盘点所有创建、修改、导入、第三方绑定与管理员编辑邮箱的写路径，确定数据库约束或显式身份验证/冲突工作流。
4. 对重复、NULL、软删除主体、跨租户共享邮箱进行只读数据审计；规则确定前不执行数据修复或回填。
5. 在真实 PostgreSQL IT 中覆盖并发邮箱写入、同租户多主体重复、跨租户共享、大小写差异、软删除和 Membership 状态变更。
6. 生产读路径必须对 0/1/多条做显式处理；不允许 `LIMIT 1` 静默选取目标。

### 执行边界

本节直接读取 Backend `main` 的 `UserRepository.java`、`UserServiceImpl.java`、`UserDirectoryQueryRepository.java`、`AdminServiceImpl.java` 与 `V1__baseline_schema.sql`。关于“没有 email 唯一约束/索引”的结论严格限定为基线文件；本轮未穷举全部后续迁移文件，不能据此断言所有后续迁移均未增加相关索引。未修改 Backend 源码，未运行 SQL/Maven/PostgreSQL IT。状态：`BASELINE_EMAIL_UNIQUENESS_ABSENT / LIMIT_ONE_PRODUCTION_PATH_CONFIRMED / FULL_MIGRATION_INDEX_AUDIT_PENDING / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 30. 2026-12-25 用户邮箱写入入口盘点与规范化不一致

继续追踪 Backend `main` 中 `onevue_user.email` 的实际写入入口，确认邮箱唯一性问题不能仅靠查询侧处理；现有写路径也没有统一规范化边界。

### 已确认写入入口

1. **租户管理员创建用户**：`UserController.createUser` → `AdminServiceImpl.createUser`。从 `UserSaveRequest.email` 直接调用 `user.setEmail(request.getEmail())`，未在该入口执行统一 trim/大小写规范化或邮箱唯一性检查。
2. **租户管理员更新用户**：`UserController.update` → `AdminServiceImpl.updateUser`。请求 email 非 null 时直接进入 `UPDATE onevue_user SET ... email = :email`，未见统一规范化或邮箱唯一性检查。
3. **用户本人更新资料**：`UserController.updateProfile` → `AdminServiceImpl.updateOwnProfile`。该入口对 email 调用 `trim()` 后直接 `userRepository.save(user)`；未见与管理员创建/更新共用的唯一性检查或规范化服务。
4. **CSV 用户导入**：`AdminServiceImpl.importUsersCsv` 将 CSV email 填入 `UserSaveRequest`，随后复用 `createUser(request)`；因此继承创建用户入口的原始 email 写入行为，没有独立的邮箱规则。
5. `UserSaveRequest.email` 只有字段与 Swagger 描述，没有 Bean Validation 约束（未发现 `@Email`、长度或统一规范化注解）。`OnevueUser.email` 仍是持久化实体直接字段。

### 与第三方身份绑定的边界

- `SocialIdentityRepository.bind` 的唯一键为 `(provider, open_id)`，并对不同 owner 冲突拒绝覆盖。
- `WeChatBindingRepository.bind` 的唯一键为 `(tenant_id, openid, app_type)`，并拒绝不同 user owner 冲突。
- `V326` 为第三方身份绑定增加 Membership 外键与级联清理。
- 这些约束保护的是外部 provider identity，不是用户邮箱；不能把社交绑定唯一约束当作 email 唯一性保障。第三方绑定本身也没有证据表明会更新 `onevue_user.email`。

### 新增结论

- 已确认至少三个直接邮箱写入入口（管理员创建、管理员更新、本人资料更新）使用不同处理方式；CSV 导入复用创建路径。
- 目前不能认定邮箱写入完全无验证：本轮只检查上述入口和 DTO，尚未穷举所有 service/repository/外部导入写路径及数据库触发器；但这些已确认入口没有统一邮箱身份策略。
- 创建入口和管理员更新入口保留请求原始字符串；本人资料入口 trim。相同邮箱在不同空白输入下可能存储成不同值，而查询使用精确相等；这会造成身份匹配不一致。
- 当前不应擅自做 lowercase：邮箱 local-part 的大小写语义、域名规范化、Unicode/IDNA、验证确认状态和产品身份策略都需要明确；应先定义 canonicalization 规则，再做迁移与唯一性约束。
- 用户本人资料更新入口未见与管理员写入口相同的显式事务/行锁结构；需单独验证其事务、审计和认证版本语义，但本节不将其直接定性为安全绕过。

### 下一步工程要求

1. 先定义 email 的身份属性与规范化算法；对“缺失/空字符串/全空白”定义一致存储语义。
2. 将管理员创建、管理员更新、本人资料更新、CSV 导入统一委托到一个邮箱变更领域用例/Port；调用方不得自行 trim/lowercase。
3. 该用例必须在写入前执行冲突检测，并依赖数据库最终并发约束或等价的原子唯一性策略，不能只做先查后写。
4. 若邮箱承担登录/找回凭据身份，增加邮箱验证状态和变更验证流程；未验证的新邮箱不能直接替代已验证身份。若只是联系资料，则必须禁止 Auth 入口把它当作唯一凭据。
5. 写入失败需返回稳定、可区分的“邮箱已占用/规范化冲突/验证未完成”业务错误，不泄漏其他租户用户资料。
6. 为四条路径增加统一契约测试与 PostgreSQL 并发写入 IT，覆盖 NULL、空白、前后空格、大小写、Unicode、跨租户共享和同租户冲突。
7. 全量盘点其余写入点与所有后续 Flyway migration；当前唯一性缺失结论仍只限定在已读的 V1 基线，不能推断后续全部迁移均未创建 email 索引。

### 执行边界

本节读取 Backend `main` 的 `UserController.java`、`AdminServiceImpl.java`、`UserSaveRequest.java`、`UserServiceImpl.java`、`SocialIdentityRepository.java`、`WeChatBindingRepository.java`、`V59__user_social_identity.sql`、`V326__social_identity_membership_lifecycle_fk.sql`。未修改 Backend 源码，未执行 Maven/PostgreSQL IT，未执行数据审计或迁移。状态：`EMAIL_WRITE_PATHS_PARTIALLY_CONFIRMED / NORMALIZATION_INCONSISTENCY_CONFIRMED / FULL_WRITE_PATH_AND_MIGRATION_AUDIT_PENDING / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 31. 2026-12-25 邮箱相关迁移的定向复核（非全量审计）

在第 29、30 节的基础上，继续检查 Backend `main` 中与用户/身份/目录相关的候选 Flyway migration，避免把 V1 基线结论直接外推到全部迁移。

### 本次实际读取的候选迁移

- `V49__user_profile_fields.sql`：只为 `onevue_user` 增加 weight、gender、english_name、remark、post_codes、offices_json、ext_json、custom_json；未修改 email。
- `V50__user_data_scope.sql`：创建用户数据范围表，与邮箱字段无关。
- `V59__user_social_identity.sql`：创建 `onevue_user_social`，唯一约束为 `(provider, open_id)`，不是 email。
- `V91__file_storage_provider_identity.sql`、`V98__ai_studio_stage_attempt_node_membership.sql`：未发现 email DDL。
- `V275__ai_dev_workspace_repository_identity.sql`：未发现 email DDL。
- `V299__user_data_scope_explicit_state.sql`、`V300__user_data_scope_state_dimensions_complete.sql`：用户数据范围状态迁移，未发现 email DDL。
- `V308__user_employee_tenant_scoped_relation.sql`：用户-员工租户关系与索引，不是 email 唯一约束。
- `V309__auth_version_outbox_employee_membership_event.sql`：未发现 email DDL。
- `V318__rbac_user_directory_scope_field_mapping.sql`、`V320__user_directory_field_resource_action_catalog.sql`、`V321__user_directory_lookup_field_resource_action_catalog.sql`：目录字段权限目录中包含 EMAIL 字段及 READ 操作定义，但没有在该字段目录中建立用户邮箱唯一约束。
- `V323__oauth_client_global_identity.sql`：未发现 email DDL。
- `V326__social_identity_membership_lifecycle_fk.sql`：为社交身份绑定增加 Membership 外键与级联删除，不约束用户邮箱。

### 当前可支持的结论

- 在本次实际读取的上述候选迁移中，没有发现对 `onevue_user.email` 创建 UNIQUE constraint/index 或统一 email canonical column 的定义。
- V59/V326 的第三方身份唯一性与 Membership 完整性约束不能替代用户邮箱唯一性。
- V320 的 EMAIL 目录资源只是授权字段目录，不能证明邮箱值在数据库中唯一或已验证。
- GitHub 代码搜索接口本轮对 email 相关查询返回空结果，无法据此确认全仓没有其他迁移或 SQL 写入；代码搜索索引不作为全量审计证据。

### 审计边界与剩余工作

Backend 仓库当前树中共有 328 个 SQL migration 文件。本轮只读取上面列出的候选文件，没有逐一读取全部 328 个文件，也没有执行数据库 catalog 查询。因此状态必须保持为 `TARGETED_MIGRATION_REVIEW_NO_EMAIL_UNIQUE_DDL_FOUND / FULL_MIGRATION_AUDIT_PENDING`，不得写成“全量迁移不存在 email 唯一索引”。

下一步需要在可执行的干净 checkout 与 PostgreSQL 环境中：
1. 对所有 Flyway migration 和 schema SQL 做完整内容扫描，并核对 Flyway 实际迁移顺序。
2. 对真实目标数据库查询 `pg_constraint`、`pg_indexes`、`information_schema.columns`，确认 email 列、索引、约束和触发器现状。
3. 在统一邮箱身份规则确定后，先审计现存重复值/空白值/规范化冲突，再设计迁移；不能在没有数据审计时直接创建唯一索引。

本节仅为静态候选迁移复核；未连接 PostgreSQL、未执行 Flyway、未修改 Backend 源码、未运行本地验收。状态：`TARGETED_MIGRATION_REVIEW_COMPLETE / FULL_MIGRATION_AUDIT_PENDING / DATABASE_CATALOG_NOT_RUN / LOCAL_NOT_RUN`。


## 32. 2026-12-25 Auth 登录契约确认：当前邮箱不是登录标识

为避免邮箱唯一性改造错误扩大为全局身份重构，继续核对 Auth 模块真实登录请求、Port 和 Adapter。

### 已确认的认证契约

- `LoginRequest` 只包含 `username`（以及密码/租户相关请求字段），没有 email 登录字段。
- `AuthUserLookupPort` 暴露 `authenticateByUsername`、`findByUsername`、`findByUsernameAndTenantId`、`findByPhone` 等查询；没有 email lookup Port。
- `R2dbcAuthUserLookupAdapter.authenticateByUsername` 调用 `UserRepository.findNotDeletedByUsername`，没有按 email 查询。
- SMS 登录请求使用 phone，调用 `AuthUserLookupPort.findByPhone(phone, tenantId)`。
- Passwordless 登录请求使用 username，调用 `findByUsername(username)`。
- `AuthenticatedUserSnapshot` 包含 email 字段，Adapter 将其映射进认证快照；但认证查询并不使用 email 来定位用户。当前可见用途是登录上下文/用户资料输出，而不是登录标识。

### 架构结论

基于当前 main 的实际接口契约，`onevue_user.email` 应先按**联系资料属性**治理，不应未经产品决策就提升为全局认证主体标识，也不应因此直接增加全局唯一约束或把 email 加入 Auth 登录查询。

这不代表邮箱字段无需治理：

1. 管理端现有 `GET /system/user/email/{email}` 返回单一目标，因此必须明确同一租户重复邮箱时的行为。可选方向是返回候选列表，或在产品明确要求“租户内唯一联系邮箱”后实施租户范围约束；在决策前查询必须拒绝歧义，不能 `LIMIT 1`。
2. 若邮箱仅为联系资料，跨租户/跨用户共享邮箱应按产品隐私和联系信息策略处理，不可用全局唯一约束误伤主体模型。
3. 写入仍需统一空白处理和格式/长度验证。规范化要遵循联系资料语义，不应擅自将 local-part 全部小写；域名可按标准处理，但需与存储、检索和展示规则一致。
4. 如果未来要将邮箱作为登录标识，必须作为独立身份能力设计：验证状态、变更验证、主体/租户范围、冲突处理、恢复流程、Auth Port 和登录 DTO 一并变更，并补真实 PostgreSQL 并发测试；不能只给 email 加索引。

### 执行边界

本节读取 Backend `main` 的 `LoginRequest.java`、`AuthUserLookupPort.java`、`R2dbcAuthUserLookupAdapter.java`、`AuthServiceImpl.java`、`AuthenticatedUserSnapshot.java`、`SmsLoginController.java`、`PasswordlessLoginController.java`。结论限定于当前 Auth 源码契约；不代表所有外部 SSO/未来认证插件均已穷举。未修改 Backend 源码，未运行 Auth 测试或 PostgreSQL IT。状态：`EMAIL_NOT_AUTHENTICATION_IDENTIFIER_IN_CURRENT_AUTH_CONTRACT / EMAIL_CONTACT_ATTRIBUTE_POLICY_RECOMMENDED / PRODUCT_SCOPE_DECISION_PENDING / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 33. 2026-12-25 用户目录邮箱字段读取授权缺口

继续核对 V320 将 EMAIL 分类为敏感个人信息并登记 `USER_DIRECTORY.FIELD.EMAIL/READ` 后，沿两个实际 Controller 路径检查字段授权是否真正约束邮箱检索与响应。

### 已确认路径 A：membership candidates 响应未执行字段白名单投影

- `UserController.membershipCandidates` 为 `GET /system/user/membership-candidates`，仅要求角色 `ADMIN/TENANT_OWNER/TENANT_ADMIN` 与 `system:user:edit`。
- Controller 直接返回 `adminService.searchMembershipCandidates(username, email)`，没有读取 `currentUserFieldPermissions()`，也没有调用可信字段投影。
- `AdminServiceImpl.searchMembershipCandidates` 的 SQL 同时选择 `u.email`，无论调用方按 username 还是 email 定位，都会把候选用户 email 映射到 `UserMembershipCandidate.email`。
- `UserMembershipCandidate` record 无字段过滤逻辑，直接序列化 email。
- 因而当前代码路径没有证明调用方具有 `system:user:email`（旧字段白名单）或 New RBAC `USER_DIRECTORY.FIELD.EMAIL/READ`，仍会返回邮箱字段。这里确认的是字段授权执行缺口；不据此声称所有拥有 edit 权限的人都可访问任意租户用户，SQL 仍限制当前 TenantContext、用户有效状态及可加入成员条件。

### 已确认路径 B：邮箱定位接口存在字段授权与检索授权分离

- `UserController.getByEmail` 的 `GET /system/user/email/{email}` 仅要求 `system:user:list`。
- Controller 再读取 `AdminServiceImpl.currentUserFieldPermissions()`，用旧字段 token 对 `UserManagementLookupResponse` 做投影；因此响应中的 email 字段可被隐藏。
- 但邮箱作为路径参数已参与目标定位；`UserManagementLookupResponse.from(OnevueUser, Set<String>)` 无论字段白名单如何，都会输出目标 `id`。因此未获邮箱字段读取授权的调用方仍可能通过匹配/不匹配响应及目标 ID 获得邮箱关联信息。实际可观察范围受 `system:user:list`、租户、Membership、目标用户权限和用户目录数据范围限制。
- 该 GET 路由把邮箱值放入 URL path；需要评估网关、反向代理、访问日志、链路追踪和浏览器历史的路径记录风险。建议迁移为 POST 查询体或受控查询参数，并对日志字段脱敏。
- 当前 Controller 使用旧字段白名单 Set 重载，而 DTO 的可信 New RBAC Projection 重载未在该 Controller 路径使用。由于开发期 PEP 必须保持 OFF，这不应被误报为 PEP 已启用；但新旧字段授权边界必须在 PEP 切换前完成明确适配。

### 设计与修复要求

1. `membership-candidates` 的字段响应必须使用与用户目录其他接口一致的服务端字段投影；未授权 EMAIL.READ 时 email 不得出现在 JSON 中。更严格的方案是将候选选择所需的最小字段与可展示字段分离，按调用者权限返回。
2. 以 email 作为查询条件也应单独检查 EMAIL.READ/查询授权，不能只靠响应投影；否则仍可能构成邮箱存在性探测。若业务确需允许“按邮箱加入成员”，应定义独立、最小化的 `MEMBERSHIP_CANDIDATE_LOOKUP_BY_EMAIL` 操作，并限制速率、审计和返回字段，不自动授予 EMAIL.READ。
3. `GET /email/{email}` 应改为不把邮箱放在 URL path 的请求契约；同时要求邮箱定位能力与 EMAIL 字段读取能力分别明确，不可把普通 `system:user:list` 当作敏感字段读取授权。
4. 不论 PEP OFF/ON，Controller、Service 与 DTO 都必须有同一套可验证字段投影契约；PEP OFF 使用明确的旧 RBAC 兼容适配器，PEP ON 才使用可信 New RBAC Projection。不得让两套逻辑在无测试情况下隐式混用。
5. 增加 Controller HTTP 安全测试与 Service/DTO 测试：仅有 `system:user:edit` 但无 EMAIL.READ 时按 username/email 查询均不得返回 email；未授权的 email 查询不能暴露目标 ID/匹配状态；获准的最小候选查询只能返回规定字段；租户和 Membership 限制仍保持。
6. 为路径日志脱敏增加网关/应用日志集成测试，确认 email 不会被记录为 URL path 或 query 原文。

### 执行边界

本节读取 Backend `main` 的 `UserController.java`、`AdminServiceImpl.java`、`UserMembershipCandidate.java`、`UserManagementLookupResponse.java`、`UserListFieldPermissionCatalog.java`、`V320__user_directory_field_resource_action_catalog.sql` 及相关字段目录测试。未修改 Backend 源码，未执行 HTTP/数据库测试，未启用 PEP。状态：`EMAIL_FIELD_PROJECTION_GAP_CONFIRMED_FOR_MEMBERSHIP_CANDIDATES / EMAIL_LOOKUP_ORACLE_RISK_CONFIRMED_BY_STATIC_PATH / RUNTIME_EXPLOITABILITY_NOT_TESTED / PEP_OFF`。不执行 Backfill；不启用 Outbox Worker；不部署。


## 34. 2026-12-25 邮箱单目标查询与成员候选查询契约分离

继续核对邮箱作为联系资料属性时，两个 Controller API 对“一个邮箱可能对应多个用户”的业务语义。

### 已确认的两个不同 API 契约

1. `GET /system/user/email/{email}`：
   - `UserController.getByEmail` 返回 `Mono<UserManagementLookupResponse>`，是单目标管理查询，不是候选列表。
   - 调用链为 `AdminServiceImpl.findUserByEmailForManagement` → `UserServiceImpl.getByEmail(email, tenantId)` → `UserRepository.findByEmailAndTenantId`。
   - `findByEmailAndTenantId` 当前为 `Mono<OnevueUser>`，SQL 使用 `LIMIT 1`；同租户多个用户邮箱相同会被静默折叠为单一结果。
   - `AdminServiceImpl` 外层保持只读 `REPEATABLE_READ`，并继续执行 Membership、目标用户权限和用户目录可见性检查；不能为了消除歧义而绕过这些检查或改成无租户全局查询。

2. `GET /system/user/membership-candidates`：
   - `UserController.membershipCandidates` 返回 `Flux<UserMembershipCandidate>`，明确是最多 20 条候选。
   - `AdminServiceImpl.searchMembershipCandidates` 接受精确 username/email，按当前 `TenantContext` 查询全局有效、非平台管理员、当前租户无 ACTIVE Membership 的用户。
   - SQL 对 username/email 使用 `LOWER(...)` 精确比较并 `LIMIT 20`；结果可包含多个同邮箱用户，DTO 带 userId、username、nickname、email、membershipState。
   - 该 API 是“加入当前租户”的候选检索，不等同于一般用户目录单目标读取，也不能被当成通用邮箱查人 API。

### 业务语义结论

- 目前源码没有证明邮箱是登录标识或租户内唯一标识；不能增加全局 email UNIQUE，也不能把单目标接口的歧义通过任意排序或 `LIMIT 1` 隐藏。
- 对现有 `GET /system/user/email/{email}`，在产品尚未决定“重复邮箱应返回多条还是限制唯一”之前，最安全且最小的兼容行为是：保留单目标返回契约，但 Repository 返回有界候选集合，Service 对 0 条返回既有 NOT_FOUND 语义、1 条继续既有 Membership/权限/Fence 检查、2 条及以上返回明确的 `ADMIN-USER-EMAIL-AMBIGUOUS`（或统一错误目录中经确认的等价冲突码）。不得任取第一条。
- 若产品希望用户可从重复邮箱中选择目标，应另行设计明确的候选列表 API/交互，返回最小必要字段并逐个按目标权限校验；不要让原单目标接口暗中变成不确定选择。
- `membership-candidates` 继续承担“添加租户成员”的候选用途，但必须落实第 33 节的 EMAIL 查询授权和字段投影要求；候选数量上限、精确匹配、租户上下文与生命周期过滤都应保留。

### 验收要求

- Service 单元测试：邮箱无匹配、唯一匹配、两个及以上匹配；重复匹配时不得触发任一目标的权限/详情读取。
- PostgreSQL IT：同租户两名不同用户使用同一邮箱时，单目标 API 必须拒绝歧义；不同租户同邮箱不应互相影响；ACTIVE Membership 与软删除条件保持；在并发修改 Membership/邮箱时维持既有 REPEATABLE_READ 和用户/成员锁顺序。
- Controller HTTP 测试：0/1/多条的 HTTP 状态和错误码稳定；唯一目标仍执行字段投影与目标权限检查；不得泄漏任意一个重复候选的 ID。
- 候选列表测试：多条候选按既定上限返回，且 EMAIL 查询授权与 EMAIL 响应字段投影独立验证。

### 执行边界

本节读取 Backend `main` 的 `UserController.java`、`AdminServiceImpl.java`、`UserServiceImpl.java`、`UserRepository.java`、`UserMembershipCandidate.java` 与 `UserManagementLookupResponse.java`。本轮仅静态核对和契约整理，未修改 Backend 源码，未运行单元测试、HTTP 测试或 PostgreSQL IT。状态：`SINGLE_TARGET_EMAIL_API_AMBIGUITY_CONFIRMED / MEMBERSHIP_CANDIDATE_API_IS_MULTI_RESULT / PRODUCT_API_POLICY_PENDING / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 35. 2026-12-25 邮箱查询测试覆盖与授权回归缺口

在第 34 节确认 API 契约后，继续检查现有测试是否覆盖实际生产调用链及 HTTP 字段授权。

### 已确认测试事实

- `UserServiceImplTenantTest.emailLookupUsesTenantAndHidesMissingRows` 只 mock `UserRepository.findByEmailAndTenantId` 返回 `Mono.empty()`，断言 `DB-RESULT-NULL` 和租户参数；没有覆盖唯一结果、重复结果、停用用户、软删除/ACTIVE Membership SQL 条件。
- `UserDirectoryQueryRepositoryEmailTargetTest` 覆盖唯一、零条、多条、第二条后停止读取、输入校验及 SQL 片段，但它测试的是 `UserDirectoryQueryRepository.locateUniqueTargetUserIdByEmail`，不是 `UserController.getByEmail` 实际调用的 `UserServiceImpl -> UserRepository` 路径。
- 该定位器测试使用 Mockito/StepVerifier，不是 PostgreSQL IT；它不能证明 `FOR SHARE` 在生产事务边界中可执行，也不能替代第 27/28 节记录的只读 REPEATABLE_READ 与锁模式冲突分析。
- 已检查的 `UserControllerMembershipHttpSecurityTest` 覆盖 membership-candidates 的匿名拒绝、角色/权限组合，但成功用例仅断言 HTTP 200；没有断言响应 JSON 不包含 email，也没有覆盖 EMAIL.READ 授权矩阵。
- `UserControllerMembershipAuthorizationMetadataTest` 仅验证该路由的角色/权限注解、GET 路径和 Flux 返回类型，不验证字段投影或邮箱查询授权。
- 当前检索到的相关测试没有证明 `GET /system/user/email/{email}` 的 HTTP 响应字段投影、邮箱匹配侧信道、目标 ID 泄露、重复邮箱拒绝或 URL 日志脱敏已经得到覆盖。

### 修复测试顺序

1. 先统一生产查询链契约：避免将 `UserDirectoryQueryRepository` 中带 `FOR SHARE` 的查询原语直接塞入现有只读 REPEATABLE_READ 路径，除非先证明事务兼容；优先设计符合既有事务隔离和锁序的候选查询方案。
2. 为 `UserRepository.findByEmailAndTenantId` 建立实际 SQL 候选查询测试，再为 `UserServiceImpl` 增加 0/1/多条行为测试；调用方必须明确消费多条结果并拒绝歧义。
3. 为 `AdminServiceImpl.findUserByEmailForManagement` 增加服务层测试，验证多条候选时不触发目标 ID、Membership、字段或目录详情读取；唯一候选仍完整执行既有权限/Fence 检查。
4. 为 Controller 增加真实 WebTestClient 测试，覆盖 EMAIL.READ 有/无、候选查询与字段展示分别授权、0/1/多条结果、HTTP 状态/错误码及响应 JSON 字段。
5. 为真实 PostgreSQL IT 覆盖相同租户重复邮箱、跨租户相同邮箱、ACTIVE/INACTIVE Membership、软删除、停用用户、并发邮箱/Membership 修改和事务代理属性。
6. 为网关/应用访问日志添加 URL 脱敏测试，迁移邮箱查询请求契约时确保日志、trace 与错误响应不泄漏原始邮箱。

### 执行边界

本节读取 Backend `main` 的 `UserServiceImplTenantTest.java`、`UserDirectoryQueryRepositoryEmailTargetTest.java`、`UserControllerMembershipHttpSecurityTest.java`、`UserControllerMembershipAuthorizationMetadataTest.java` 及其对应生产类。仅静态测试覆盖审查；未修改 Backend 源码，未运行任何测试，未执行 PostgreSQL IT。状态：`PRODUCTION_EMAIL_LOOKUP_CHAIN_UNCOVERED_FOR_DUPLICATES / EXISTING_UNIQUE_LOCATOR_TEST_IS_NOT_PRODUCTION_PATH / HTTP_EMAIL_AUTHORIZATION_COVERAGE_GAP / LOCAL_NOT_RUN`。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署。


## 36. 2026-12-25 PR #2582 已合并与 main 验收状态复核

### 状态更正（以 GitHub 当前 API 为准）

- PR #2582 `architecture/domain-record-persistence-separation-20261224` 当前为 `closed` 且 `merged=true`，合并时间 `2026-12-24T19:36:42Z`，合并提交 `3a8beb7bd8270efaf3f4e36fe91199efa54f923d`。
- 合并提交父节点为原 PR HEAD `1b6739485f8f76541ce8bec8b6b6d801dce35135` 与当时 main `97569d0b1df09beabf14c34bcb2aae03e1ec8a85`，提交信息为 `merge verified main into reopened #2582`。
- 当前 `main` HEAD 已前进至 `bd2697e24860e1682b166746e64b338ec3879c23`，其父节点正是上述 merge commit；Compare API 显示 merge commit 是当前 main 的祖先，main 在其后增加 1 个提交。因此 PR 的代码确实已经进入 main，不能再描述为“PR 仍 Open + Draft”。
- 该状态与此前工程规则中“本地验收、分支同步及必需 Hosted 检查通过前不合并”的门槛不一致。这里只记录事实和流程偏差，不推测是谁触发或批准合并，也不尝试重写 main 历史或自动回滚。

### 合并后的 CI 状态

- main HEAD `bd2697e24860e1682b166746e64b338ec3879c23` 对应 Push Workflow Run `51654169810`（run number `15651`），当前 `queued`。
- 该 Run 的 `Architecture and authorization source guards` Job 已 `completed/failure`；`Linux Java 25 compile and architecture checks`、`Unit tests`、`PostgreSQL integration tests`、`Alert adapter security smoke` 仍 `queued`，不能计为通过。
- 该 Guard Job 的步骤与日志当前不可读取；failure 根因保持 `NOT_VERIFIED`。本轮未触发 rerun。
- 原 PR Run `51643871659` 的状态仍为 queued，Guard failure，其余 4 Jobs queued；该旧 Run 不作为 main 当前 SHA 的验收结果。

### main 后续提交审查

- `bd2697e...` 的提交信息为 `fix(ci): register missing PG suites and isolate local workflow report evidence`，只变更 `.github/workflows/backend-ci.yml`、`docs/development/CONTINUATION-ENGINEERING-RULES.md`、`scripts/acceptance/run_postgres_workflow_locally.py` 三个文件。
- Workflow 将 5 个此前遗漏的 Auth/Membership/Outbox PostgreSQL IT 类加入既有 Maven 测试选择器。
- 本地 PostgreSQL Runner 调整 run-id / Compose project 名称，并清理 target 下旧测试报告目录以避免历史报告复制覆盖；这只是静态读取提交 diff，不能据此证明前述第 20–22 节的 Compose 外部变量隔离、timeout、interrupt cleanup、expected SHA/dirty tree 等缺口已全部修复。
- 当前 main 最新提交的 CI Guard 仍失败，说明上述提交尚未获得完整 Hosted 验收。

### 本轮处理边界与后续

本轮仅调用 GitHub API 核对 PR、merge commit、main ref、compare 祖先关系、main 最新提交 diff 与 workflow jobs；未修改 Backend 源码，未运行本地测试或 PostgreSQL IT，未执行部署、回滚或历史改写。状态：`PR_2582_MERGED / MAIN_CONTAINS_MERGE_COMMIT / MAIN_GUARD_FAILURE / OTHER_REQUIRED_JOBS_QUEUED / ROOT_CAUSE_NOT_VERIFIED / LOCAL_NOT_RUN_THIS_SESSION`。

后续以当前 main HEAD 为唯一工作基线：先取得 Architecture Guard 失败 annotation/日志或复现命令，定位根因；再在可用 checkout 中审查 Runner 变更是否真正关闭既有安全缺口，并完成本地 + Hosted 双通道验收。禁止把 PR merge 事件、PR 评论中的自述或 queued Jobs 当作测试通过证据。PEP 保持 OFF；不执行 Backfill；不启用 Outbox Worker；不部署；不自动 revert。


## 37. 2026-12-25 main Architecture Guard 诊断产物与执行映射复核

### 复核基线

- Backend main HEAD：`bd2697e24860e1682b166746e64b338ec3879c23`。
- Workflow Run：`51654169810`。
- Architecture Guard Job：`159667290922`，状态 `completed/failure`。
- 其他四个 Job：仍为 `queued`。
- 本轮重新请求五个 Job 的 steps，均返回空数组；五个 Job logs 均返回 Azure `BlobNotFound`。失败命令和 annotation 正文仍不可读取，Hosted 根因保持 `NOT_VERIFIED`。

### 已确认的诊断产物缺口

只读检查 `.github/workflows/backend-ci.yml`：

1. Architecture Guard 的首个步骤 `Discover workflow jobs and audit local execution mappings` 执行发现器，并将 unittest 输出写入 `workflow-job-discovery-tests.log`。
2. `Preserve architecture guard diagnostics` 的 artifact path 未包含 `workflow-job-discovery-tests.log`，也未包含 `workflow-job-discovery.json` 或 PostgreSQL module audit test 的独立日志。
3. `Publish architecture guard diagnostics summary` 的循环清单同样没有这些首阶段产物。
4. 因此，首个步骤失败时，其关键日志没有进入当前设计的 artifact / Step Summary 诊断通道。该缺口会降低失败可诊断性；它本身不能证明当前 Guard 是在哪个测试或命令失败。

### 执行映射完整性仍未闭环

读取 `scripts/acceptance/discover_workflow_jobs.py`、`workflow-job-map.json`、`scripts/ci-local.sh`、`run-local-architecture-guards.sh` 与 `test_discover_workflow_jobs.py`：

- 发现器仍以 `bool(item.get("executable", False))` 作为可执行判断；没有校验 `local_commands` 是否非空且均为有效字符串，没有校验命令是否注册，也没有核对实际消费者/调度证据。
- 映射表声明的命令仍未成为本地总执行计划的唯一数据源；`scripts/ci-local.sh` 和 Architecture Guard Runner 保留各自固定命令序列。
- 测试文件中当前两个真实 Workflow 断言与当前映射表在静态文本层面一致：5 个 Job、0 个 non-executable，integration 显示 `IMPLEMENTED_NOT_VERIFIED executable=true`。这只排除了先前已过期断言仍留在当前文件这一种静态可能，不代表测试已经运行，也不解释 Hosted Guard failure。
- 当前发现器及映射闭环缺口仍需要真实 checkout 中实现命令注册、唯一计划消费、执行覆盖率与逐命令证据校验；不可仅增加测试或修改期望值。

### 后续修复要求

1. 将 discovery JSON、discovery unittest、PostgreSQL module audit unittest 的日志纳入 artifact 和 Step Summary；即使首阶段失败也必须有 `if: always()` 诊断步骤保存已有日志。
2. 让本地执行计划由单一 Job 映射/命令注册清单生成；验证 Workflow Job IDs、映射 IDs、命令注册、实际调度与执行证据集合一致。
3. 对空命令、非法命令、未注册命令、重复命令、未消费映射、实际执行覆盖率不足添加 fail-closed 回归测试。
4. 在真实 checkout 运行首阶段命令、完整 Architecture Guard 与本地 CI，保存真实退出码和日志；之后才针对新 SHA 获取 Hosted 验收结果。

本轮仅读取 main 文件和 GitHub Actions 状态，未修改 Backend 源码、未运行本地测试、未触发 rerun、未创建新 Workflow Run。状态：`DIAGNOSTIC_ARTIFACT_GAP_CONFIRMED / EXECUTION_MAPPING_GAP_STILL_OPEN / HOSTED_ROOT_CAUSE_NOT_VERIFIED / LOCAL_NOT_RUN`。不自动回滚 main、不部署；PEP OFF；不执行 Backfill；不启用 Outbox Worker。


## 38. 2026-12-25 合并后本地 PostgreSQL Runner 安全缺口复核

### 新证据：PR 评论中的本地验收自述

- PR #2582 的评论 `8044237694` 自述：本地 PostgreSQL workflow 64 steps PASS、0 failed、0 dependency-blocked，strict coverage COMPLETE，Python 30 tests pass；同时明确写出“全量 unit/IT=0”。
- 该评论是 PR 参与者自述，不是本轮可独立复核的本地命令输出、日志、报告文件或 commit-exact source evidence。尤其全量 unit/IT=0，不能把 64 个 Workflow shell steps 的执行器成功解释成 64 个 PostgreSQL suites 测试通过。
- 当前 main 对应 Run `51654169810` 仍为 `queued`，Architecture Guard Job 已 failure，其他 4 Jobs queued；这不提供上述本地运行的可重复证据。

### main 最新 Runner 源码复核

基线 `bd2697e24860e1682b166746e64b338ec3879c23`，文件 `scripts/acceptance/run_postgres_workflow_locally.py`（blob `7caaa8f58bfc52488c8cb550ea1977f895729c2f`）与其测试文件（blob `27c9d8971e34c11a5b45cc736eaa648ec975bff3`）：

1. **Compose 项目名仍可被外部覆盖。** `project = os.environ.get("COMPOSE_PROJECT_NAME", f"onevue-ci-{run_id}-{attempt}")` 仍信任继承环境变量。后续将其写入 Runner env；Workflow 的清理步骤通过该变量执行 `docker compose down --volumes --remove-orphans`。因此 run-scoped 默认命名并没有消除外部 `COMPOSE_PROJECT_NAME` 覆盖共享资源的风险。现有测试未覆盖外部覆盖和拒绝不安全项目名。
2. **仍没有 commit-exact source gate。** CLI 只有 `--report-dir` 与 `--list-steps`，没有 `--expected-sha`；执行前只记录 `git rev-parse HEAD`、branch，不执行 staged/unstaged/untracked dirty-tree 检查。不能保证被测文件树等于记录的 commit。
3. **本地手动 dispatch SHA 步骤仍被跳过。** `execute_steps()` 将 `GITHUB_EVENT_NAME` 固定为 `local`；`condition_skip_reason()` 对 `github.event_name == 'workflow_dispatch'` 返回 `manual dispatch only`。没有本地等价的 expected SHA 校验替代项。
4. **中断清理仍无本地 finally/SIGINT/SIGTERM 闭环。** Runner 逐步 `subprocess.run`，没有 `try/finally` 或信号处理确保退出前清理 Compose 项目。Workflow YAML 的 `if: always()` 只适用于 GitHub Actions 执行，不会自动保护本地 Python Runner 的 Ctrl-C/进程中断。
5. **无单步 timeout 执行。** `subprocess.run()` 未传 `timeout`，Runner 不执行 Workflow Job/step timeout 的等价限制。挂起命令可能无限等待。
6. **清理测试报告范围过宽。** 执行前对 `ROOT.rglob('target')` 下所有 `surefire-reports`、`failsafe-reports` 或名称含 `-reports` 的目录直接 `shutil.rmtree`。这会删除工作树中所有模块的既有报告，不局限于本次运行生成的报告目录；没有备份/运行目录隔离，也没有针对并发本地 Maven 任务的保护。
7. **测试未锁定上述安全属性。** `test_run_postgres_workflow_locally.py` 有解析、条件、依赖和报告相关单测，但当前测试内容未覆盖外部 Compose 项目名、expected SHA、dirty tree、Ctrl-C/SIGTERM cleanup、step timeout 与报告目录不相互破坏。

### 修复顺序

1. 项目名由 Runner 内部生成且拒绝外部覆盖，或仅接受专用参数并校验固定本地命名空间；所有清理命令仅使用已验证的项目名。
2. 加 `--expected-sha`，在任何文件删除、Docker/Compose/数据库副作用前检查 HEAD；默认拒绝 dirty tree，若允许 patch 验收则明确标记非 commit-exact。
3. 为本地执行实现可测试的 timeout、SIGINT/SIGTERM/KeyboardInterrupt finally 清理；确保不会清理其他 run 或其他 Compose 项目。
4. 不清空全仓库 target 报告目录；将每次执行报告写入独立 run-scoped 输出，并仅归档本次执行产物。
5. 测试覆盖外部变量攻击、SHA 缺失/不匹配、三类 dirty tree、命令 timeout、中断清理、并发报告隔离及共享 Compose 资源保护。
6. 单独报告 shell steps executed、Maven suite commands executed、Surefire/Failsafe tests discovered/run、0-test suites、failed/skipped/dependency-blocked；任何必需 suite tests=0 都必须失败关闭。

本轮仅读取 main Runner、测试文件、Workflow 和 PR 评论；未执行本地命令，未修改 Backend 源码，未运行 Maven/PG IT，未触发新 Workflow。状态：`LOCAL_RUN_COMMENT_UNVERIFIED / FULL_UNIT_AND_IT_ZERO_REPORTED / COMPOSE_OVERRIDE_GAP_CONFIRMED / SHA_DIRTY_TREE_GAP_CONFIRMED / INTERRUPT_CLEANUP_GAP_CONFIRMED / TIMEOUT_GAP_CONFIRMED / REPORT_DELETION_SCOPE_GAP_CONFIRMED / LOCAL_NOT_RUN_THIS_SESSION`。PEP OFF；不执行 Backfill；不启用 Outbox Worker；不部署；不回滚 main。


## 39. 2026-12-25 PR 合并状态与 main Hosted 验收再核对

### 分支与 PR 状态（本轮重新读取）

- Backend `refs/heads/main` 当前仍指向 `bd2697e24860e1682b166746e64b338ec3879c23`，与上一轮记录一致。
- PR #2582 的独立元数据接口返回 `state=closed`、`merged=true`、`merged_at=2026-12-24T19:36:42Z`、merge commit `3a8beb7bd8270efaf3f4e36fe91199efa54f923d`。其 PR body 仍包含“本 PR 保持 Draft”“未完成验收前不合并”以及旧的 Open/Draft 状态叙述；这些描述与元数据事实不一致，不能继续以 PR body 当作当前状态。
- 当前用户 PR 查询返回 `open_prs=[]`。这表示本次查询未发现开放 PR，不代表所有代码已完成验收。
- 本轮 main SHA 未变化，故没有可据以宣称 Runner 缺口已修复的新提交。

### main Hosted Run 最新复核

- Run `51654169810`（backend-ci #15651，head `bd2697e...`）仍为 `queued`，`conclusion=null`。
- Jobs API 返回：
  - Architecture and authorization source guards：`completed/failure`，Job ID `159667290922`。
  - Linux Java 25 compile and architecture checks：`queued`。
  - Unit tests：`queued`。
  - PostgreSQL integration tests：`queued`。
  - Alert adapter security smoke：`queued`。
- 五个 Job 的 steps 字段均为空/不可见。当前没有任何必需 Job 的通过证据。
- 尝试从 GitHub connector 直接读取 check-run/annotations/check-suite 详情时，connector 返回 `400 URL is not an allowed public GitHub repository or search endpoint`；本轮没有取得 annotation 正文，不对 Guard failure 根因作推断。

### 本轮执行边界与决策

- 重新读取了 main ref、PR 元数据、用户开放 PR 列表、main Run 和 Jobs；未触发 rerun，也未创建新 Workflow Run。
- 未修改 Backend 源码，未运行本地测试；本轮无可执行 checkout，因此仍不能实施前述本地 Runner 安全修复。
- PR #2582 已合并的事实与原验收门槛不一致，登记为流程偏差；不自动 revert，不对 main 做历史改写。
- 继续保持 PEP OFF；不执行 Backfill；不启用 Outbox Worker；不部署。

状态：`PR_2582_MERGED_CONFIRMED / PR_BODY_STATUS_STALE / NO_OPEN_PR_FOUND / MAIN_SHA_UNCHANGED / HOSTED_GUARD_FAILURE_ROOT_CAUSE_NOT_VERIFIED / FOUR_REQUIRED_JOBS_QUEUED / LOCAL_NOT_RUN`。


## 40. 2026-12-25 邮箱管理查询字段投影与授权快照边界复核

基线：Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本轮沿用第 27–35 节邮箱链路审查，新增核对 Controller、响应 DTO 与现有 HTTP 测试的连接边界。

### 已确认实现

1. `UserController.getByEmail` 路由为 `GET /system/user/email/{email}`，方法注解是 `@PreAuthorize("hasAuthority('system:user:list')")`。接口说明承诺响应按当前调用方字段权限白名单过滤。
2. Controller 使用 `Mono.zip(adminService.findUserByEmailForManagement(email), adminService.currentUserFieldPermissions())`，之后通过 `UserManagementLookupResponse.from(user, Set<String>)` 生成响应。
3. `AdminServiceImpl.findUserByEmailForManagement` 自身是 `readOnly=true, REPEATABLE_READ`，先调用 `executeUserDirectoryWithPep(READ_ACTION, ...)`，再调用 `userService.getByEmail(email.trim(), tenantId)`，之后校验 Membership、目标访问范围和用户目录 SQL 可见性。
4. `executeUserDirectoryWithPep` 在 `userDirectoryPepEnabled=false` 时走旧授权快照路径；字段权限 `currentUserFieldPermissions()` 是 Controller 另行订阅的服务调用，不是 `findUserByEmailForManagement` 返回的同一查询快照对象。
5. `UserManagementLookupResponse` 的 Set 字段投影重载中，`id` 始终直接输出，不经过 `allowedFields` 判断；username、nickname、platformAdmin、email、phone、address、age、securityQuestion、lastLoginTime、status 才逐字段检查 token。DTO 另有 `NewRbacTrustedUserDirectoryFieldProjection` 重载，但当前 Controller 调用的是 `Set<String>` 重载。
6. `UserManagementLookupResponse.from(user, Set)` 是 public 静态入口，接受任意 Set；当前 Controller 传入的是服务端 `currentUserFieldPermissions()` 结果，未见客户端直接传入，但该重载本身不携带资源、动作、data-scope 或 revision 证明。
7. 现有 `UserControllerMembershipHttpSecurityTest` 覆盖 membership-candidates 和 membership mutation；没有覆盖 `/email/{email}`。`UserControllerMembershipAuthorizationMetadataTest` 也不覆盖邮箱方法。当前可见 HTTP 测试没有验证邮箱端点匿名/权限矩阵、响应 JSON 字段投影、ID 暴露契约或字段权限与查询授权快照一致性。

### 风险与结论边界

- **字段授权快照不共用：** 邮箱目标查询的事务性授权/数据范围验证与 Controller 单独读取字段权限不是同一显式快照契约。即使两者都来自服务端，权限在两个读取之间变化时，不能证明字段投影与目标读取处于同一授权版本。当前源码不足以证明已发生越权，登记为 `AUTHORIZATION_SNAPSHOT_ALIGNMENT_NOT_ESTABLISHED`。
- **ID 固定输出：** DTO 注释称仅投影白名单字段，但 `id` 无条件返回。若产品契约有意将 ID 作为不可隐藏的资源标识，应在 API 契约中明确并在安全测试中断言；若 ID 也属于字段授权，则当前实现与文档承诺不一致。现有测试未明确此语义，登记为 `ID_FIELD_POLICY_UNSPECIFIED`，不直接定性为 ID 泄露漏洞。
- **可信投影重载未接入：** DTO 已提供绑定 `USER_DIRECTORY/READ/dataScopeRequired` 的 trusted projection 重载，但当前 HTTP 路径仍使用普通 Set 重载。这说明更强的类型化投影边界尚未贯通 Controller。PEP 运行时仍保持 OFF，不应为修复此问题而打开 PEP。
- **重复邮箱歧义仍是独立问题：** 本轮没有发现生产调用链改用 `locateUniqueTargetUserIdByEmail` 的证据；此前 `UserService.getByEmail` + `LIMIT 1` 风险仍按第 27–35 节处理，不在此重复扩大结论。

### 建议修复顺序

1. 明确 `id` 是否属于始终返回的基础标识；同步 API 文档、DTO 设计和字段权限测试。
2. 将用户目标读取、目标授权和字段投影整合为一个服务端不可变授权结果/快照，在同一响应式事务边界内读取；不要 Controller 以 `Mono.zip` 独立读取第二份权限。
3. Controller 只接受服务端可信投影对象，移除或收窄可传任意 Set 的公共投影入口；当前 PEP OFF 时使用明确标记的 legacy projection adapter，不激活 PEP。
4. 新增真实 WebTestClient 邮箱端点测试：匿名、仅 list、角色组合、字段权限为空/有限/独立 `*`/畸形通配符、ID 契约、敏感字段缺省、查询目标无权访问、字段权限并发变化。
5. 将重复邮箱 0/1/多条与事务/锁冲突按第 27–35 节既定顺序单独修复，不要把类型化投影改造当作重复邮箱问题的替代方案。

本轮只读 main 源码、DTO、Controller 和两个既有测试文件；未修改 Backend 源码，未执行本地测试、Maven 或 PostgreSQL IT，未触发 Workflow rerun。状态：`EMAIL_ROUTE_AUTHORITY_CONFIRMED / FIELD_PERMISSION_READ_SEPARATE_FROM_TARGET_QUERY / ID_ALWAYS_PROJECTED / TRUSTED_PROJECTION_OVERLOAD_NOT_WIRED / EMAIL_HTTP_TEST_COVERAGE_NOT_FOUND / LOCAL_NOT_RUN / PEP_OFF`。


## 41. 2026-12-25 邮箱响应主键语义与可信投影测试覆盖复核

基线：Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本轮针对第 40 节的 ID 字段和 trusted projection 进一步查找同类契约与测试。

### 新增确认

1. `UserListFieldPermissionPolicy` 的类级契约明确说明：用户列表/CSV 导出保留主键用于稳定分页和管理操作，其他可展示字段受角色字段白名单控制。这为邮箱响应 DTO 始终返回 `id` 提供了既有设计先例。因此目前更准确的判断不是“已确认 ID 泄露”，而是邮箱 DTO 应明确继承相同的基础标识例外，并对 ID 的目标引用用途做 API 契约说明。仍需确认邮箱端点不将该 ID 作为绕过目标授权的后续访问凭证。
2. `UserManagementLookupResponse` 只找到生产 DTO 文件；按递归 main tree 未找到对应专门测试类，也未找到测试引用 `UserManagementLookupResponse.from` 的源码路径。当前没有 DTO 单元测试证据覆盖 `id` 固定返回、空字段权限、有限字段、独立通配符、混合通配符 fail-closed、trusted projection 绑定拒绝。
3. `NewRbacTrustedUserDirectoryFieldProjection` 自身测试较完整，覆盖显式字段资源映射、未知资源拒绝、父级有限范围、有限 DENY 排除、批量快照/计划对象绑定、空字段授权、PBAC/ABAC 非 CLEAR 拒绝和错误父级快照拒绝。这证明可信投影构造器有单元测试，不代表邮箱 Controller 已接入或端到端执行该投影。
4. 邮箱路由当前只有 `@PreAuthorize("hasAuthority('system:user:list')")`。这属于接口入口 authority；目标 Membership、数据范围与目标用户可见性在 AdminService 另行检查。当前源码证据不足以单凭缺少 Controller 角色表达式断定授权绕过，但应将 endpoint authority、角色/租户主体限制和服务层目标授权矩阵放进同一 HTTP 测试。
5. 邮箱 DTO 的两个 `from` 重载均无专属 DTO 测试；Controller 的 `Mono.zip` 仍分别订阅目标查询与字段权限查询。第 40 节关于字段权限与目标查询未建立同一显式快照的判断仍成立。

### 修复要求细化

- 将 `id` 明确列为基础响应标识（若产品确认沿用用户列表契约），并在 DTO Javadoc/OpenAPI 与 WebTestClient 中明确其固定返回语义；其他敏感/可展示字段继续默认隐藏。
- 为 DTO 增加单元测试，覆盖 Set 投影和 trusted projection 两个入口，特别是空集合、字段 token、独立 `*`、混合 `*`、不匹配的 USER_DIRECTORY/READ/dataScopeRequired 证明。
- 邮箱 HTTP 测试需通过真实 Controller 与服务 mock/测试适配器验证：缺失 `system:user:list` 拒绝、授权入口可达、目标用户无 Membership/超出数据范围拒绝、允许字段只投影白名单、ID 按基础标识契约返回。
- 最终实现应由 AdminService 返回包含用户和同一服务端授权快照的不可变查询结果，或提供专门的受信任响应工厂；不要用 `Mono.zip` 并行拼接两个独立读取的权限结果。
- trusted New RBAC projection 当前不能作为 PEP OFF 期间的伪造替代物。需为当前旧授权兼容路径定义显式、可审计的 legacy projection result；PEP 仍保持 OFF，待完整业务验收后另行启用。

本轮只读审查 DTO、trusted projection、同类列表字段策略及递归测试文件树；未修改 Backend 源码，未运行测试、Maven 或 PostgreSQL IT。状态：`ID_BASELINE_EXCEPTION_CONFIRMED / EMAIL_DTO_TEST_CLASS_NOT_FOUND_IN_MAIN_TREE / TRUSTED_PROJECTION_UNIT_TESTS_EXIST / EMAIL_CONTROLLER_TRUSTED_PROJECTION_NOT_WIRED / AUTHORITY_PLUS_SERVICE_TARGET_CHECKS / LOCAL_NOT_RUN / PEP_OFF`。


## 42. 2026-12-25 邮箱路径参数进入访问日志的隐私泄露面复核

基线：Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本轮从邮箱查询 DTO/授权边界转查实际访问日志采集、持久化、查询和测试覆盖。

### 已确认的数据流

1. `UserController.getByEmail` 路由为 `GET /system/user/email/{email}`，邮箱值位于 URL path segment。
2. `AccessLogWebFilter.filter` 直接读取 `exchange.getRequest().getPath().value()`；请求结束时将 `exchange.getRequest().getURI().getRawPath()` 作为 `requestUri` 写入 `AccessLogRecorder.AccessLogEvent`。`title(uri, method)` 仅将纯数字路径段替换为 `/{id}`，不会脱敏邮箱、手机号或其他字符串路径参数。
3. 同一过滤器还将 `exchange.getRequest().getURI().getRawQuery()` 作为 `requestData` 记录；没有看到 query 参数白名单或敏感参数屏蔽。
4. `AccessLogRecorder.insert` 将 `requestUri` 写入 `onevue_access_log.request_uri`，将 `requestData` 写入 `request_data`，并异步持久化；因此这不是仅存在于内存日志的理论风险。
5. `AccessLogQueryDataAdapter.detail` 将 `request_uri` 和 `request_data` 原样映射到 `AccessLogDtos.AccessLogDetail`；访问日志详情接口因此可读取持久化的原始路径和 query 内容。其分页结果也原样返回 `request_uri`。分页 CSV 当前导出 URI 字段。
6. `GlobalExceptionHandler` 对标准状态异常和业务异常记录 `exchange.getRequest().getPath().value()`；兜底异常也记录 path。邮箱路径段可能进入应用日志。Gateway `TraceFilter` 多处 debug/warn/error 日志同样输出请求 path。当前不能假设仅修复数据库访问日志过滤器就能消除所有路径日志暴露。
7. Backend main Git Tree 中未发现 `AccessLogWebFilter` 或 `AccessLogRecorder` 对应测试文件。已有 `AccessLogServiceTest` 仅覆盖租户上下文、分页边界和 CSV 上限；`AccessLogControllerAuthzTest` 仅覆盖访问日志查询权限，均未覆盖敏感 URL 参数脱敏、query 参数脱敏、日志存储字段和详情响应。

### 风险边界

- 对 `GET /system/user/email/{email}`，若邮箱以 path segment 传入，当前 AccessLogWebFilter 会把 raw path 持久化；这一点由直接源码数据流确认。
- 若邮箱含 URL 编码字符，rawPath 会保留 URL 编码形式，但仍可识别/解码为邮箱标识；编码不是脱敏措施。
- 原始 query 同样完整记录，可能包含 token-like、个人资料或其他敏感参数。当前源码未做 allowlist/redaction。
- 访问日志详情 API 可返回 requestData 和 requestUri，扩大了持久化数据的可访问面；本轮未穷举该 Controller 的每个字段级授权规则，因此不宣称任意普通用户可读取这些数据。
- 这是日志最小化/个人信息暴露风险；没有证据表明日志已经被未授权主体访问，不将其定性为已发生的数据外泄。

### 修复顺序

1. 建立统一 URI 日志规范：敏感路由 path segment 必须按 route template 记录（例如 `/system/user/email/{email}`），而不是原始路径；不能依赖纯数字 ID 替换。
2. `requestData` 不得默认记录完整 raw query。优先记录空值或经过 allowlist 的非敏感参数；token、email、phone、password、code、ticket、secret 等敏感值必须 fail-closed 脱敏。最好从结构化 route metadata 获取参数敏感性，不用脆弱的字符串正则作为唯一边界。
3. Gateway `TraceFilter` 与 `GlobalExceptionHandler` 的 path 日志统一使用安全 route template/脱敏 URI；异常日志不得把未经清理的 path 或 query 拼进消息。
4. 对历史访问日志的处理需要独立评估：确定保留期限、查询/导出权限、是否需要按策略清理已持久化的敏感路径数据；本轮不执行删除或数据迁移。
5. 增加 WebFilter 单元测试：邮箱 path segment、手机号 path segment、URL 编码值、敏感 query、普通允许 query、匿名/已认证请求；验证事件对象不包含原始敏感值。增加 Recorder/数据库集成测试，验证最终存储值和详情 API 输出均已脱敏。
6. 补充 Gateway TraceFilter、GlobalExceptionHandler 的日志捕获测试，确保 path/query 不包含原始敏感参数。

本轮只读审查 AccessLogWebFilter、AccessLogRecorder、AccessLogService、AccessLogQueryDataAdapter、AccessLog DTO、Gateway TraceFilter、GlobalExceptionHandler 及相关测试文件树；未修改 Backend 源码，未运行测试、Maven 或 PostgreSQL IT。状态：`EMAIL_PATH_RAW_URI_PERSISTED_IN_ACCESS_LOG / RAW_QUERY_PERSISTED_AS_REQUEST_DATA / ACCESS_LOG_DETAIL_RETURNS_RAW_FIELDS / GATEWAY_AND_EXCEPTION_PATH_LOGGING_PRESENT / FILTER_REDACTION_TESTS_NOT_FOUND / LOCAL_NOT_RUN / PEP_OFF`。


## 43. 2026-12-25 访问日志敏感字段读取权限范围补充

承接第 42 节，补查 `AccessLogController`，收紧关于日志读取面的结论：

1. 访问日志详情 `GET /system/audit/access/{id}`、分页 `GET /system/audit/access/page`、CSV 导出 `GET /system/audit/access/export` 均显式要求 `system:audit:list`。
2. `AccessLogService.detail/page/exportCsv` 均从可信 `TenantContext.requireTenantId()` 获取租户；Data Adapter 的详情 SQL 也限定 `l.tenant_id = :tenantId`。因此本轮没有证据表明任意登录用户可读取这些日志，读取面受到审计权限与租户边界约束。
3. 但持有 `system:audit:list` 的授权主体可通过详情读取原始 `request_uri` 与 `request_data`，并可通过分页/CSV 查看原始 URI。敏感数据已被持久化这一点不因读取接口有权限保护而消失；权限控制是访问限制，不是日志最小化或脱敏。
4. 现有 `AccessLogControllerAuthzTest` 验证无权限拒绝、有权限委托；未验证详情响应的敏感值脱敏，也未验证具有审计权限时不能读出邮箱路径段。修复仍应同时覆盖存储端脱敏和受权读取端测试。

状态修正：`ACCESS_LOG_READ_REQUIRES_SYSTEM_AUDIT_LIST / TENANT_SCOPED_READ_CONFIRMED / RAW_SENSITIVE_VALUES_STILL_STORED_AND_VISIBLE_TO_AUDIT_READERS / UNAUTHORIZED_READ_NOT_ESTABLISHED`。本轮未修改 Backend 源码、未运行测试，PEP OFF。


## 44. 2026-12-25 敏感 URI 脱敏与网关签名路径职责分离

基线仍为 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。

### 本轮源码复核补充

1. `AccessLogWebFilter` 仅在 `SecurityUtils.getUser()` 得到已认证用户且其 tenantId 可解析时记录事件；邮箱管理查询受此采集路径覆盖。`skip()` 只跳过 `/actuator`、`/system/audit/access` 和 `/favicon`，没有排除 `/system/user/email/{email}`。
2. 同一个原始 URI 同时进入 `AccessLogEvent.logTitle` 和 `AccessLogEvent.requestUri`：`title()` 仅替换纯数字路径段，并截断 title 长度；`requestUri` 没有同样的脱敏或截断。因而仅修复 `requestUri` 而遗漏 `logTitle` 仍会在日志列表/CSV 暴露邮箱路径。
3. `requestData` 直接取 `getRawQuery()`，无 query 时可能为 null，Recorder 最终将 null 归一为空字符串；有 query 时原样绑定 `request_data`。
4. `AccessLogRecorder` 以异步队列批量写库，INSERT 同时持久化 `log_title`、`request_uri`、`request_data`。这确认了采集、队列、持久化三段连续数据流。
5. Gateway `TraceFilter` 使用原始 path 填充 `RequestContext.path` 并参与 `SignUtil.sign`，同时多处把同一个 path 写入 debug/warn/error 日志。修复时不能把用于签名的原始路径改成 route template，否则会造成上下游签名材料不一致；必须将“协议签名路径”和“仅用于日志的脱敏路径”分离，签名仍使用原始 path，日志只输出模板或安全分类。
6. `GlobalExceptionHandler` 在状态异常、业务异常和兜底异常日志中均记录 `exchange.getRequest().getPath().value()`。即使 AccessLogWebFilter 完成脱敏，异常路径日志仍可能保留邮箱。
7. 当前 main tree 未发现 `AccessLogWebFilter` 专属测试；GitHub code search 对若干搜索式无命中，不能据此证明整个仓库无其他日志调用。准确状态是：已读取的 Filter/Recorder/Gateway TraceFilter/GlobalExceptionHandler 中存在上述明确调用；全仓库日志 sink 穷举仍待本地 ripgrep/AST 检查。

### 修复实现边界

- 在 WebFlux request exchange 中引入独立的安全日志 URI/route-template 解析器；它只生成日志值，不改写 request、route、签名或下游 header。
- `logTitle` 与 `requestUri` 必须共用同一个已脱敏 URI，防止双字段漏网；title 截断只作为长度限制，不能作为隐私控制。
- `requestData` 默认不保存 raw query；如果确需保留筛选参数，只能使用 route-aware allowlist 和字段级 redaction，未知参数一律省略。
- TraceFilter 保留 `RequestContext.path` 原始值用于签名，但所有 logger 参数改用单独的 `safeLogPath`；不要把 token、authorization、完整 query 或邮箱 path 打进日志。
- GlobalExceptionHandler 仅记录 route template、安全 path class、traceId、status 和业务错误码；不要把原始 path/query 作为日志参数。
- 测试至少断言：邮箱/手机号路径参数不出现在 title、URI、query log、Gateway 日志、异常日志；URL 编码输入同样不能恢复出原始值；签名仍使用原始请求路径。

本轮未修改 Backend 源码、未运行测试或本地全仓库日志扫描；只读确认上述调用链。状态：`AUTHENTICATED_EMAIL_REQUEST_IS_LOGGED / RAW_URI_DUPLICATED_IN_TITLE_AND_REQUEST_URI / RAW_QUERY_PERSISTED / GATEWAY_SIGNATURE_REQUIRES_RAW_PATH / SAFE_LOG_PATH_MUST_BE_SEPARATE / GLOBAL_EXCEPTION_PATH_LOGGING_CONFIRMED / FULL_LOG_SINK_AUDIT_PENDING / LOCAL_NOT_RUN / PEP_OFF`。


## 45. 2026-12-25 访问日志 Schema、查询投影与现有日志测试边界补充

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。

### Schema 与查询链确认

1. `V37__access_log.sql` 定义 `onevue_access_log.request_uri VARCHAR(1000) NOT NULL`，并建立 `(tenant_id, request_uri)` 索引；`log_title VARCHAR(300)`。这意味着脱敏策略必须在写入前稳定执行，不能依赖字段长度截断；URI 查询索引目前针对原始 URI 值。
2. `V38__access_log_detail.sql` 将 `request_data` 定义为 `TEXT`，没有长度上限或字段级敏感值约束。Recorder 将 Query 原样绑定该字段（null 归一为空字符串）。
3. `AccessLogQueryDataAdapter.page` 将 `request_uri` 映射到 `AccessLogItem.requestUri`，详情 SQL 将 `request_uri`、`request_data` 映射到 `AccessLogDetail`。Controller 的 page/detail/export 均要求 `system:audit:list`；租户过滤由 Service/Adapter 执行。授权边界仍存在，但不构成保存原始敏感数据的理由。
4. Page SQL 查询 `request_uri` 并可按其筛选；因此历史数据清理或字段语义变更需要同时考虑查询筛选、索引、CSV 与 UI 展示，不可只改采集器。
5. Schema 层未见 request_uri 脱敏约束或 request_data allowlist；历史原始值的保留/清理期限未由 V37/V38 定义。本轮未执行数据库 catalog 查询，也未检查所有后续 migration 是否另有 ALTER。

### 对既有测试结论的纠正

先前章节中“未发现 GlobalExceptionHandler 或 TraceFilter 测试”的表述不准确，当前 main tree 确实存在：
- `onevue-framework/src/test/java/com/onevue/framework/exception/GlobalExceptionHandlerTest.java`：覆盖 HTTP 状态映射、允许列表及异常 reason 不反射到 HTTP 响应；未捕获日志输出，也未断言邮箱/手机号 path 不进入日志。
- `onevue-gateway/src/test/java/com/onevue/gateway/filter/TraceFilterTest.java`：覆盖 BFF Authorization 注入、避免重复 Authorization、签名使用转发 Authorization；未验证带敏感路径参数时日志脱敏，也未断言签名仍使用包含真实 path 参数的原始路径。
- 当前 tree 未发现 `AccessLogWebFilter` 专属测试路径。该结论仅指未发现专属测试文件，不代表没有间接测试。

因此应准确表述为：Gateway 与异常处理器已有功能测试，但缺少本次隐私安全属性的日志捕获断言；AccessLogWebFilter 缺少专属测试证据。不能将“存在测试”误写为“脱敏安全已验证”。

### 下一步修复与验证增量

- `AccessLogWebFilter` 增加专属测试：邮箱/手机号/编码路径参数在 `logTitle`、`requestUri` 均不可见；raw query 不写入或只保留明确 allowlist。
- Gateway TraceFilter 测试捕获日志输出，确认敏感参数不出现在日志，同时在 chain 中验证签名上下文的 path 仍是原始 path（包括 path variable）。
- GlobalExceptionHandler 测试捕获三类异常日志，确认日志只含安全 route template/traceId/status/code，不含原始 path/query；同时保留现有 HTTP 响应断言。
- 评估 `request_uri` 索引与查询语义：优先存 route template；若必须支持路径实例查询，需改成受控、脱敏后的结构化字段，不能重新存原始 PII。
- 历史记录修复应先定义 retention、合法目的和审计审批；未获明确策略前不做历史数据删除/批量改写。

状态：`ACCESS_URI_VARCHAR_1000_INDEXED / ACCESS_LOG_TITLE_VARCHAR_300 / REQUEST_DATA_TEXT_UNBOUNDED / PAGE_AND_DETAIL_RETURN_STORED_URI / GLOBAL_EXCEPTION_TEST_EXISTS_NO_LOG_ASSERTIONS / TRACE_FILTER_TEST_EXISTS_NO_PATH_LOG_ASSERTIONS / ACCESS_LOG_FILTER_TEST_NOT_FOUND / POSTGRES_CATALOG_NOT_RUN / LOCAL_NOT_RUN / PEP_OFF`。


## 46. 2026-12-25 Backend main CI 排队阻塞与 Guard 失败证据链复核

复核对象：Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`，Workflow Run `51654169810`（run number 15651，event `push`，created `2026-12-24T19:36:43Z`）。

### 当前执行状态

1. main ref 仍指向 `bd2697e24860e1682b166746e64b338ec3879c23`，本轮未发现更新提交；当前没有 open PR。
2. Run `51654169810` 仍为 `queued`，`conclusion=null`。Run jobs API 显示：Architecture Guard `159667290922` 已 `completed/failure`；Java 25 compile `159667290493`、Unit `159667290766`、PostgreSQL integration `159667290917`、Alert smoke `159667290951` 均 `queued`。
3. 三个编译/单测/集成 Job 与 Alert smoke 的 labels 均为 `[self-hosted, macOS, ARM64, onevue-mac]`，`runner_id=0`、`runner_name=""`、`steps=[]`。这证明它们尚未被 Runner 接手；不能据此断言 Runner 已离线/已删除。Runner 管理端点不在当前 GitHub 连接允许读取范围内，无法核实 Runner online/busy 状态。
4. 同一 main push 的三个前序 Workflow Runs（`51643392105`、`51636082378` 等）也显示 queued；当前 run 从 `2026-12-24T19:36:43Z` 起长期未进入执行。此现象强烈指向 self-hosted 匹配 Runner 可用性/调度问题，但具体根因待 Runner 管理面证据。
5. GitHub Actions workflow `backend-ci`（ID `395070842`）状态为 `active`，故不是 Workflow 被禁用。
6. Guard Check Run `159667290922` 的 check metadata 显示 1 条 annotation，但 `output.summary/text` 为空。读取该 Check Run annotations 子资源被当前连接策略拒绝；下载 Job 日志返回 Azure `BlobNotFound`；Run artifacts API 返回 `total_count=0`。因此仍无法获得失败步骤、错误文本或退出码，不能猜测 Guard 根因。

### Workflow 源码诊断链缺陷再确认

当前 `.github/workflows/backend-ci.yml` 的 `architecture-guards` Job：
- 第一个步骤将 discovery JSON 保存为 `workflow-job-discovery.json`，并把发现器 unittest 写入 `workflow-discovery-tests.log`；
- 第二个 PostgreSQL Maven module audit unittest 步骤没有 tee 独立日志；
- `Preserve architecture guard diagnostics` artifact 路径未包含 `workflow-job-discovery.json`、`workflow-discovery-tests.log` 或 PostgreSQL module audit 测试日志；
- summary 循环也未列出这三个文件。

这与 Guard 失败证据不可用相吻合，但不能证明这三个步骤中的某个导致失败。此前章节已指出相同缺口，本节仅记录其在当前 main/run 上仍然存在，并补充 run/runner/annotation/artifact 的现状。

### 下一步可执行处理

1. 需要在仓库 Runner 管理界面/管理 API 检查 `onevue-mac` 标签 Runner 的 online、busy、last-seen、组权限与并发容量；此信息当前连接无法读取。修复 Runner 调度后，等待现有 queued jobs 被接手，不应以不断新建 Workflow run 代替。
2. 需要从 GitHub Actions UI 下载 Guard Job 日志或查看 annotation，定位真实失败步骤后才修复；不根据 7 秒完成时间猜测失败原因。
3. 在 Workflow 诊断步骤修复中，必须让 discovery JSON、discovery unittest、PostgreSQL module audit unittest 独立落日志、纳入 artifact 与 summary，并保证首个步骤失败时后续诊断仍可执行。
4. 当前无本地 checkout，不能运行本地脚本或测试；本轮不改 Backend workflow/source，不重跑失败 Job，不创建新 Run，不更改 Runner 配置。

状态：`MAIN_SHA_UNCHANGED / NO_OPEN_PR / GUARD_FAILURE_ANNOTATION_PRESENT_BUT_UNREADABLE / JOB_LOG_BLOB_NOT_FOUND / RUN_ARTIFACTS_ZERO / FOUR_SELF_HOSTED_JOBS_QUEUED_WITH_RUNNER_ID_ZERO / RUNNER_ONLINE_STATE_UNVERIFIED / WORKFLOW_ACTIVE / DIAGNOSTIC_LOG_OMISSIONS_CONFIRMED / LOCAL_NOT_RUN / PEP_OFF`。


## 47. 2026-12-25 PostgreSQL suite coverage 门禁历史失败根因与当前 main 复核

本节基于可下载的 GitHub Actions 原始 Job 日志，而非仅依赖 Job conclusion。历史 Run：`51617592533`，SHA `ecc81dffbde05abb00fd88a4ac4cfabbd9b28d5a`，Job `159545117636`（PostgreSQL integration tests）。

### 历史失败根因（已由原始日志确认）

1. `PostgreSQL suite coverage gate regression tests`：8 tests，全部通过。
2. `Verify PostgreSQL suite coverage`：退出码 1，`SUITE_COVERAGE=GAP`。
3. 当时发现 120 个 PostgreSQL 测试类，Workflow 显式声明 152 个类；有 4 个 PG 测试没有纳入 CI：`MembershipPersistenceRecordPostgresIT`、`NewRbacSubjectRevisionBackfillRunLedgerPostgresIT`、`R2dbcMembershipRepositoryAdapterPostgresIT`、`UserDataScopeStateMembershipTriggerPostgresIT`。
4. `NewRbacSubjectRevisionBackfillRunLedgerPostgresIT` 涉及主体 revision Backfill；按当前项目约束，不得自动执行 Backfill。它应保留为明确排除项，而不是为了 coverage PASS 把它加入 CI。
5. 其余三个缺失类属于普通 PostgreSQL IT，应纳入常规集成测试执行清单，不能排除。
6. 覆盖门禁失败后，PostgreSQL 依赖启动、迁移和业务 IT 均未开始，后续步骤全部 skipped。因此不能将此 Run 计为任何 PostgreSQL IT 通过。
7. 同一次 Job 的 artifact 上传因 GitHub Actions storage quota exceeded 而失败；但本次成功取得 Job 原始日志，因此历史失败原因可核实。上传配额失败是独立的诊断归档问题，不是 coverage gate 的退出码根因。

### 当前 main 的静态复核

当前 Backend main：`bd2697e24860e1682b166746e64b338ec3879c23`。

1. 当前 `check_postgres_suite_coverage.py` 已显式将 `NewRbacSubjectRevisionBackfillRunLedgerPostgresIT` 登记在 `POSTGRES_TEST_EXCLUSIONS`，并校验排除项必须仍对应实际 PG 测试且不能同时被 Workflow 选择。这符合禁止 Backfill 的约束。
2. 当前 Workflow 对普通 PG IT 的显式选择，经当前 main 完整递归 Git tree（`truncated=false`）与选择器静态解析交叉核对：发现 126 个符合脚本命名规则的 PG 测试类；未发现除 Backfill 明确排除项以外的漏选类；未发现 Workflow 选择了不存在的 Java 测试类。
3. 上述是基于当前 Git tree 文件名与 Workflow selector 的静态核对，不是本地执行 `check_postgres_suite_coverage.py --strict`，也不是当前 SHA 的 Hosted Job 通过证据。当前 Run `51654169810` 的 PostgreSQL Job 仍 queued。
4. 当前 main 对历史 coverage 缺口已有源码层修复迹象，但必须等待当前 SHA 上该门禁真实执行通过，才可关闭验收项。

### Runner 排队时间线补充

1. Run `51617592533` 的 macOS Runner `onevue-mac-webflux-2`（runner ID 22，group `Default`）于 `2026-12-24T16:03:45Z` 至 `16:16:35Z` 期间成功执行 Alert、Unit、Java 25 compile Jobs。
2. 后续 Run `51636082378`（17:38:03Z）、`51643392105`（18:25:00Z）与当前 Run `51654169810`（19:36:43Z）的 macOS Jobs 均 queued，runner_id=0、runner_name 为空。
3. 由此可确认 Runner 曾正常工作，且后续多批任务没有再获得 Runner 分配。不能仅据此断言 Runner 离线；在线/忙碌/服务进程/组权限仍需 Runner 管理面检查。

### 下一步

- 保持 Backfill 测试排除，不打开 Backfill。
- 当前 main 必须在真实 Hosted PostgreSQL Job 中重新执行 coverage gate；确认三个普通缺失类已由实际 Maven suite 执行并有 XML/test count 证据。
- 修复 GitHub Actions artifact storage quota（清理/降低历史 artifact 占用或调整保留策略）属于独立运维事项，不能以 `continue-on-error` 掩盖关键测试证据缺失。
- 当前 Guard `159667290922` 日志仍返回 Azure `BlobNotFound`，不能用历史 PG coverage 根因解释当前 Guard failure。

状态：`HISTORICAL_PG_COVERAGE_FAILURE_ROOT_CAUSE_CONFIRMED / 3_NON_BACKFILL_PG_SUITES_MISSING_AT_OLD_SHA / BACKFILL_TEST_REMAINS_EXCLUDED_BY_POLICY / CURRENT_MAIN_STATIC_COVERAGE_HAS_NO_UNEXCLUDED_MISSING_CLASS / CURRENT_SHA_PG_GATE_NOT_RUN / PRIOR_RUNNER_ID_22_CONFIRMED_ACTIVE_AT_16_03Z_TO_16_16Z / LATER_RUNNER_ASSIGNMENT_ABSENT / CURRENT_RUNNER_ONLINE_STATE_UNVERIFIED / CURRENT_GUARD_ROOT_CAUSE_UNVERIFIED / LOCAL_NOT_RUN / PEP_OFF`。


## 48. 2026-12-25 访问日志 CSV 公式注入边界与客户端 IP 输入链复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。

### 已确认的导出实现

1. `AccessLogService.exportCsv` 使用 `queryPort.page` 查询当前租户最多 1000 条记录，再调用 `toCsv`。
2. `toCsv` 将 `clientIp` 等文本字段传入 `csvCell`。
3. `csvCell` 仅在包含逗号、双引号、LF 或 CR 时按 RFC 4180 加双引号并转义内部双引号；对以 `=`, `+`, `-`, `@` 等电子表格公式触发字符开头的内容没有前缀中和或拒绝逻辑。RFC 4180 结构转义不等同于电子表格公式注入防护。
4. 现有 `AccessLogServiceTest.exportUsesDedicatedThousandRowLimitAndDescendingSort` 只断言 CSV 表头、租户、行数上限和排序；未覆盖公式前缀、控制字符或导出字段恶意值。

### 可控输入链证据

1. `AccessLogWebFilter.clientIp` 优先读取请求头 `X-Forwarded-For`，若非空直接取逗号前第一段并 `trim()`，没有在该方法内校验 IP 字面量或验证该头来自可信代理。
2. 同一 Filter 将该值作为 `AccessLogEvent.clientIp` 传给 `AccessLogRecorder`；Recorder 将其原样写入 `onevue_access_log.client_ip`（仅 null 时替换空字符串）。
3. `AccessLogQueryDataAdapter` 的分页映射将 `client_ip` 映射到 `AccessLogDtos.AccessLogItem.clientIp`；CSV 导出随后直接写出该字段。
4. 因此，只要上游入口允许请求方控制或伪造 `X-Forwarded-For`，该值就可能携带公式前缀进入 CSV。当前静态审查未确认所有部署入口是否会覆盖/剥离该头，故可控性以代理信任边界为条件；不声称已观察到真实利用或执行。

### 风险判断与修复要求

- 已确认：CSV 输出层缺少 spreadsheet formula neutralization；客户端 IP 采集路径信任 `X-Forwarded-For` 字符串而不验证格式。
- 条件性风险：若请求方可影响该头，审计 CSV 打开时可能触发电子表格公式解释；实际影响取决于电子表格软件及其安全提示/策略。
- 修复应同时覆盖两层：
  1. 仅从可信代理链解析客户端 IP；无可信来源时使用 remote address 或显式标记未知，拒绝把任意 XFF 文本当作 IP。
  2. CSV 对所有非数值文本字段执行 spreadsheet-safe 编码：识别开头空白/控制字符后的 `=`, `+`, `-`, `@` 等公式前缀并中和；随后再做 RFC 4180 引号转义。不要把 CSV 引号转义误认为公式防护，也不要不加区分地破坏数值字段。
  3. 补 `AccessLogServiceTest` 恶意输入矩阵：公式前缀、前导空格/Tab/CR/LF、逗号/引号/换行组合、普通 IP/普通文本；并补 Filter 测试验证不可信 XFF 不被直接采信。
- 本轮只完成源码静态追踪；未修改 Backend、未运行 JUnit/PG IT，也未在真实代理部署中验证 XFF 行为。

状态：`CSV_RFC4180_ESCAPING_PRESENT / SPREADSHEET_FORMULA_NEUTRALIZATION_MISSING / XFF_STRING_DIRECTLY_TRUSTED_BY_FILTER / XFF_PROXY_TRUST_BOUNDARY_NOT_FULLY_VERIFIED / EXPORT_TESTS_LACK_FORMULA_CASES / LOCAL_NOT_RUN / PEP_OFF`。


## 49. 2026-12-25 X-Forwarded-For 可信代理配置与访问日志过滤器测试覆盖复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。

### 配置审查

1. 复核 `onevue-gateway/src/main/resources/application.yml`、`application-dev.yml`、`application-local.yml` 及 `doc/nacos/onevue-gateway-dev.yaml`、`onevue-gateway-prod.yaml`，未发现显式的 `server.forward-headers-strategy`、可信代理 CIDR 或 X-Forwarded-For allowlist 配置。
2. 这只能说明上述已检查的 Gateway 配置文件没有显式声明该策略；不能据此证明 Spring Boot/Cloud 的默认行为、外部 ingress/load balancer 配置或生产代理链没有其他处理。
3. `AccessLogWebFilter` 位于 system 服务（不是 Gateway）中，读取到达 system 的 `X-Forwarded-For` 第一段并直接记为 `clientIp`。Gateway 配置中的路由定义本身不足以证明该头由可信代理覆盖或清理。

### 测试覆盖审查

1. 当前树中可见 `AccessLogServiceTest`、`AccessLogControllerAuthzTest`、`AccessLogQueryDataAdapterPostgresIT`；未发现 `AccessLogWebFilter` 对应测试类。
2. `AccessLogServiceTest` 仅覆盖分页租户上下文、分页边界、导出行数与排序，没有覆盖公式前缀中和、CSV 引号/控制字符组合，也没有覆盖 `X-Forwarded-For` 的可信代理校验。
3. 因而现有测试不足以防止 CSV spreadsheet formula injection，也不足以锁定 Filter 对伪造转发头的行为。

### 当前结论与实施门槛

- `XFF_TRUST_POLICY_NOT_EXPLICIT_IN_CHECKED_GATEWAY_CONFIGS`：配置层尚未找到显式可信代理策略；不推断实际代理拓扑。
- `ACCESS_LOG_FILTER_TEST_NOT_FOUND_IN_CURRENT_TREE`：没有发现专门的 Filter 测试类。
- 建议后续将代理信任边界作为部署契约明确化，并用实际代理链集成测试验证；不能简单把任意 XFF 头视为真实来源。
- CSV 防护应在服务端输出层统一实现，并以字段语义区分数值/文本；对文本先处理中和公式触发前缀，再进行 RFC 4180 转义。
- 本轮仅完成静态源码/配置/测试树检查；未修改 Backend，未运行测试，未访问实际 Nginx/Ingress/负载均衡器配置。

状态：`GATEWAY_FORWARD_HEADER_TRUST_CONFIG_NOT_FOUND_IN_CHECKED_FILES / EXTERNAL_PROXY_CHAIN_NOT_VERIFIED / ACCESS_LOG_FILTER_TEST_NOT_FOUND / CSV_FORMULA_TEST_COVERAGE_MISSING / LOCAL_NOT_RUN / PEP_OFF`。



## 50. 2026-12-25 统一 RBAC 授权快照与旧式独立写入口并存审查

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节仅审查源码与调用链，不表示 PEP 已启用；当前开发约束仍为 PEP OFF。

### 已确认的统一授权入口

1. `AdminController.saveRoleAuthorization` 暴露 `PUT /system/authorization/roles/{id}/resource-tree`，描述为统一授权资源树编辑器的一次性提交，包含 `expectedRevision`、`menuIds`、`permissionCodes`、`officeCodes` 和可选的 `dataPolicyBindings`。
2. `AdminServiceImpl.saveRoleAuthorization` 调用 `RoleService.assignAuthorizationSnapshot`；实现先取得菜单树 advisory lock，再锁定角色、验证 revision 和完整目标集合，在同一事务内替换关系、最多递增一次 revision，并写撤权 Outbox。
3. `RoleServiceImpl.assignAuthorizationSnapshot` 对菜单、权限码、机构编码先做完整预校验，再执行关系替换；DELETE 行数必须等于先前读取数量，INSERT 必须恰好影响一行，否则返回错误使事务回滚。
4. 统一入口对角色菜单、按钮权限和自定义机构关系有明确的租户可见性验证；机构编码通过 `findExistingOfficeCodesInTenant` 按当前 tenant、有效状态和行锁校验。

### 仍然公开且实际连通的独立写入口

1. `AdminController` 仍保留：
   - `PUT /system/role/{id}/menus` → `AdminServiceImpl.assignRoleMenus` → `RoleService.assignMenus`；
   - `PUT /system/role/{id}/permissions` → `AdminServiceImpl.assignRolePermissions` → `RoleService.assignPermissionsAndReportChange`；
   - `PUT /system/role/{id}/depts` → `AdminServiceImpl.assignRoleDepts` → `RoleService.assignDataDepts`；
   - `PUT /system/role/{id}/data-scope` → `AdminServiceImpl.updateRoleDataScope` → `RoleService.updateDataScope`。
2. Controller 文档仍指向管理端 `RolePage.tsx` 的 `handleAssignMenus`、`handleAssignPermissions`、`handleAssignDepts` 和独立数据范围弹窗；这不是仅残留未使用的 Java 方法，而是仍被 Controller/API 合同公开的写入路径。
3. `RoleServiceImpl` 注释明确说明统一快照写入口之外，旧三个独立接口继续使用原有实现与合同。
4. 独立菜单和权限接口各自取得菜单树锁、锁角色、校验 expectedRevision 并原子替换各自集合；独立机构接口锁角色并校验租户机构，但只替换 `onevue_role_dept`；独立 data-scope 接口只更新 `data_scope/biz_scope`。这些路径各自具有局部事务和 revision 防护，但它们不会把菜单、按钮权限、机构范围、数据策略绑定作为同一个完整授权快照提交。

### 架构缺口与风险边界

- 已确认的架构缺口：统一授权快照入口与旧式独立写 API 并存，管理端还存在独立的旧 handler 合同。因而“角色授权资源树的一次性完整快照”不是唯一写入边界；调用方仍可分步改变同一角色的菜单/按钮/机构/数据范围状态。
- 这并不直接证明存在越权漏洞：独立路径仍执行角色范围、租户、revision 和局部关系校验，且没有在本次静态审查中发现它们能跨租户写入。
- 但分步写入会留下中间授权状态，并使前端可能同时存在两套交互/刷新/冲突处理合同；也增加遗漏某一关系集合、缓存失效或绑定清理逻辑的维护风险。
- 旧式独立 `assignDataDepts` 与统一快照中的 office-code replacement 并非同一入口；独立 `updateRoleDataScope` 又单独维护 data-scope/biz-scope。需要明确它们是否作为有意保留的独立业务能力，还是统一授权编辑器应接管的同一聚合写边界，不能只靠 API 名称推断。

### 建议的收敛顺序

1. 先核对前端当前实际调用，确认统一资源树编辑器是否已覆盖全部角色授权操作；对仍在用的独立 UI 操作制定迁移/下线顺序。
2. 将角色授权写边界明确拆成两个层次：角色定义/成员指派等独立聚合操作，以及角色授权快照（菜单、按钮权限、数据范围、菜单数据策略绑定）的单一原子聚合操作。不要把用户成员关系强行塞进菜单资源树快照。
3. 在确认无调用后再移除旧 API/DTO/Service 方法；在过渡期若必须保留，明确标注兼容期限，并让它们委托同一领域应用服务/同一事务规则，避免两套独立业务实现。
4. 补 Controller/API 合同测试与前端调用测试，覆盖并发 revision 冲突、任一子集合校验失败时全部回滚、Outbox 仅对实际变化产生、统一入口与过渡入口最终状态一致。
5. 维持 PEP OFF；本节审查不触发 PEP、Backfill、Outbox Worker 或部署。

### 本轮执行边界

- 已读取当前 main 的 `RoleRepositoty`、`RoleServiceImpl`、`AdminServiceImpl`、`AdminController` 及新 RBAC 租户 Grant 管理服务/测试源码。
- 仅完成 GitHub 源码静态检查；没有本地 checkout，未修改 Backend 源码，未执行 Java/JUnit/PostgreSQL 测试，也未证明上述接口在当前部署环境中实际被调用。
- 当前 main CI Run `51654169810` 仍为 queued，Guard failure 原始日志不可读取；四个 self-hosted Job 仍排队，不能用静态审查替代 Hosted 验收。

状态：`UNIFIED_ROLE_AUTHORIZATION_SNAPSHOT_API_CONFIRMED / LEGACY_INDEPENDENT_ROLE_AUTHORIZATION_APIS_STILL_EXPOSED / FRONTEND_LEGACY_HANDLERS_REFERENCED_IN_CONTROLLER_CONTRACT / TENANT_AND_REVISION_GUARDS_PRESENT_IN_REVIEWED_PATHS / NO_DIRECT_CROSS_TENANT_WRITE_CONFIRMED / API_CONSOLIDATION_REQUIRED / PEP_OFF / LOCAL_NOT_RUN / HOSTED_CI_PENDING`。


## 51. 2026-12-25 RBAC 前端真实调用链与 dataScope 空值风险复核（修正第 50 节）

本节基于 Backend main `bd2697e24860e1682b166746e64b338ec3879c23` 与 Admin Frontend 默认分支当前文件复核，对第 50 节中依赖 Controller 注释推断前端仍调用旧式 API 的部分作精确修正。

### 前端实际调用链（已由代码确认）

1. `onevue-admin/src/pages/admin/RolePage.tsx` 的 `handleAssignMenus`、`handleAssignPermissions`、`handleAssignDepts` 三个 handler，当前都调用 `saveRoleAuthorizationSnapshot`，即 `PUT /system/authorization/roles/{id}/resource-tree`；三者均提交菜单、权限码、机构编码完整集合和同一角色 revision。
2. 因此 Backend `AdminController` 中仍写着旧 `RolePage.tsx#handleAssignMenus/handleAssignPermissions/handleAssignDepts` 调用来源的 API 注释已过期；不能将该注释当作当前前端仍在调用旧菜单/权限/机构写 API 的证据。
3. `src/api/admin.ts` 仍导出 `assignRoleMenus`、`assignRolePermissions`、`assignRoleDepts` 等旧式 API helper；本次仅确认这些 helper 仍存在，未对整个 Frontend 仓库完成调用点穷举，故不声称它们全仓库无人使用。
4. 角色级数据范围弹窗则确实仍使用独立路径：`RolePage.tsx#handleSaveDataScope` 调用 `updateRoleDataScope`，API 指向 `PUT /system/role/{id}/data-scope`。统一资源树 API 的 Controller 文档明确说明角色级 `data_scope/biz_scope` 不属于该请求，因此该独立能力应作为单独的角色策略属性聚合评估，不应简单并入菜单/按钮资源树。

### dataScope 默认值边界（修正风险级别）

1. 前端 `openDataScopeEditor` 对 `row.dataScope` 缺失时回填 `ALL`；后端 `RoleServiceImpl.validScope(null)` 回退 `SELF`；角色创建服务也显式设置 `SELF`。这三个默认值存在契约不一致。
2. 但 Backend 基线迁移 `V1__baseline_schema.sql` 定义 `onevue_role.data_scope` 为 `NOT NULL DEFAULT 'ALL'`。因此不能仅凭 Java 字段可空或 DTO 的 `?? 'ALL'` 推断正常数据库记录会返回 null，也不能将“打开后不改直接保存会扩大范围”写成已证实漏洞。
3. 当前可确认的是：前端和服务层对缺失值采用不同 fail-safe 默认值，数据库基线又采用 ALL 默认值。应继续核验 DTO 投影、历史迁移是否改变该约束、所有角色写入路径是否始终显式赋值；在证明 null 可达之前，将其列为默认值契约一致性问题，而非已证实越权。

### 修正后的结论

- 当前 RolePage 的菜单/按钮/机构编辑已收敛到统一快照 API；第 50 节“前端旧 handler 仍调用旧菜单/权限/机构 API”的表述应以本节为准。
- Backend 旧菜单/权限/机构 API 仍然公开，旧 helper 仍导出；需要完成全仓库调用点扫描，再决定是否下线，而不是直接删除。
- 角色级 dataScope/bizScope 独立接口仍被当前 RolePage 使用，且 API 合同明确将其排除在资源树快照之外；应确认这是刻意划分的策略属性边界，并保证独立写入仍与统一授权 revision/缓存失效保持一致。
- dataScope 默认值不一致已确认，但 null 数据可达性未确认；基线 V1 schema 为 NOT NULL DEFAULT ALL。

状态：`ROLEPAGE_MENU_PERMISSION_OFFICE_HANDLERS_USE_UNIFIED_SNAPSHOT_CONFIRMED / BACKEND_LEGACY_ENDPOINTS_STILL_EXPOSED / LEGACY_HELPERS_EXIST_CALLSITE_COVERAGE_INCOMPLETE / ROLE_DATA_SCOPE_ENDPOINT_STILL_USED_BY_ROLEPAGE / DATA_SCOPE_DEFAULT_CONTRACT_MISMATCH_CONFIRMED / NULL_DATA_SCOPE_DATABASE_REACHABILITY_NOT_CONFIRMED / NO_CONFIRMED_PRIVILEGE_ESCALATION / PEP_OFF / LOCAL_NOT_RUN`。


## 52. 2026-12-25 角色级 dataScope 独立写入事务、缓存失效与前端授权边界复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`、Admin Frontend `main@c399a3c9ede73cff055a2807017ed39748dfbcf0`。

### 已确认的运行边界

1. Frontend `RolePage.tsx` 将角色级数据范围按钮置于 `Can code="system:role:data-scope:edit"` 内；Backend `AdminController.updateRoleDataScope` 同样要求角色管理角色且具备 `system:role:data-scope:edit`。前后端权限码一致。
2. `AdminServiceImpl.updateRoleDataScope` 要求 id、request、expectedRevision 非空且非负，并拒绝 null dataScope；租户 ID 与平台管理员身份从可信 `TenantContext` 获取，不采信请求体传入租户。
3. `RoleServiceImpl.updateDataScope` 在事务中调用 `requireManagedRoleForUpdate`，随后验证授权 revision；只在 dataScope/bizScope 规范化结果实际变化时修改角色、递增 authorizationRevision 并写成员 Outbox。无变化则不保存、不发事件。
4. 角色自身策略变更的 Outbox helper 根据角色 scopeType 处理成员范围：TENANT 角色按当前 tenant 查询成员；GLOBAL 角色跨租户查询角色成员并以 null tenant 写事件。没有发现该处把 GLOBAL 角色的失效限制在单个当前租户。
5. `RoleServiceImplTest` 已覆盖：范围变更保留 fieldPermissions、revision 递增及 Outbox；过期 revision 拒绝；no-op 不发事件；跨租户角色更新拒绝。该测试源码存在不等于当前 SHA 的测试已实际运行通过。
6. 前端数据范围弹窗提交后重新加载角色列表，并调用 `invalidateRoleAuthorizationResources(roleId)`；服务端同时以 auth_version + Outbox 机制处理成员认证缓存失效，二者职责不同。

### 统一授权与独立策略属性边界

- `RoleAuthorizationSnapshotSaveRequest` 明确不包含角色级 `dataScope/bizScope/fieldPermissions`；统一资源树快照仅负责菜单、按钮权限、机构授权及可选 MENU 数据策略绑定。
- `RoleDataScopeSaveRequest` 是独立合同，单独提交 expectedRevision、dataScope、bizScope；Controller 的接口描述明确它不会修改菜单/按钮授权或字段白名单。
- 因此当前代码把“角色资源授权快照”与“角色级数据范围策略属性”划分为不同写入边界。这个划分可以成立，但它必须继续共用同一 authorizationRevision 与成员失效机制；当前已审查的服务实现符合该要求。不要为了表面上所有内容一次提交而把角色级数据范围错误地塞入菜单资源树 DTO。
- 前端 RolePage 已不再导入旧的 `assignRoleMenus`、`assignRolePermissions`、`assignRoleDepts` helper；本次尝试对 296 个 TS/TSX/JS/JSX 文件作全仓批量检索时触发工具调用上限，故旧 helper 在其他页面/模块是否仍被引用尚未完成全仓证明。不得据此删除后端旧 API。

### dataScope 默认值结论再收敛

- 前端编辑弹窗缺省回填 ALL；后端服务 `validScope(null)` 默认 SELF；但 HTTP 应用服务当前拒绝 null，数据库基线 `V1__baseline_schema.sql` 又定义 `data_scope NOT NULL DEFAULT 'ALL'`。所以实际 API 请求路径不会接受 null，当前默认值不一致主要是防御性/历史模型契约问题，不能当作当前可触发越权漏洞。
- 角色创建路径显式设为 SELF，与数据库默认 ALL 不同，但由于创建服务显式赋值，数据库默认值不会覆盖该业务赋值。需要确保其他数据写入/导入路径同样显式遵循业务默认值。
- 角色列表 DTO 是否可能从非数据库来源、历史手工数据或映射缺陷返回 null 尚未完成全链路验证；不扩大结论。

### 下一步

1. 通过可用的本地工作区或更合适的仓库级代码搜索，完成旧 helper 全仓引用扫描，再决定旧 API 退役。
2. 盘点角色创建、导入、迁移、更新、恢复等所有写入路径，确保业务默认 SELF 不会被 SQL 默认 ALL 意外替代；若历史角色确实采用 ALL，则迁移语义需明确保留，不可机械改成 SELF。
3. 增加 HTTP 层测试，验证缺失 dataScope 请求被拒绝、缺失 DTO 数据在 UI 不会自动扩大为 ALL；但在确认 DTO null 可达之前，测试应针对契约边界而非假设生产数据已出现。
4. 维持 PEP OFF；不执行 Backfill、不启用 Outbox Worker、不部署。

### 本轮执行边界

- 已读取当前 Backend 的 RoleServiceImpl、AdminServiceImpl、AdminController、RoleServiceImplTest 与角色表基线迁移，以及当前 Admin Frontend RolePage、admin API helper。
- 尝试对 Admin Frontend 296 个源文件作批量引用扫描时，工具调用数超限，未完成；不将扫描结果记为零引用。
- 未修改 Backend 或 Frontend 业务源码，未执行本地/Hosted 测试。Hosted Run `51654169810` 仍 queued，Guard Job `159667290922` failure，另外四个 Job queued。
- 本轮没有验证运行数据库的实际 catalog，也没有验证部署数据的 null 比例。

状态：`ROLE_DATA_SCOPE_FRONTEND_AND_BACKEND_PERMISSION_MATCH_CONFIRMED / TENANT_CONTEXT_TRUST_BOUNDARY_CONFIRMED / AUTHORIZATION_REVISION_AND_OUTBOX_INVALIDATION_CONFIRMED_IN_SOURCE / GLOBAL_ROLE_MEMBER_INVALIDATION_SCOPE_REVIEWED / SERVICE_UNIT_TEST_CASES_PRESENT_NOT_EXECUTED / DATA_SCOPE_SEPARATE_POLICY_PROPERTY_BOUNDARY_DOCUMENTED / OLD_HELPER_REPO_WIDE_CALLSITE_SCAN_INCOMPLETE / NO_CONFIRMED_PRIVILEGE_ESCALATION / PEP_OFF / LOCAL_NOT_RUN / HOSTED_CI_PENDING`。


## 53. 2026-12-25 角色创建/基础编辑数据范围默认值与 API 兼容字段审查

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`、Admin Frontend `main@c399a3c9ede73cff055a2807017ed39748dfbcf0`。

### 已确认的角色创建语义

1. 当前前端 `RolePage.tsx` 的 `roleCrud.emptyValues` 将表单本地 `dataScope` 初始值设为 `ALL`，但角色基础编辑表单并不拥有数据范围写权限；数据范围通过独立弹窗提交。
2. 前端 `onSave` 在创建/编辑角色时仍把 `dataScope/bizScope` 放入 `RoleSaveRequest`，并在编辑时优先保留列表行原值，避免基础角色编辑意外覆盖数据范围。
3. Backend `AdminController.saveRole` 的 API 文档明确声明 `dataScope/bizScope` 是历史兼容字段，服务端忽略且不持久化；数据范围变更必须走独立、受 `system:role:data-scope:edit` 保护的 API。
4. `RoleServiceImpl.create` 不采纳请求体中的 dataScope/bizScope，固定写入 `dataScope=SELF`、`bizScope=null`，并初始化 `authorizationRevision=1`。这落实了“创建角色默认最小 SELF，只有专用权限接口可显式扩大”的后端规则。
5. `RoleServiceImpl.update` 不修改已有 dataScope/bizScope；只处理角色编码、名称、保护标记、字段权限、状态和排序等基础属性。授权属性变化要求提交当前 authorizationRevision，递增版本并写成员 Outbox；纯名称/排序更新不触发授权版本变更。
6. `RoleServiceImpl.updateDataScope` 是唯一审查到的角色级 dataScope/bizScope 写入口；它要求非 null scope，独立校验 revision，实际变化才递增版本并写 Outbox。

### 结论与风险定级

- 当前创建时前端本地默认值 ALL 与后端实际创建值 SELF 不一致，但因为后端明确忽略兼容字段并固定写 SELF，这不是数据范围扩大漏洞；创建后重新加载应展示后端返回的 SELF。
- 编辑时前端把已有 dataScope/bizScope 作为兼容字段回传，后端忽略它们，避免旧客户端/旧页面字段误覆盖专用数据范围接口。这是有意兼容行为，但请求 DTO 容易让开发者误以为基础保存可以更新数据范围。
- `RoleSaveRequest` 继续把 dataScope/bizScope 定义为可写字段，与服务端实际忽略语义不够清晰；建议在确认旧客户端迁移完成后，从基础保存请求类型移除这两个字段，并让角色响应类型保留只读属性。移除前需核对所有调用方，避免破坏仍在使用的兼容客户端。
- Controller 当前请求体仍直接使用持久化实体 `OnevueRole`，而不是独立 API DTO；这延续了 API DTO 与持久化模型耦合，属于模型边界债务。本轮未改变接口，避免无本地构建/合同测试条件下直接改造请求形状。

### 后续动作

1. 将创建表单本地 dataScope 默认值改为与后端真实创建规则一致，或从基础角色表单状态彻底移除 dataScope/bizScope；不要显示一个用户无法通过该表单保存的伪设置。
2. 将基础保存请求 DTO 与角色响应模型分离：基础保存请求不包含 dataScope/bizScope，响应字段作为只读展示；独立数据范围 API 继续承载写操作。
3. 盘点所有旧客户端、API helper 和表格/批量字段权限保存调用，完成兼容期后再删除请求兼容字段及旧后端接口。
4. 增加 HTTP 合同测试：创建请求即使携带 `dataScope=ALL` 也必须返回 SELF；基础编辑请求携带不同 dataScope/bizScope 不得覆盖数据库值；专用数据范围接口在授权成功时才能改变范围。
5. 本轮仅静态审查，没有运行上述测试；不将源码断言当作验收通过。

### 本轮执行边界

- 已读取 `RoleServiceImpl.save/create/update/updateDataScope`、`AdminController.saveRole`、`AdminServiceImpl.saveRole`，以及 Frontend `RolePage.tsx` 和 `RoleSaveRequest/saveRole` 定义。
- 未修改 Backend/Frontend 业务源码；没有本地 checkout，未执行构建、单测或 PostgreSQL IT。
- Backend main 和 Hosted CI 状态本轮复核仍未发生变化：main SHA `bd2697e24860e1682b166746e64b338ec3879c23`；Run `51654169810` queued；Guard `159667290922` failure；4 个 self-hosted Jobs queued。
- PEP 保持 OFF；未执行 Backfill、未启用 Outbox Worker、未部署。

状态：`ROLE_CREATE_DATA_SCOPE_FORCED_SELF_CONFIRMED / FRONTEND_FORM_DEFAULT_ALL_BACKEND_CREATE_SELF_MISMATCH_CONFIRMED / LEGACY_REQUEST_FIELDS_IGNORED_BY_BACKEND_CONFIRMED / BASIC_ROLE_UPDATE_CANNOT_MUTATE_DATA_SCOPE_CONFIRMED / DEDICATED_DATA_SCOPE_ENDPOINT_IS_WRITE_BOUNDARY_CONFIRMED / API_ENTITY_COUPLING_DEBT_CONFIRMED / NO_CONFIRMED_PRIVILEGE_ESCALATION / LOCAL_NOT_RUN / HOSTED_CI_PENDING / PEP_OFF`。


## 54. 2026-12-25 最新主线验收复核与 RBAC 指派/Grant fail-closed 边界

### 最新仓库状态（本轮重新读取）

- Backend `jake1012wj/onevue-webflux` main：`bd2697e24860e1682b166746e64b338ec3879c23`，未前进。
- Admin Frontend `jake1012wj/onevue-admin` main：`c399a3c9ede73cff055a2807017ed39748dfbcf0`，未前进。
- Code History main：`44030f23387870cee03374dd785a019f854d7803`（本节提交后更新）。
- Backend 当前开放 PR：`[]`；Frontend 当前开放 PR：`[]`。这表示当前没有待审分支，不能视为验收通过。
- Backend 最新 workflow Run `51654169810`，run attempt 1，HEAD 与 main 一致，状态仍 `queued`、conclusion=null。
  - `Architecture and authorization source guards` Job `159667290922`：completed/failure。
  - `Linux Java 25 compile and architecture checks (Docker on Mac)` Job `159667290493`：queued。
  - `Unit tests` Job `159667290766`：queued。
  - `PostgreSQL integration tests` Job `159667290917`：queued。
  - `Alert adapter security smoke` Job `159667290951`：queued。
  - 四个待运行 Job 的 runner_id=0、runner_name 为空；只能确认尚未被 Runner 接手，不能断言 Runner 离线或已删除。
- Frontend 最新 main workflow Run `51495946684`，run attempt 2，HEAD `c399a3c9ede73cff055a2807017ed39748dfbcf0`，completed/failure。
  - `Typecheck and build` Job `159632236235`：failure，1 annotation。
  - `Admin page standard unit tests` Job `159632238059`：failure。
  - `Changed admin page standard` Job `159632238678`：failure。
  - `Authenticated AI Development Workbench isolation E2E` 与 `Authenticated AI Studio and video E2E` 均 skipped。
  - GitHub Actions job log 下载返回 Azure `BlobNotFound`；annotation URL 当前连接拒绝读取。因此无法从当前可用证据确认三个 Frontend failure 的根因，不得猜测为代码编译错误或测试断言错误。
- Backend guard job 同样此前日志返回 `BlobNotFound`，annotation 内容不可读取。不得 rerun 仍 queued/running jobs，不得通过新 push 制造新的 workflow run 来掩盖原失败。

### RBAC RoleAssignment 审查

审查文件：`NewRbacRoleAssignmentApplicationService`、`NewRbacDelegatedRoleAssignmentApplicationService`。

1. 普通 RoleAssignment 服务从可信 tenant 上下文校验管理员权限；校验 subjectType/subjectId、roleKey、角色 GLOBAL/TENANT scope 和有效时间窗。
2. 指派写入先锁角色定义，再锁 ACTIVE Subject，之后才写入并校验 expected assignment revision；代码注释给出的锁顺序为 `RoleDefinition -> SubjectDirectory -> SubjectRevision -> RoleAssignment`。
3. 撤销必须提供正数 expected revision；锁顺序与用户删除、管理 BatchFence 一致，注释为 `RoleDefinition -> USER -> Membership -> SubjectRevision`。
4. Delegated assignment 进一步限制 subjectType 必须为 USER、拒绝给 actor 自身指派；委派撤销也仅针对其他 USER，并要求显式授权执行。
5. 当前静态审查未发现由请求体自行指定 tenant 代替可信 tenant 的路径；但尚未逐一读取底层 Repository SQL、Membership lock SQL 和并发 PostgreSQL IT 的全部断言，不能据此宣称锁顺序在所有数据库路径均已被证明。

### RBAC RoleGrant 审查

审查文件：`NewRbacRoleGrantApplicationService`、`NewRbacTenantRoleGrantManagementApplicationService`。

1. 通用 RoleGrant 写入口要求可信租户和 Grant 管理员权限；roleKey/grantKey/effect 均做格式/枚举校验，effect 只接受 PERMIT/DENY；GLOBAL grant 仅平台管理员可维护，TENANT grant 必须与可信 tenant 一致。
2. 目标 resource/action 必须存在于服务端注册表；数据资源必须显式使用 FINITE 或 UNRESTRICTED；非数据资源只能使用 NONE 且范围文档为空对象。
3. FINITE 范围 AST 只做配置结构、资源目录版本、字段白名单编译校验，不执行 SQL。Runtime Resolver 在 PEP 查询谓词链路完成验收前仍 fail closed。
4. 通用 RoleGrant 入口拒绝非空 constraints document；租户 Grant 管理服务进一步仅允许 PERMIT、空约束和 NONE/UNRESTRICTED 范围；对写入后的完整 ACTIVE Grant 集合复核 actor PERMIT 与 Delegation Ceiling，撤销走独立 revision Fence。
5. RoleGrant Evaluator 仍为未启用 PEP 的安全边界，不得将当前管理服务/静态校验描述为运行时 PEP 已生效。Grant Evaluator 的未完成求值路径返回 INDETERMINATE；PEP 继续保持 OFF。

### 本轮判断与后续

- Backend 与 Frontend 均无开放 PR；Frontend main 最新 Hosted workflow 已明确失败，Backend 最新 Hosted workflow 仍处于 Guard failure + 其余 Jobs queued。当前工程没有可以宣称验收通过的主线状态。
- Frontend job logs / annotations 当前不可读取，失败根因未确定。下一步应优先恢复可读取的 Actions 原始日志/annotations 或本地精确 SHA 环境，逐个还原三个失败 Job 的真实命令和错误，再修复完整失败集合；不得通过只重跑某一子步骤或删掉检查来伪绿。
- RBAC 指派和 Grant 管理代码具有可信 tenant、锁顺序、revision、scope、fail-closed 等明确约束；下一步应继续读取 Repository/BatchFence 的实际 SQL 与 PostgreSQL IT 并发断言，重点验证 ACTIVE Membership 在事务内锁定与 tenant 角色指派的完整链。
- 本轮只做远程静态审查和 Code History 文档记录；未修改 Backend/Frontend 业务源码，未运行本地命令、TypeScript、单测、PostgreSQL IT 或 E2E。
- 不合并、不部署、不 rerun queued Jobs、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`BACKEND_MAIN_UNCHANGED / BACKEND_GUARD_FAILURE / BACKEND_OTHER_JOBS_QUEUED / FRONTEND_MAIN_HOSTED_FAILURE_CONFIRMED / FRONTEND_FAILURE_ROOT_CAUSE_UNAVAILABLE_BLOBNOTFOUND / NO_OPEN_BACKEND_OR_FRONTEND_PR / RBAC_ASSIGNMENT_STATIC_GUARDS_CONFIRMED / ROLE_GRANT_STATIC_FAIL_CLOSED_CONFIRMED / REPOSITORY_LOCK_SQL_REVIEW_PENDING / LOCAL_NOT_RUN / PEP_OFF`。


## 55. 2026-12-25 USER → Membership 锁顺序与 PostgreSQL 并发验收缺口

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。

### 已确认的生产写路径锁顺序

1. `R2dbcNewRbacSubjectRegistry.lockActiveSubject` 将 USER 与 Membership 分成两条 SQL：
   - USER：`onevue_user WHERE id=:subjectId AND status=1 AND is_deleted=0 FOR SHARE`。
   - Membership：`onevue_user_tenant WHERE user_id=:userId AND tenant_id=:tenantId AND status=1 ORDER BY id LIMIT 2 FOR SHARE`。
   - 要求恰好一条 ACTIVE Membership；0 条或多于 1 条均拒绝。
2. `AdminServiceImpl.updateUser` 先 `userRepository.findByIdForUpdate`，再调用 `MembershipLifecyclePort.lockActiveRole` / `changeRole`，即 USER → Membership。
3. `AdminServiceImpl.deleteUser` 先锁 New RBAC 角色定义，再 `findByIdForUpdate` 锁 USER，之后调用 `MembershipLifecyclePort.remove` 锁/删 Membership，随后递增 SubjectRevision、撤销 Assignment、写 Outbox；锁序与 SubjectRegistry 一致。
4. `AdminServiceImpl.addUserToCurrentTenant` 先校验租户与角色锁，再锁 USER，最后 `addOrReactivate` 锁 Membership；恢复时清理旧 legacy 角色授权和写 New RBAC SubjectRevision/Outbox。
5. `R2dbcMembershipLifecycleAdapter` 明确要求调用方先锁 USER；add/reactivate、remove、lockActiveRole 在既有事务内对 Membership 使用 `FOR UPDATE`。其 SQL 不自行锁 USER，因此调用方顺序是正确性的必要前提。
6. `R2dbcNewRbacTenantRoleCreationBatchFence` 在 REPEATABLE_READ 中先校验 transaction timestamp/registry/角色定义，再通过 `lockActiveSubjectForAssignment` 验证 actor USER/Membership，随后锁 SubjectRevision 与 Assignment。角色定义锁在 USER 之前，和用户成员关系生命周期写入中的角色定义 → USER → Membership 顺序一致。

### PostgreSQL 测试证据与缺口

- `NewRbacSubjectRegistryPostgresIT` 覆盖：缺失 USER、跨租户 Membership、USER 停用/软删除、Membership 非 ACTIVE、重复 ACTIVE Membership、未注册主体类型，以及全局 USER 在 home tenant 之外的有效 Membership。
- 该 IT 的 `@BeforeEach` 创建临时表；测试直接调用 `registry.lockActiveSubject`，没有将调用放入 `TransactionalOperator` / `R2dbcTransactionManager` 事务。PostgreSQL autocommit 下 `FOR SHARE` 锁在语句事务结束时释放。因此这些用例证明查询过滤和失败关闭，不证明 USER/Membership 行锁在跨语句、跨并发事务期间持续持有。
- `NewRbacRoleAssignmentRevocationFencePostgresIT` 是真实 PostgreSQL 并发闸门测试：一个受保护操作持有 Fence，另一个事务执行 Assignment revoke；测试用 `pg_blocking_pids` 观察 writer 被阻塞，并验证保护操作结束后撤销提交、旧快照再次执行失败。但它主要证明 SubjectRevision/Assignment 撤销 Fence，不等同于 Membership 删除/停用与 RoleAssignment 指派之间的竞态覆盖。
- `R2dbcMembershipRepositoryAdapterPostgresIT` 覆盖租户限定查询、重复行失败关闭和事务内删除；当前审查到的用例没有并发事务验证 Membership 删除/恢复/状态变更会等待 SubjectRegistry 的 USER→Membership 锁。
- 历史 `RolePermissionMembershipRacePostgresIT` 是旧式角色/权限关系的并发测试，不可作为 New RBAC RoleAssignment 与 Membership 的锁竞态测试证据。

### 风险判断

- 生产路径静态锁顺序一致：New RBAC 授权读路径先 USER 再 Membership；Membership 生命周期写路径由调用方先 USER 再 Membership。没有发现本轮可确认的锁顺序反转。
- 但当前 SubjectRegistry IT 在 autocommit 中执行，无法证明锁存续；New RBAC Assignment 对 Membership revoke/reactivate/user disable 的真实 PostgreSQL 并发交错覆盖不足。标记为 `CONCURRENCY_TEST_GAP`，不是已证实生产竞态漏洞。
- 还需核对用户状态更新、最后一个 Membership 删除导致 USER 删除，以及跨租户 USER 的多 Membership 生命周期批量路径，确认所有写路径都遵循 USER → Membership，并验证死锁重试/失败时授权不会短暂放行。
- 不得通过只在单元测试 mock 行锁来替代 PostgreSQL 两连接/两事务竞争测试。

### 建议修复与验收任务

1. 将 `NewRbacSubjectRegistryPostgresIT` 的锁验证拆分为纯资格查询测试与事务锁测试；后者通过真实事务持有 SubjectRegistry 锁。
2. 增加 PostgreSQL 双连接并发测试：Fence 先锁 USER/Membership，另一个事务停用/删除/恢复 Membership 或更新 USER 状态；通过 `pg_blocking_pids` 证明生命周期写入等待，Fence 释放后再复核快照/SubjectRevision，旧证据不得执行。
3. 反向场景也要覆盖：生命周期写先锁 USER 并变更 Membership，Fence 必须等待并在获得锁后看到不再有效的主体而 fail closed。
4. 覆盖最后 Membership 删除与 USER 删除的同事务路径，以及一个 USER 同时加入多个 tenant 时互不串扰的锁序。
5. 运行 Backend 精确 SHA 的本地 PostgreSQL IT 与 Hosted 对应 Job；当前 main Hosted Job 仍未完成，不能将测试源码存在标记为通过。

### 本轮执行边界

- 本轮读取 SubjectRegistry、TenantRoleCreationBatchFence、DelegatedManagementBatchFence、MembershipLifecycleAdapter、MembershipCreationAdapter、AdminServiceImpl 的加入/更新/删除用户路径，以及相关 PostgreSQL IT。
- 本轮只做静态源码和测试设计审查；没有修改 Backend/Frontend 业务源码，没有本地 checkout，没有执行测试或 SQL。
- Backend main 仍为 `bd2697e24860e1682b166746e64b338ec3879c23`；Backend Run `51654169810` 的 Guard failure 与其他 Jobs queued 状态未在本节执行后重跑。Frontend main Run `51495946684` 仍是已知 failure，日志 BlobNotFound，根因不可读。
- 不合并、不部署、不 rerun queued Jobs、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`USER_MEMBERSHIP_LOCK_ORDER_STATICALLY_CONSISTENT / SUBJECT_REGISTRY_FILTER_TESTS_CONFIRMED / SUBJECT_REGISTRY_LOCK_LIFETIME_NOT_TESTED_AUTOCOMMIT / MEMBERSHIP_ASSIGNMENT_CONCURRENCY_COVERAGE_GAP / NO_CONFIRMED_LOCK_ORDER_REVERSAL / LOCAL_NOT_RUN / HOSTED_NOT_PASSED / PEP_OFF`。


## 56. 2026-12-25 RoleAssignment 写适配器、SubjectRevision 与 Outbox 原子性复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。

### 指派路径

- `NewRbacRoleAssignmentApplicationService.assign` 使用主 `transactionManager` 开启事务。
- 顺序为 `commands.lockRoleForAssignment` → `subjects.lockActiveSubject` → `commands.assignRole`。
- `lockRoleForAssignment` 调用 `verifyRole`，SQL 对匹配的 ACTIVE RoleDefinition 使用 `FOR SHARE`；主体目录锁随后按 USER → ACTIVE Membership 执行。
- `assignRole` 再次校验 RoleDefinition，随后通过 `bumpSubject` 对 `onevue_authz_subject_revision` 执行 INSERT ... ON CONFLICT DO UPDATE revision+1，再写/更新 Assignment，最后写 `ROLE_ASSIGNMENT_CHANGED` Outbox。
- expectedAssignmentRevision=0 时 INSERT ... ON CONFLICT DO NOTHING；非 0 时 UPDATE 必须匹配 revision，否则失败。事务回滚可将 revision、Assignment、Outbox 一起回滚。
- 应用服务与 Repository 方法均标注同一 `transactionManager`；从应用服务经注入端口调用，预期参与外层响应式事务。该判断来自源码注解和调用链静态审查，尚未由本地事务观测验证。

### 撤销路径

- `NewRbacRoleAssignmentApplicationService.revoke` 顺序为 `lockRoleForRevocation` → `subjects.lockActiveSubject` → `commands.revokeRole`。
- `lockRoleForRevocation` 对当前租户可维护的 GLOBAL/TENANT RoleDefinition 执行 `FOR SHARE`，不要求角色 ACTIVE，允许清理 RETIRED 角色的历史异常指派。
- `revokeRole` 内再次锁定 RoleDefinition，然后核对 ACTIVE Assignment 的 expected revision，递增 SubjectRevision，按相同 expected revision 将 Assignment 改为 REVOKED 并递增 assignment revision，最后写 Outbox。
- 外层主体 USER/Membership 锁先于 SubjectRevision；Assignment 写入在 SubjectRevision 之后，符合声明的锁序。
- SubjectRevision、Assignment、Outbox 均在外层事务中完成；任一步失败应整体回滚。相关 PostgreSQL IT 已覆盖 assignment/revoke revision 与 Outbox 的事务结果，但尚未覆盖完整 ApplicationService + 真实 SubjectRegistry + Membership 变更的端到端并发交错。

### 批量成员撤销路径

- `AdminServiceImpl.deleteUser` 先锁当前租户 ACTIVE Assignment 所属 RoleDefinition，再锁 USER、删除 Membership、递增 SubjectRevision，然后调用 `revokeAllActiveAssignments`，最后写认证版本 Outbox；若最后一个租户成员被删除，再删除 USER。
- `revokeAllActiveAssignments` 使用单条 CTE 更新所有 ACTIVE Assignment，并将撤销清单合并到本事务刚写入的 `SUBJECT_REVISION_CHANGED` Outbox。
- CTE 检查：无 Assignment 被撤销时预期 Outbox 更新数为 0；有撤销时必须恰好更新 1 条，否则抛错。这样避免只撤销 Assignment、却没有对应 revision 事件的部分提交。
- PostgreSQL `NewRbacAuthorizationCommandRepositoryPostgresIT` 已覆盖多指派稳定排序、单 revision Outbox 增补、Outbox 更新触发器故障时 Assignment/SubjectRevision/Outbox 全部回滚。
- 但该 IT 直接测试 Repository 写端口，测试构造了主体 revision 和 assignment 数据；它没有验证真实 USER/Membership 锁与批量撤销服务链路的并发。

### 当前边界与风险结论

- 应用服务指派/撤销路径明确先验证真实主体，再进入 Repository 写入；未发现应用服务调用顺序的反转。
- Repository 的 `assignRole` / `revokeRole` / `revokeAllActiveAssignments` 是低层命令端口，方法本身不执行完整 SubjectRegistry USER/Membership 资格锁。其正确使用依赖调用方在同一事务中先完成主体锁。不得将 Repository 方法直接暴露为 API 或由新调用方绕过 ApplicationService。
- 现有 IT 直接调用 Repository 属于底层原子写测试，不能证明 HTTP/API 路径的主体资格锁正确；需要额外的 ApplicationService PostgreSQL IT。
- `bumpSubject` 的 UPSERT 原子递增本身可串行化同一 subject revision 更新；但主体目录锁生命周期、跨 Membership 变更并发仍沿用第55节的 `CONCURRENCY_TEST_GAP`。
- 没有证据表明 Outbox Worker 当前已启用；本节不建议启用 Worker。

### 后续必须补齐

1. 为 `NewRbacRoleAssignmentApplicationService` 增加真实 PostgreSQL IT，使用实际 SubjectRegistry 和事务管理器验证 assign/revoke。
2. 断言 USER/Membership 无效、Membership 被并发撤销、主体锁等待时，Assignment、SubjectRevision、Outbox 均无部分提交。
3. 对 `revokeAllActiveAssignments` 增加经 AdminService 用户删除完整路径的 PostgreSQL IT，覆盖多角色、最后一个 Membership、触发器失败回滚。
4. 对 Repository 低层端口增加调用边界约束（包可见性/架构测试/唯一调用入口），防止新业务代码绕过 ApplicationService。若暂时无法收窄接口，至少加架构测试枚举调用者。
5. 执行精确 SHA 的本地 PostgreSQL IT 与 Hosted 对应 Job；不能用源码静态检查代替。

### 本轮执行边界

- 本轮读取 `R2dbcNewRbacAuthorizationCommandRepository`、`NewRbacRoleAssignmentApplicationService`、`NewRbacAuthorizationCommandRepositoryPostgresIT`、`NewRbacRoleAssignmentRevocationFencePostgresIT` 和用户删除服务调用链。
- 本轮只进行远程静态源码审查；没有修改 Backend/Frontend 业务源码，没有本地 checkout，没有执行 Java 编译、单测、PostgreSQL IT 或 E2E。
- Backend main SHA 仍以本轮审查基线 `bd2697e24860e1682b166746e64b338ec3879c23` 为准；未触发新的 workflow，也未重跑 queued Jobs。
- 不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`ASSIGNMENT_APP_SERVICE_LOCK_ORDER_CONFIRMED_STATIC / REVISION_ASSIGNMENT_OUTBOX_ATOMICITY_STATICALLY_SUPPORTED / BULK_REVOKE_OUTBOX_CTE_GUARD_CONFIRMED / LOW_LEVEL_REPOSITORY_REQUIRES_CALLER_SUBJECT_LOCK / APPLICATION_SERVICE_MEMBERSHIP_CONCURRENCY_IT_MISSING / LOCAL_NOT_RUN / HOSTED_NOT_PASSED / PEP_OFF`。


## 57. 2026-12-25 New RBAC Assignment × USER/Membership 生命周期并发覆盖复核（修正第55/56节缺口范围）

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`；本轮重新读取该 SHA 的相关测试文件与当前 main refs，main 未变化。

### 对此前结论的修正

第55/56节称“New RBAC Assignment 与 Membership 生命周期真实 PostgreSQL 并发交错覆盖不足”，方向上指出了剩余缺口，但没有充分纳入仓库中已存在的 `NewRbacManagementAssignmentFenceConcurrencyPostgresIT`、`AdminServiceCrossTenantDeleteRacePostgresIT`、`AdminServiceBatchDeleteAtomicityPostgresIT` 和 `AdminServiceTenantLifecyclePostgresIT`。现将缺口精确收窄，不再笼统称缺少 Assignment × USER 生命周期并发测试。

### 已存在的 PostgreSQL 并发证据

1. `NewRbacManagementAssignmentFenceConcurrencyPostgresIT.concurrentUserDeactivationWinsBeforeRoleAssignmentCanLockSubject`
   - 使用两个独立 PostgreSQL backend 和真实事务。
   - 生命周期事务先锁 USER `FOR UPDATE`，再锁 Membership `FOR UPDATE`，保持锁后启动真实 `NewRbacRoleAssignmentApplicationService.assign`。
   - 通过 `pg_blocking_pids` 断言指派事务确实等待 USER 行锁；生命周期事务将 USER 停用并提交后，指派失败，数据库中不得出现 Assignment。
2. `concurrentUserDeactivationWaitsForRoleAssignmentThatLockedSubjectFirst`
   - 指派先完成写入但保持事务及 USER/Membership 锁，再启动生命周期 USER 更新。
   - 通过 `pg_blocking_pids` 验证生命周期更新等待指派事务；指派提交后生命周期更新才继续。
   - 证明两种竞争先后顺序下，USER 锁可以串行化指派与停用。
3. 同一 IT 的 `concurrentNewAssignmentAfterRoleScanInvalidatesRepeatableReadLockProtocolProbe` 覆盖 REPEATABLE_READ 角色扫描后并发新增 Assignment 导致旧锁协议探针失败，避免使用过期 SubjectRevision 继续受保护写入。
4. `AdminServiceCrossTenantDeleteRacePostgresIT` 覆盖：
   - 同一 USER 的资料更新与租户 Membership 删除并发，不发生死锁；
   - 同一租户重复删除 Membership 不重复递增 SubjectRevision；
   - 两个 tenant 并发删除同一 USER 的最后 Membership，不遗留孤儿 USER；
   - 两个 tenant 各自获得 SubjectRevision 和 Outbox 事件。
5. `AdminServiceBatchDeleteAtomicityPostgresIT` 覆盖：
   - 多用户批量删除中后续 Outbox 故障会回滚整个批次；
   - 两个重叠批量删除即使输入顺序相反，也按 USER ID 升序锁定；测试用 `pg_blocking_pids` 确认两个事务实际等待同一 blocker，最终仅一个批次成功；
   - 成功批量删除后，每个用户有对应 SubjectRevision 与 New RBAC Outbox。
6. `AdminServiceTenantLifecyclePostgresIT` 覆盖 Membership 恢复时撤销历史 New RBAC Assignment、SubjectRevision/Outbox 同事务提交，以及恢复事务提交后通过真实 `NewRbacRoleAssignmentApplicationService.assign` 重新显式指派成功。
7. `NewRbacRoleAssignmentApplicationServiceTest` 覆盖应用服务先锁 RoleDefinition 再访问 SubjectRegistry；主体不存在/停用时不写 Assignment；撤销同样先验证主体并传递 expected revision。
8. `NewRbacRoleRetirementAssignmentLockPostgresIT` 覆盖 RoleDefinition 生命周期与指派之间的双向锁等待/失败关闭，证明 RoleDefinition 锁顺序的并发保护。

### 仍然没有被上述测试完全证明的边界

- `NewRbacManagementAssignmentFenceConcurrencyPostgresIT` 的两种方向主要是 USER 停用竞争：第一种明确先锁 USER + Membership，再修改 USER status；第二种持有 USER/Membership 锁期间修改 USER status。它们并未直接调用生产 `MembershipLifecyclePort.remove/reactivate` 来改变 Membership 行状态。
- `AdminServiceCrossTenantDeleteRacePostgresIT` 确实覆盖生产 `AdminService.deleteUser` 与真实 Membership 删除/最后成员删除竞争，但当前已核对的并发用例没有让真实 `NewRbacRoleAssignmentApplicationService.assign/revoke` 与该 `deleteUser` Membership 删除路径同时竞争。
- `AdminServiceTenantLifecyclePostgresIT` 的恢复后显式指派是顺序测试，不是恢复与指派的同时竞争测试。
- `NewRbacRoleAssignmentApplicationServiceTest` 是 Mock 单元测试；不能替代 PostgreSQL 并发测试。
- 本轮未找到专门覆盖真实 `NewRbacRoleAssignmentApplicationService.revoke` 与 Membership 删除/恢复竞争的 PostgreSQL IT。已有 `NewRbacRoleAssignmentRevocationFencePostgresIT` 主要覆盖 Assignment revoke 与受保护读 Fence 的交错，不等价于 Membership 生命周期交错。

### 更新后的风险判断与最小剩余测试集

- 不再把“Assignment × USER 停用并发”列为缺失；两种先后顺序均已有真实 PostgreSQL 两事务测试。
- 不再把“Membership 删除自身并发安全”列为缺失；生产删除路径、重复删除、跨 tenant 最后成员删除、批量删除锁序均已有真实 PostgreSQL 覆盖。
- 精确剩余缺口是 `ASSIGN/REVOKE × production Membership remove/reactivate` 的端到端并发交错：
  1. 真实 Assignment 指派先锁 RoleDefinition、USER、Membership 并持有事务；生产 `deleteUser`/Membership remove 随后启动，必须等待并在指派提交后撤销刚产生的 Assignment。
  2. 生产 Membership remove 先锁 USER/Membership 并持有事务；Assignment assign/revoke 随后启动，必须等待；删除提交后 assign/revoke 必须因 ACTIVE Membership 不存在而失败，不能递增 revision 或写 Outbox。
  3. Membership reactivate 与 assign 同时竞争：若恢复先提交，后续显式 assign 可成功；若 assign 在恢复提交前取得锁，必须失败，不能凭历史 Membership 重新激活前授权。
  4. 增加真实 revoke 与 remove 竞争，验证 expected assignment revision、SubjectRevision 和 Outbox 不重复递增。
- 所有场景使用真实生产 `MembershipLifecyclePort`、真实 `NewRbacRoleAssignmentApplicationService`、相同 transactionManager、两个 PostgreSQL backend；用 `pg_blocking_pids` 和最终 DB 状态断言，不以固定 sleep 作为唯一同步方式。

### 当前仓库/CI 状态复核

- Backend main：`bd2697e24860e1682b166746e64b338ec3879c23`；open PR `[]`。
- Backend Run `51654169810`：queued、conclusion=null，HEAD 与 main 一致；不 rerun queued Jobs。
- Admin Frontend main：`c399a3c9ede73cff055a2807017ed39748dfbcf0`；open PR `[]`。
- Frontend Run `51495946684`：completed/failure，HEAD 与 main 一致。
- 本轮未运行任何测试；以上是从测试源码读取到的覆盖设计，不代表这些 IT 在当前环境或当前 SHA 已成功执行。

### 本轮执行边界

- 读取并交叉核对 `NewRbacManagementAssignmentFenceConcurrencyPostgresIT`、`NewRbacRoleRetirementAssignmentLockPostgresIT`、`NewRbacRoleAssignmentApplicationServiceTest`、`AdminServiceCrossTenantDeleteRacePostgresIT`、`AdminServiceBatchDeleteAtomicityPostgresIT`、`AdminServiceTenantLifecyclePostgresIT` 及生产删除/批量删除实现。
- 本轮仅远程静态审查与测试源码覆盖审计；未修改 Backend/Frontend 业务源码，未执行本地 Java 编译、单测、PostgreSQL IT 或 E2E。
- 不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`ASSIGNMENT_VS_USER_DEACTIVATION_BOTH_DIRECTIONS_PG_IT_PRESENT / MEMBERSHIP_DELETE_RACE_PG_IT_PRESENT / CROSS_TENANT_LAST_MEMBERSHIP_PG_IT_PRESENT / BATCH_DELETE_LOCK_ORDER_PG_IT_PRESENT / RESTORE_THEN_ASSIGN_PG_IT_PRESENT / ASSIGN_REVOKE_VS_PRODUCTION_MEMBERSHIP_REMOVE_REACTIVATE_RACE_IT_STILL_MISSING / LOCAL_NOT_RUN / HOSTED_NOT_PASSED / PEP_OFF`。


## 58. 2026-12-25 普通指派/撤销、委派指派与真实 Membership 生命周期调用边界复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`；本轮重新确认 Backend/Admin main SHA 与最近 Workflow Run，均未变化。

### 生产 Membership 生命周期适配器职责

- `R2dbcMembershipLifecycleAdapter.addOrReactivate` 要求已有响应式事务，查询目标 USER/tenant 的 Membership 并 `FOR UPDATE`；重复行或未知状态 fail-closed；只将 status=0 恢复为 ACTIVE/MEMBER，新增路径使用唯一键冲突保护。
- `remove` 同样要求加入已有事务，按 userId/tenantId 查询 Membership `FOR UPDATE`，拒绝重复行，删除唯一目标行；本适配器不自行开启事务，也不锁 USER。
- `MembershipLifecyclePort` 明确将 USER 上层锁、SubjectRevision、Assignment 撤销和 Outbox 责任交给调用方。生产调用方必须先锁 USER，并在同一 transactionManager 事务内完成后续写入。
- 适配器单测目前验证无事务上下文时拒绝 add/reactivate、remove、lockActiveRole、changeRole；该单测不是锁顺序或并发测试。

### 普通 RBAC 指派/撤销调用链

- `NewRbacRoleAssignmentApplicationService.assign` 是普通管理指派入口，`@Transactional(transactionManager="transactionManager")`；校验可信租户、管理员、主体/角色/作用域/有效期/expected revision，顺序为 RoleDefinition 锁 → `NewRbacSubjectRegistry.lockActiveSubject`（USER → ACTIVE Membership）→ `commands.assignRole`。
- `revoke` 同样由应用服务事务包裹，顺序为 RoleDefinition 锁 → ACTIVE SubjectRegistry → `commands.revokeRole`；必须提供正数 expected assignment revision。
- 两个方法都依赖 SubjectRegistry 锁定主体资格，正常路径不直接跳过 Membership 资格检查。
- 生产用户删除 `AdminServiceImpl.deleteUser` 由主 transactionManager 包裹，顺序为预锁当前租户现有 ACTIVE 指派的 RoleDefinition → USER FOR UPDATE → `MembershipLifecyclePort.remove` → SubjectRevision/Outbox → 批量撤销 ACTIVE Assignment → 必要时删除最后一个 USER。
- `AdminServiceImpl.addUserToCurrentTenant` 同样由主 transactionManager 包裹，顺序为 Tenant → New RBAC RoleDefinition → legacy Role → USER → Membership → SubjectRevision；恢复后会撤销历史 New RBAC Assignment，不会自动恢复旧授权。
- 这两条生产生命周期写路径都不直接调用普通 Assignment ApplicationService；用户删除和成员恢复会通过低层命令仓储执行生命周期必要的锁定/批量撤销。

### 委派指派与删除并发测试：重要限定

- `R2dbcNewRbacDelegatedManagementUserDeletionRacePostgresIT.deletionHoldingTargetRoleDefinitionMakesCompleteDelegationFailClosedAfterCommit` 使用两个真实 PostgreSQL backend、两个独立事务、`pg_blocking_pids` 验证委派指派等待目标 RoleDefinition 锁。
- 但该 IT 的 deletion 事务是测试内显式组合的命令：`lockSubjectRoleDefinitions → USER FOR UPDATE → Membership FOR UPDATE → delete Membership → SubjectRevision → revokeAllActiveAssignments → delete USER`。它不是调用生产 `AdminServiceImpl.deleteUser` 本身。
- 该测试执行的是 `NewRbacDelegatedRoleAssignmentApplicationService.assign`，不是普通 `NewRbacRoleAssignmentApplicationService.assign` 或普通 `revoke`。
- 因此它证明委派路径与“按生产顺序模拟的用户删除事务”竞争时 fail-closed，但不能替代普通指派/撤销与真实 AdminService 删除方法的端到端竞争测试。
- `AdminServiceCrossTenantDeleteRacePostgresIT` 直接调用真实 `AdminService.deleteUser`，覆盖跨租户成员删除、重复删除、最后 Membership 删除等，但当前核对的用例没有同时启动普通 RBAC Assignment assign/revoke。
- `AdminServiceTenantLifecyclePostgresIT` 覆盖真实成员恢复清理历史授权及恢复提交后显式重新指派；这是顺序测试，不是恢复与指派同时竞争。
- `NewRbacManagementAssignmentFenceConcurrencyPostgresIT` 已覆盖普通指派与 USER 停用的两种锁竞争顺序；不是 Membership remove/reactivate 的竞争测试。

### 精确剩余缺口

1. 普通 `NewRbacRoleAssignmentApplicationService.assign` 与真实 `AdminServiceImpl.deleteUser` 的双事务交错（Assignment 先持锁、删除先持锁两种顺序）。
2. 普通 `revoke` 与真实 `deleteUser` 的竞争，验证 expected revision、SubjectRevision、Outbox 只按合法串行顺序变化。
3. 普通 assign/revoke 与真实 `addUserToCurrentTenant` 的 Membership 恢复竞争，验证恢复清理历史 Assignment 与并发显式新指派的线性化结果。
4. 对上述场景验证失败/冲突后 Membership、Assignment、SubjectRevision、New RBAC Outbox、auth_version Outbox 无部分提交。
5. 增加架构/调用边界测试：低层 `NewRbacAuthorizationCommandRepository` 的 `assignRole/revokeRole` 常规业务调用只能来自受信任 ApplicationService；`AdminServiceImpl` 只允许调用生命周期所需的 `lockSubjectRoleDefinitions/revokeAllActiveAssignments`，避免未来新增 Controller/Job 直接绕过主体资格校验。这里是边界约束建议，不代表已发现现有未授权调用者。

### 风险判断

- 现有证据没有证明普通指派/撤销存在锁反转或授权绕过；普通应用服务与 Admin 生命周期路径的 RoleDefinition → USER → Membership 顺序设计一致。
- 生产 Membership Lifecycle Adapter 本身不锁 USER 是显式端口合同，不应单独认定为缺陷；必须由上层调用方先锁 USER 并维持同一事务。当前已核对的 AdminService add/delete 调用链遵循该合同。
- 委派删除并发 IT 是真实 PostgreSQL 交错测试，但删除侧使用测试内组合而非直接调用 AdminService；报告时不得将其描述成真实 AdminService 删除端到端测试。
- 普通 assign/revoke 与真实 AdminService 删除/恢复并发覆盖仍未找到；标记为精确剩余测试缺口，而非已证实漏洞。

### 当前 CI 与 PR 状态

- Backend main：`bd2697e24860e1682b166746e64b338ec3879c23`；open PR `[]`；Run `51654169810` 仍 queued/conclusion=null。
- Admin main：`c399a3c9ede73cff055a2807017ed39748dfbcf0`；open PR `[]`；Run `51495946684` completed/failure。
- 未 rerun queued Workflow，未制造新 Run。

### 本轮执行边界

- 读取生产 `R2dbcMembershipLifecycleAdapter`、`MembershipLifecyclePort`、普通 Assignment ApplicationService、Delegated Assignment ApplicationService、`AdminServiceImpl.addUserToCurrentTenant/deleteUser`、Lifecycle adapter 单测及三组相关 PostgreSQL IT。
- 本轮仅远程静态审查；未修改 Backend/Frontend 业务源码，未运行本地 Java 编译、单测、PostgreSQL IT、Frontend 检查或 E2E。
- 不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`ORDINARY_ASSIGN_REVOKE_LOCK_ORDER_STATICALLY_CONSISTENT / DELEGATED_ASSIGN_VS_DELETE_SEQUENCE_PG_IT_PRESENT_BUT_DELETE_SIDE_IS_TEST_COMPOSED / REAL_ADMIN_DELETE_PG_IT_PRESENT_WITHOUT_ORDINARY_ASSIGN_REVOKE_RACE / RESTORE_THEN_ASSIGN_SEQUENTIAL_IT_PRESENT / ORDINARY_ASSIGN_REVOKE_VS_REAL_MEMBERSHIP_DELETE_REACTIVATE_PG_IT_MISSING / LOCAL_NOT_RUN / HOSTED_NOT_PASSED / PEP_OFF`。


## 59. 2026-12-25 New RBAC 写仓储调用边界与委派事务 Fence 实现复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节继续第58节，聚焦普通指派/撤销、委派指派/撤销、角色 Grant 写入口的事务与调用者约束。

### 普通指派/撤销：资格锁由应用服务保证

- `NewRbacRoleAssignmentApplicationService.assign` 明确执行 RoleDefinition 锁 → `NewRbacSubjectRegistry.lockActiveSubject` → `commands.assignRole`，整个方法声明主 `transactionManager` 事务。
- `revoke` 执行 RoleDefinition 锁 → `lockActiveSubject` → `commands.revokeRole`，要求正数 expected assignment revision，并在同一主事务内执行。
- 低层 `R2dbcNewRbacAuthorizationCommandRepository.assignRole/revokeRole` 自身会验证参数、角色定义、revision 与 Outbox 原子写入，但不会自行证明目标 USER 和 ACTIVE Membership；它们依赖上层应用服务持有主体目录锁。这是明确的分层前置条件，不是低层方法可独立安全调用的证明。

### 委派指派/撤销：BatchFence 已实际串联目标主体锁

- `NewRbacDelegatedRoleAssignmentApplicationService.assign/revoke` 本身不声明事务，也不直接锁目标 USER/Membership；两者都将写操作作为 Supplier 交给 `NewRbacDelegatedManagementAuthorizationService.authorizeAndExecute`。
- `R2dbcNewRbacDelegatedManagementBatchFence.inTransaction` 使用主 transactionManager 建立 `PROPAGATION_REQUIRED + REPEATABLE_READ` 事务；`execute` 依次校验事务隔离级别、事务时间、资源目录、操作者及目标角色锁、角色 Grant、主体锁、Assignment 锁，最后才调用 `protectedWrite`。
- `R2dbcNewRbacDelegatedManagementEvidenceProvider.lockDelegationPrincipals` 对操作者与目标 USER ID 去重并升序排列，逐一调用 `subjectRegistry.lockActiveSubjectForAssignment`；该方法要求同一 REPEATABLE_READ 事务，目标主体缺失、停用或 Membership 无效会在写入前失败。
- 因此委派路径不是绕过主体锁；资格锁在 BatchFence 事务中发生于最终低层 `assignRole/revokeRole` 之前。上一节“委派应用服务自身不锁主体”的表述应理解为锁被委托到 Fence，而不是缺少锁。
- 委派服务当前由内部配置注册，不接入 Controller/HTTP 路由；其存在不等于租户委派功能已对外启用。PEP 仍 OFF。

### 低层写仓储当前可确认的生产调用边界

- 普通 `assignRole/revokeRole`：已直接确认的生产调用者是普通 `NewRbacRoleAssignmentApplicationService` 和委派 `NewRbacDelegatedRoleAssignmentApplicationService`；委派写操作由上述 BatchFence 提供主体锁。
- `lockSubjectRoleDefinitions/revokeAllActiveAssignments`：生产用户删除及成员恢复生命周期由 `AdminServiceImpl` 编排，负责在 USER/Membership 生命周期变更前锁定角色定义、在 SubjectRevision 递增后撤销当前租户主体指派。
- `saveGrant/revokeGrant`：由 `NewRbacTenantRoleGrantManagementApplicationService` 在自己的 `BatchFence.inTransaction/execute` 受保护写回调内调用；不是普通 Assignment 写入口。
- `createRoleDefinition/updateRoleDefinition`：由租户角色创建/更新应用服务在各自 BatchFence 受保护写回调内调用。
- `NewRbacDelegatedManagementConfiguration` 以主 `transactionManager` 装配委派 Fence、EvidenceProvider 和 ApplicationService。默认 Grant Evaluator 为保守实现，不能因 Bean 装配自动得到 PERMIT。
- 本轮代码搜索服务对方法名查询未返回结果，且全量抓取 522 个 system 主 Java 文件超出单轮工具调用上限；因此上述是逐文件已确认的主要调用链，不宣称完成了全仓库所有 Java/Kotlin/反射/测试/Job/迁移调用点穷举。

### 架构约束与当前缺口

- 仓储接口 Javadoc 已写明 `assignRole/revokeRole` 必须在主体资格锁之后同一事务执行；`lockSubjectRoleDefinitions/revokeAllActiveAssignments` 也注明了调用来源和顺序。
- 但 Javadoc 不是编译期约束，无法阻止未来 Controller、Job、Scheduler 或其他 Service 直接注入接口并调用低层写方法。
- 本轮没有确认到针对 `NewRbacAuthorizationCommandRepository` 注入点/方法调用者的专门架构测试。由于调用者全仓扫描未穷尽，这一项标记为 `ARCHITECTURE_GUARD_NOT_VERIFIED`，不写成“当前存在越权调用”或“已证明没有旁路”。
- 建议的最小架构守卫应按 method-level allowlist 而非 package-wide allowlist：
  1. `assignRole/revokeRole` 仅允许普通 Assignment ApplicationService 与委派 Assignment ApplicationService 调用；
  2. `lockSubjectRoleDefinitions/revokeAllActiveAssignments` 仅允许 AdminService 生命周期编排调用；
  3. `saveGrant/revokeGrant` 仅允许 TenantRoleGrantManagementApplicationService 调用；
  4. `createRoleDefinition/updateRoleDefinition` 仅允许对应 TenantRoleCreation/Update ApplicationService 调用；
  5. 测试代码可在单独规则中白名单，不得放宽生产代码规则。
- 守卫应扫描编译后的字节码调用关系或采用 ArchUnit method-call rules；不能只 grep 源码，因为方法引用、静态导入和间接包装会漏检。新增规则应加入独立 CI step，前置步骤失败时仍按 workflow 规则运行。

### 本轮结论

- 普通和委派 Assignment 写路径都存在主体资格锁；委派路径通过 REPEATABLE_READ BatchFence + EvidenceProvider 锁操作者/目标主体，不是绕过锁。
- 低层 repository 的安全性仍依赖上层事务/主体锁合同；当前源码 Javadoc 有合同，但尚未验证专门架构守卫。
- 未发现已证实的生产越权调用者；但全仓调用者穷举未完成，不作无旁路保证。
- 普通 assign/revoke 与真实 AdminService 删除/恢复并发 PG IT 仍是下一项测试缺口；本轮不重复已有委派/USER 停用覆盖。

### 当前状态与执行边界

- Backend main：`bd2697e24860e1682b166746e64b338ec3879c23`；最新 Run `51654169810` 仍 queued/conclusion=null；open PR `[]`。
- Admin main：`c399a3c9ede73cff055a2807017ed39748dfbcf0`；最新 Run `51495946684` completed/failure；open PR `[]`。
- 本轮仅远程静态源码审查；未修改 Backend/Frontend 业务源码，未执行本地编译、单测、PostgreSQL IT、Frontend 检查或 E2E。
- 不 rerun queued Workflow，不制造新 Run；不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`ORDINARY_ASSIGN_REVOKE_SUBJECT_LOCKED_BY_APPLICATION_SERVICE / DELEGATED_ASSIGN_REVOKE_SUBJECT_LOCKED_BY_RR_BATCH_FENCE / GRANT_AND_ROLE_WRITES_USE_DEDICATED_BATCH_FENCES / REPOSITORY_JAVADOC_CONTRACT_PRESENT / ARCHITECTURE_GUARD_NOT_VERIFIED / FULL_CALLER_ENUMERATION_INCOMPLETE / LOCAL_NOT_RUN / HOSTED_NOT_PASSED / PEP_OFF`。


## 60. 2026-12-25 现有普通 RBAC 顺序单测与架构调用者守卫设施复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节修正第59节对测试设施的描述，并调查仓库中已有的架构守卫模式，避免重复建设或引入不必要依赖。

### 已存在的普通 Assignment ApplicationService 单测

- `onevue-system/src/test/java/com/onevue/system/authorization/rbac/NewRbacRoleAssignmentApplicationServiceTest.java` 已覆盖：
  - GLOBAL 角色指派要求可信管理员上下文；
  - TENANT 角色不能越过可信租户边界；
  - 正常指派严格按 `lockRoleForAssignment → lockActiveSubject → assignRole` 顺序；
  - RoleDefinition 锁失败时不访问 SubjectRegistry、不执行写入；
  - USER/Membership 主体资格锁失败时不执行指派写入；
  - 未注册主体类型拒绝写入；
  - 撤销按 `lockRoleForRevocation → lockActiveSubject → revokeRole` 顺序；
  - 主体失效时不执行撤销写入；
  - null command 不触达仓储。
- 这些测试直接用 Mockito 验证调用顺序和失败前置条件；它们是有价值的单元证据，不应再将“普通服务没有顺序单测”列为缺口。
- 但 Mockito 不验证 PostgreSQL 行锁持有时间、隔离级别、两个独立事务的阻塞/线性化、实际事务提交/回滚，也不覆盖真实 AdminService Membership 生命周期路径。因此第58/59节提出的真实 PG 双事务竞争缺口仍然成立。
- `NewRbacDelegatedRoleAssignmentApplicationServiceTest` 已验证委派 assign/update/revoke 写入必须处于 `authorizeAndExecute` 回调内；授权失败时不触达命令仓储。Fence 的真实主体锁和事务隔离另由 BatchFence/EvidenceProvider 及相关 PG IT 覆盖。

### 已有架构守卫模式：不需要新引入 ArchUnit

- Backend CI 的独立 `architecture-guards` job 已执行多个 Python 生产源码调用者守卫及回归测试，包括：
  - `verify-menu-permission-mount-callers.py`
  - `verify-role-menu-policy-snapshot-callers.py`
  - `verify-role-permission-write-callers.py)
  - 每个 guard 都有对应的 `scripts/architecture/tests/test_*.py`。
- `verify-role-permission-write-callers.py` 已提供成熟的本地模式：扫描所有 `src/main/java/**/*.java`，定位指定方法调用、限制唯一允许调用类、检查事务注解和调用顺序，并通过临时目录测试验证正常路径、旁路调用、跨行调用、SQL 直接写入及测试源码排除。
- `verify-role-menu-policy-snapshot-callers.py` 提供另一种服务引用 allowlist 模式：检查生产源码引用集合、唯一写调用者和调用次数。
- `onevue-system/pom.xml` 当前没有 ArchUnit 依赖；现有架构守卫均使用 Python 脚本并在 CI 独立 job 运行。当前不应为这一项直接增加 ArchUnit 依赖，也不应将“必须字节码扫描”写成唯一实现方案。
- 最小可行实现应沿用既有架构守卫设施：新增 `scripts/architecture/verify-new-rbac-command-repository-callers.py` 和配套 unittest，在全仓生产 Java 源码中识别 Repository 类型引用及写方法调用，按 method-level allowlist 校验调用者，并检测缺失/多余调用点。测试需覆盖多行链式调用、完整限定名、方法引用、未授权 Controller/Job/Service、允许调用者缺失、方法调用遗漏，以及测试目录排除。
- 现有守卫主要是源码模式匹配而非完整 Java 编译器 AST；新增守卫必须明确其解析边界，避免把注释/字符串中的方法名误判为真实调用，也不能因无法解析而静默放行。若源码扫描无法可靠处理方法引用或复杂表达式，应在评估后选择 JavaParser/编译器 AST 或字节码补强，而不是先引入新依赖。
- 当前 CI workflow 的 `architecture-guards` job 已为每个 guard/test 使用独立 `if: ${{ !cancelled() }}` step，并将诊断日志收集在 job 末尾；新增 RBAC guard 应作为独立 step 加入同一 job，并把日志加入 artifact 与 Step Summary 清单。

### 现有 CI 证据复核

- Backend Run `51654169810`：HEAD 仍为 `bd2697e24860e1682b166746e64b338ec3879c23`，workflow status `queued`、conclusion=null；Architecture and authorization source guards Job 已 completed/failure，另外 4 个 Job 仍 queued。
- Workflow 文件当前已存在多个独立源码守卫步骤；本轮读取的 workflow blob SHA 为 `c56bd1238b8c60e9b0dc59b9698a274c18d24915`。没有 RBAC CommandRepository 专项调用者 guard step。
- Admin Frontend Run `51495946684`：HEAD `c399a3c9ede73cff055a2807017ed39748dfbcf0`，completed/failure；Typecheck/build、Admin page standard unit tests、Changed admin page standard 均 failure；两个 authenticated E2E skipped。
- Backend/Admin 当前 open PR 均为 0。没有 rerun queued Workflow，没有制造新 Run。

### 修正后的缺口清单

1. 普通 Assignment 的调用顺序单测已存在；缺口改为普通 assign/revoke 与真实 `AdminServiceImpl.deleteUser` 的双事务 PostgreSQL 交错。
2. 普通 assign/revoke 与真实 `AdminServiceImpl.addUserToCurrentTenant` Membership 恢复流程的双事务竞争仍待覆盖。
3. 缺少 New RBAC CommandRepository 方法级生产调用者架构守卫；应复用 Python architecture guard + unittest + workflow 独立 step。
4. 全仓所有生产调用者仍未完成人工/自动穷举；本轮不能据此证明没有旁路。
5. Backend Hosted Guard 已 failure，失败根因日志仍未取得；不能将其他 queued jobs 视为通过。Frontend 最新失败日志仍不可读，根因未确认。

### 本轮执行边界

- 本轮读取普通 Assignment 单测、委派 Assignment 单测、Repository 接口、system Maven POM、Backend CI workflow、现有角色权限调用者 guard 及其测试。
- 仅远程静态审查；没有修改 Backend/Frontend 业务源码或架构脚本；未运行 Python unittest、Java 编译、普通单测、PostgreSQL IT、Frontend typecheck/build 或 E2E。
- 不 rerun queued Workflow，不制造新 Run；不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`ORDINARY_ASSIGNMENT_ORDER_UNIT_TESTS_PRESENT / DELEGATED_CALLBACK_UNIT_TESTS_PRESENT / REAL_ADMIN_MEMBERSHIP_LIFECYCLE_PG_RACE_GAP / REPOSITORY_METHOD_CALLER_ARCHITECTURE_GUARD_MISSING / EXISTING_PYTHON_GUARD_PATTERN_REUSABLE / BACKEND_HOSTED_GUARD_FAILURE_AND_OTHER_JOBS_QUEUED / FRONTEND_HOSTED_FAILURE / LOCAL_NOT_RUN / PEP_OFF`。


## 61. 2026-12-25 既有直接撤销/删除 PostgreSQL 竞争测试的真实调用边界复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节进一步检查第58–60节所述普通 Assignment 与 Membership 生命周期并发缺口，重点核对之前可能遗漏的 `NewRbacDirectRoleRevocationSubjectDeletionPostgresIT`。

### 新发现：存在普通 revoke 与 USER 删除的真实 PostgreSQL 双事务竞争测试

- `NewRbacDirectRoleRevocationSubjectDeletionPostgresIT.directRevocationWaitsForUserDeletionAndCannotMutateMissingSubject` 创建真实 PostgreSQL 两个事务：
  - 删除侧事务先锁 RoleDefinition、USER、Membership，递增 SubjectRevision，删除 Membership 和 USER，然后持锁等待测试释放；
  - 撤销侧调用真实 `NewRbacRoleAssignmentApplicationService.revoke`，并通过独立事务运行；
  - 测试使用 `pg_backend_pid()` 与 `pg_blocking_pids()` 确认 revoke 确实阻塞于删除事务持有的 USER 行锁；
  - 删除提交后，revoke 必须因 USER 主体不存在/已删除而失败；
  - 最终断言 USER/Membership 已删除、Assignment 仍 ACTIVE、SubjectRevision 只递增一次、Subject Outbox 未新增。
- 这是一项有价值的真实 PostgreSQL 竞争测试，证明普通 revoke 能在 USER 删除先赢时 fail closed；此前第58–60节未把该用例列为明确证据，现予补记。
- 但删除侧通过测试私有 SQL helper 组合 RoleDefinition/USER/Membership 锁、revision bump、Membership/USER delete；没有调用真实 `AdminServiceImpl.deleteUser`，也未覆盖生产 AdminService 的 Assignment 批量撤销、auth_version Outbox 和最后 Membership 删除编排。因此它不能替代真实 AdminService 端到端竞争测试。

### 其他相邻测试的准确边界

- `NewRbacRoleRevocationConcurrencyPostgresIT.concurrentRevocationsWithSameExpectedRevisionHaveOneWinnerAndRollbackLoserRevision` 覆盖相同 expected revision 的并发撤销竞争及失败方 revision 回滚；它验证 revoke/revoke，不验证 Membership 生命周期。
- `AdminServiceCrossTenantDeleteRacePostgresIT` 直接调用真实 `AdminService.deleteUser`，覆盖资料更新/删除、重复 Membership 删除、两个租户并发删除最后 Membership 等，但未与普通 New RBAC assign/revoke 同时交错。
- `AdminServiceTenantLifecyclePostgresIT.reactivatedMemberCanReceiveANewExplicitRbacAssignmentAfterRestoreCommits` 在真实恢复事务提交后再调用真实 Assignment ApplicationService 显式指派；这是顺序验收，不是并发交错。
- 同文件中的 `durableBackfillRunAndRealMembershipReactivationSerializeWithoutDeadlock` 覆盖 Backfill 与真实 Membership 恢复并发；对本轮 RBAC Assignment 生命周期竞争问题没有直接替代作用，且 Backfill 不得在当前开发验收中主动执行。
- 因此真实并发覆盖应精确表述为：
  1. 普通 revoke vs 测试 SQL 模拟 USER/Membership 删除：已有真实 PG 双事务测试；
  2. 普通 revoke vs 真实 `AdminServiceImpl.deleteUser`：仍缺；
  3. 普通 assign vs 真实 `AdminServiceImpl.deleteUser`：仍缺；
  4. 普通 assign/revoke vs 真实 `AdminServiceImpl.addUserToCurrentTenant` 恢复：仍缺；
  5. 删除/恢复路径完整验证 Membership、Assignment、SubjectRevision、New RBAC Outbox、auth_version Outbox 的合法串行结果与无部分提交：仍缺。
- 不应将第1项重复登记为完全没有测试；也不应把第1项扩张解释为真实 AdminService 生命周期端到端已覆盖。

### 当前 CI 与仓库状态

- Backend main 仍为 `bd2697e24860e1682b166746e64b338ec3879c23`；最新 Run `51654169810` 状态 queued、conclusion=null；Architecture Guard Job `159667290922` failure，其余 4 个 Jobs queued。
- Admin main 仍为 `c399a3c9ede73cff055a2807017ed39748dfbcf0`；最新 Run `51495946684` completed/failure，3 个检查失败、2 个 E2E skipped。
- Backend/Admin open PR 均为 0。没有 rerun queued Workflow，没有制造新 Run。
- Backend check-run 详情 API 在当前 GitHub connector 下不允许读取；先前日志/annotations 仍不可用，因此 Guard failure 根因未确认。不得猜测失败原因。

### 本轮执行边界

- 本轮只读取现有 PostgreSQL IT 源码和 GitHub Actions 状态；没有修改 Backend/Frontend 业务源码或测试源码。
- 未运行本地 Java/Python 测试、PostgreSQL IT、Frontend 检查或 E2E；源码存在不等于测试已执行。
- 不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`REAL_PG_REVOKE_VS_SQL_SIMULATED_USER_DELETE_TEST_PRESENT / REAL_ADMIN_DELETE_VS_ASSIGN_REVOKE_RACE_GAP / REAL_ADMIN_REACTIVATION_VS_ASSIGN_REVOKE_RACE_GAP / REAL_ADMIN_FULL_OUTBOX_ATOMICITY_RACE_GAP / ARCHITECTURE_GUARD_NOT_IMPLEMENTED / HOSTED_BACKEND_GUARD_FAILURE_UNDIAGNOSED / FRONTEND_HOSTED_FAILURE / LOCAL_NOT_RUN / PEP_OFF`。


## 62. 2026-12-25 New RBAC CommandRepository 方法级调用白名单与现有 Python 守卫扫描边界

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节基于完整读取现有角色权限关系守卫、对应 unittest、Backend workflow guard job、New RBAC CommandRepository 端口及主要生产调用服务，细化新增守卫的最小范围。

### 已确认的生产写方法与调用者

Command Port：`onevue-system/src/main/java/com/onevue/system/authorization/rbac/NewRbacAuthorizationCommandRepository.java`；R2DBC 实现：`R2dbcNewRbacAuthorizationCommandRepository.java`。应按方法名而非仅按 Repository 类型做 allowlist：

| Command 方法 | 唯一预期生产调用者 | 责任边界 |
|---|---|---|
| `assignRole` | `NewRbacRoleAssignmentApplicationService` | 普通指派；先锁 RoleDefinition，再锁 USER/ACTIVE Membership |
| `revokeRole` | `NewRbacRoleAssignmentApplicationService` | 普通撤销；先锁 RoleDefinition，再锁 USER/ACTIVE Membership |
| `createRoleDefinition` | `NewRbacTenantRoleCreationApplicationService` | 角色定义创建；由专用 BatchFence 授权编排 |
| `updateRoleDefinition` | `NewRbacTenantRoleUpdateApplicationService` | 角色定义更新；由专用 BatchFence 授权编排 |
| `saveGrant` | `NewRbacTenantRoleGrantManagementApplicationService` | Grant 写入；由专用 BatchFence 授权编排 |
| `revokeGrant` | `NewRbacTenantRoleGrantManagementApplicationService` | Grant 撤销；由专用 BatchFence 授权编排 |
| `lockSubjectRoleDefinitions` | `AdminServiceImpl` | 用户删除前预锁现有角色定义 |
| `revokeAllActiveAssignments` | `AdminServiceImpl` | 用户删除路径在 SubjectRevision 递增后批量撤销 |

`lockRoleForAssignment`、`lockRoleForRevocation` 是只读锁操作，不属于本轮写方法 allowlist；新增守卫仍可额外校验它们不被非预期调用者使用，但不得把只读方法误算作写入口。R2DBC Repository 实现类中的方法定义也不应被当作 Port 调用点。

### 现有守卫可复用的机制与不足

- `verify-role-permission-write-callers.py` 通过递归扫描 `src/main/java/**/*.java`，在完整文件上匹配换行可拆分的调用形式；按调用文件、方法体、事务注解和锁调用先后做检查。
- 对应 unittest 已覆盖合法调用者、生产旁路调用者、跨行调用、SQL DML 旁路、无调用点、测试目录排除等。
- `backend-ci.yml` 的 `architecture-guards` Job 已把 guard 与 unittest 分成独立 `if: !cancelled()` step，并把各自日志纳入 artifact 与 Step Summary；新增守卫应沿用这一结构，不需要新增 Job。
- 当前角色权限守卫直接对原始 Java 文本执行正则，没有先剥离注释、普通字符串、字符字面量与 Java text block。因而形如注释/字符串中的伪调用文本可能被误认为调用点；现有测试没有覆盖这类 false-positive。其方法声明定位也依赖简化正则，不是 Java AST。
- `verify-role-menu-policy-snapshot-callers.py` 的服务类型引用扫描同样是原始文本包含判断，可能把注释/字符串中的类型名当作引用。故新守卫不能简单复制其扫描策略并宣称语义级解析。
- 当前 workflow 的架构守卫步骤已经逐项独立运行并保存日志；但本次 Backend guard job 的日志下载仍返回 Azure `BlobNotFound`，artifact 列表为空，job steps 也为空，不能从现有 Run 还原失败步骤或根因。

### 新守卫建议的可执行设计

新增：
- `scripts/architecture/verify-new-rbac-command-repository-callers.py`
- `scripts/architecture/tests/test_verify_new_rbac_command_repository_callers.py`

最低要求：
1. 扫描所有生产 Java 文件，不以包名、目录名或文件名推断调用合法性；测试源码单独排除。
2. 先做轻量 Java lexical masking：保留换行与字符偏移，将 line/block comments、普通字符串、字符字面量、text blocks 的内容替换为空白；正确处理转义与 text block 结束定界。方法引用 `::method`、静态导入、完整限定名与跨行链式调用要么明确支持，要么对无法解析的写调用 fail closed。
3. 对 Repository Port 的注入/字段/构造器类型引用建立生产引用清单；只允许列出的应用服务引用 Port。实现类自身的 `implements NewRbacAuthorizationCommandRepository` 是定义关系，不是业务调用者；测试目录不参与生产 allowlist。
4. 对上表八个写/生命周期方法分别做 method-level caller allowlist，不能只按允许类放行整个文件；同一类其他方法、匿名类/lambda、内部类都应定位到真实最近方法声明。
5. 检查每个允许调用点至少落在预期应用服务方法内；普通 assign/revoke 需保留现有 RoleDefinition → SubjectRegistry(USER/Membership) → command 顺序要求。其余专用 BatchFence 的调用顺序由相应 ApplicationService/Fence 测试负责，守卫不得虚构不在同一方法体内的锁调用。
6. 对缺少预期调用点、意外新增调用点、允许调用者丢失 Port 引用、未授权 Controller/Job/Service 调用、直接引用 R2DBC 实现类绕过 Port 等情况失败。
7. 配套 unittest 覆盖：注释伪调用、字符串伪调用、字符字面量、text block、跨行调用、方法引用、静态导入、完整限定名、同一允许类错误方法调用、匿名/内部类、未授权生产类、测试目录排除、缺失调用点、重复调用点、Port 实现定义不误报。
8. 轻量词法扫描无法可靠区分所有 Java 语法时，不得静默放行；应输出文件与行号并 fail closed，必要时再评估 JavaParser/编译 AST。当前不建议仅为此引入 ArchUnit。

### 本轮 CI 复核

- Backend main 仍为 `bd2697e24860e1682b166746e64b338ec3879c23`；Run `51654169810` 仍 queued/conclusion=null；Architecture Guard Job `159667290922` completed/failure，其余四个 Job queued。
- 尝试重新获取该 Job 日志，仍返回 Azure `BlobNotFound`；artifact 查询返回空；steps 查询返回空。Guard 失败根因仍为 `UNDIAGNOSED`。
- Admin main 仍为 `c399a3c9ede73cff055a2807017ed39748dfbcf0`；Run `51495946684` completed/failure，三个检查失败，两个 E2E skipped。
- 本轮没有 rerun queued workflow、没有触发新 run、没有修改 Backend/Frontend 代码，也没有执行任何本地测试。

状态：`NEW_RBAC_METHOD_ALLOWLIST_DEFINED / EXISTING_PYTHON_GUARD_HAS_RAW_TEXT_FALSE_POSITIVE_RISK / GUARD_TEST_MATRIX_DEFINED / WORKFLOW_STEP_AND_ARTIFACT_PATTERN_CONFIRMED / HOSTED_GUARD_FAILURE_LOG_UNAVAILABLE / LOCAL_NOT_RUN / PEP_OFF`。


## 63. 2026-12-25 New RBAC 守卫方法归属模型修正与旧守卫词法误判验证

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节继续核对第62节的 allowlist 细节，并对现有 Python guard 实现逐函数审查，修正方法级归属设计。

### 第62节 allowlist 的必要修正：AdminService 调用位于专用 helper

- `AdminServiceImpl` 并非直接在 `deleteUser` 方法体中调用两个 Command Port 方法。
- `lockSubjectRoleDefinitions` 的实际 Port 调用位于私有 helper `requireNewRbacRoleDefinitionLocks(long tenantId, Long userId)`。
- `revokeAllActiveAssignments` 的实际 Port 调用位于私有 helper `requireNewRbacAssignmentRevocation(long tenantId, Long userId)`。
- 业务删除链路再调用上述 helper：先锁 RoleDefinition；在主体 revision 更新后撤销全部 ACTIVE Assignment。
- 因此方法级 allowlist 必须写成：
  - `lockSubjectRoleDefinitions` → `AdminServiceImpl.requireNewRbacRoleDefinitionLocks`
  - `revokeAllActiveAssignments` → `AdminServiceImpl.requireNewRbacAssignmentRevocation`
  而不是将调用点错误地归属到 `deleteUser`。此外需单独验证两个 helper 的调用者只来自预期生命周期编排路径，避免 helper 被任意业务流程复用。
- 普通 assign/revoke 的 Port 调用确实分别位于 `NewRbacRoleAssignmentApplicationService.assign` 与 `revoke`；Grant 写入位于 Grant Management 的 `save` 与 `revoke`；角色定义写入分别位于 Creation 的 `create` 与 Update 的 `update`。上述调用均在 Reactor lambda / Supplier 内，因此方法体定位必须正确跨越 lambda 的嵌套大括号。

### 现有 role-permission guard 的具体词法缺陷（源码已核对）

文件：`scripts/architecture/verify-role-permission-write-callers.py`。

1. `MUTATION_PATTERN` 和 `SQL_MUTATION_PATTERN` 在原始源码文本上扫描，没有先忽略 Java comments、字符串、字符字面量、text blocks。注释或普通字符串内的 `.insertRolePermission(`、`DELETE FROM onevue_role_permission` 都可能触发伪调用。
2. `method_body` 直接对原始文本统计 `{` / `}`。字符串、字符字面量、注释、text block 内的大括号会改变深度；若源码含 JSON、SQL/模板文本或示例代码，可能提前结束或延长方法范围。
3. `METHOD_PATTERN` 只识别简化的 public/protected/private 方法声明；无法完整表达 Java 类型语法、注解/泛型/多行声明、构造器、接口默认方法、记录类方法等。守卫可能无法识别真实 owner，并将其报告为 outside recognized method。
4. 目前 `annotations` 通过前一方法结束位置到当前声明起点的整段文本查找 `@Transactional`。类级注解、字段初始化器或其他声明间文本可能污染判断；必须限定到当前方法声明前连续注解区域，并区分方法级与类级事务。
5. 当前 unittest 虽覆盖跨行调用和 SQL quoted identifier，但没有覆盖 Java 注释/普通字符串/text block 伪调用、字符字面量大括号、嵌套匿名类/内部类方法归属、静态导入与方法引用。其测试名称不能被误解为完整词法准确性证明。

### 新守卫的建议解析分层（不引入 ArchUnit）

- 第一层：Java lexical masking，逐字符状态机识别普通代码、行注释、块注释、字符串、字符字面量、text block；正确处理反斜杠转义和 text block 定界；保留原长度、换行及偏移，使诊断行号准确。
- 第二层：在 masked source 上识别类/接口/record/enum 声明、方法声明与方法体大括号；嵌套类/匿名类要建立嵌套范围，lambda 不创建 Java method owner，但其调用归属外层方法。
- 第三层：识别 Port 类型引用和调用点；处理字段/构造器注入、跨行链式调用、完整限定名、静态导入、方法引用。对于无法可靠归属的候选写调用输出路径/行号并 fail closed。
- 第四层：按 method-level allowlist 验证唯一调用者和精确调用次数；检查 Port 实现类只负责实现，不将方法定义误算为 Port 调用；直接注入 `R2dbcNewRbacAuthorizationCommandRepository` 应单独禁止。
- 第五层：检查 AdminService 两个 helper 的上游调用者约束，以及普通 assign/revoke 方法内 RoleDefinition → SubjectRegistry → write 的顺序。Grant/RoleDefinition BatchFence 调用的 Fence 约束不应被错误地用普通 assign/revoke 的方法内锁顺序套用。

### 必须新增的回归测试补充

在第62节测试矩阵上再增加：
- 注释中的伪方法调用和伪 SQL DML 不触发；
- 普通字符串、字符字面量、Java text block 内的伪调用不触发；
- 注释/字符串/text block 中的大括号不影响真实方法体边界；
- 类级 `@Transactional` 不应冒充方法级注解（若策略要求方法级事务）；无关方法上的注解不应被借用；
- Reactor lambda 内的调用正确归属外层方法；
- 匿名类/内部类中同名方法调用不得错误归属外层 allowlisted 方法；
- `this.commands::assignRole`、静态导入和完整限定名按明确策略识别；不支持的形式必须显式失败而非漏过；
- AdminService helper 的唯一调用者与生命周期路径约束；
- 生产 Port 旁路引用 R2DBC 实现类失败，Repository 实现的 `implements` 不误报。

### 本轮执行边界

- 仅远程读取并审查 Backend 生产源码、现有 Python guard、unittest 和 workflow；没有改动 Backend/Frontend 源码。
- 未运行 Python unittest、Java 编译、PostgreSQL IT、Frontend typecheck/build 或 E2E；不声称测试通过。
- 当前 Backend main、Admin main 与第62节记录的 SHA 未变化；没有触发新 workflow 或 rerun queued run。
- 不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`ADMIN_HELPER_METHOD_ALLOWLIST_CORRECTED / EXISTING_GUARD_LEXICAL_FALSE_POSITIVE_AND_METHOD_BOUNDARY_RISK_CONFIRMED / NEW_GUARD_PARSER_LAYERS_SPECIFIED / LOCAL_NOT_RUN / PEP_OFF`。


## 64. 2026-12-25 真实 AdminService 生命周期与 New RBAC Assignment 并发 IT 复用方案

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本节精读现有 PostgreSQL IT 的测试配置、真实服务调用、事务与 Outbox 断言，确定新增并发覆盖应复用的夹具和不可复用的模拟探针边界。

### 已确认可复用的真实生命周期测试设施

1. `AdminServiceTenantLifecyclePostgresIT.TestConfig`：
   - 使用真实 `ONEVUE_IT_DB_URL`、app/admin 独立 DB 用户连接；
   - `transactionManager` 是 app ConnectionFactory 对应的 `R2dbcTransactionManager`；
   - 注册真实 `R2dbcMembershipLifecycleAdapter`、`R2dbcMembershipCreationAdapter`、`R2dbcNewRbacSubjectRevisionWriter`、`R2dbcNewRbacAuthorizationCommandRepository` 和 `AuthVersionOutboxProducer`；
   - `AdminServiceImpl` 由真实 DatabaseClient、真实 UserRepository、UserTenantRepository、Membership Port、New RBAC Command Port 构造；若干与目标路径无关的 Office/Employee/Legacy 依赖为 Mockito mock。
2. 该类已有 `reactivatingMembershipResetsMemberRoleAndRevokesLegacyAndNewRbacAssignments`，真实调用 `AdminService.addUserToCurrentTenant`，断言恢复后 Membership ACTIVE、角色重置为 MEMBER、legacy 角色清空、New RBAC Assignment 变为 REVOKED、auth_version/revision/Outbox 原子变化。
3. `membershipOutboxFailureRollsBackMembershipAndNewRbacRevision` 已通过 PostgreSQL trigger 注入 auth-version Outbox 失败，验证 Membership、auth_version、New RBAC revision 和 Outbox 一起回滚。
4. `reactivatedMemberCanReceiveANewExplicitRbacAssignmentAfterRestoreCommits` 在恢复事务提交后，再用真实 `NewRbacRoleAssignmentApplicationService.assign` + 同一 app DatabaseClient/transactionManager 指派角色；验证 revision 递增、Assignment ACTIVE、`ROLE_ASSIGNMENT_CHANGED` Outbox 正确。它是串行顺序测试，不是并发竞争。
5. `AdminServiceCrossTenantDeleteRacePostgresIT` 通过 `RealRepositoryConfig` 将 UserRepository、UserTenantRepository 和 AuthVersionOutboxProducer 替换为真实实现，真实调用 `AdminService.deleteUser`；用两个独立 TransactionalOperator、`pg_backend_pid()` 和 Sinks barrier 证明不同连接参与并发。该测试配置复用 `AdminServiceRoleIsolationIT.TestConfig`，而非 TenantLifecycle TestConfig。
6. `NewRbacDirectRoleRevocationSubjectDeletionPostgresIT` 使用独立连接池、双事务、CountDownLatch 和 `pg_blocking_pids`，但删除事务由测试私有 SQL helper 模拟，不调用真实 `AdminServiceImpl.deleteUser`；仅可复用双连接阻塞观测模式，不能把它算作真实生命周期覆盖。

### 最小新增测试位置与依赖建议

优先新增独立类：
`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceNewRbacLifecycleAssignmentConcurrencyPostgresIT.java`

- 与 `AdminServiceTenantLifecyclePostgresIT` 同 package，可复用其 package-visible `TestConfig`；但需确认 Spring 测试上下文按类加载时无 Bean 冲突。
- 注入真实 `AdminService`、`appDatabaseClient`、`transactionManager`；测试内用同一 app DatabaseClient 创建真实 `NewRbacRoleAssignmentApplicationService`（真实 CommandRepository + SubjectRegistry）。
- 每个竞争方必须在独立 TransactionalOperator/独立 PostgreSQL backend connection 中运行；先记录 PID，再通过 Sinks/CountDownLatch 建立确定性屏障。不可用固定 sleep 代替同步屏障。
- Assignment ApplicationService 直接实例化时其 `@Transactional` 注解不会自动代理；测试必须明确用与生产相同的主 `transactionManager` 包裹 `assign/revoke`。AdminService 则需确认 TestConfig 返回对象是否经 Spring AOP 代理；若测试显式包裹事务，需避免意外双层事务造成与生产语义不一致，并在断言中检查连接 PID/事务边界。
- 为触发真实删除的最后成员路径，夹具必须保证目标用户仅有待删除租户的 ACTIVE Membership；如保留第二个 Membership，`deleteUser` 只删除一个租户 Membership，不会删除 USER 主体。
- 创建角色定义、ACTIVE Membership、SubjectRevision 和 ACTIVE Assignment，记录初始 auth_version、revision、两类 Outbox 计数；所有夹具先登记清理清单再执行 INSERT。

### 必须覆盖的并发矩阵（不以已有测试重复计数）

| 竞争场景 | 当前已有证据 | 新增验收目标 |
|---|---|---|
| 普通 assign vs 真实 `AdminService.deleteUser` | 无；既有 assignment fence 测试不是 deleteUser | 双向锁先后、最终无 ACTIVE 孤儿授权、revision/Outbox 原子一致 |
| 普通 revoke vs 真实 `AdminService.deleteUser` | 仅测试 SQL 模拟删除与 revoke 的竞争 | 真实 deleteUser 路径、两个执行顺序、无部分提交 |
| 普通 assign vs 真实 `AdminService.addUserToCurrentTenant` 恢复 | 仅恢复提交后再 assign 的串行测试 | 恢复先行与 assign 先行两种事务顺序 |
| 普通 revoke vs 真实 Membership 恢复 | 无 | 撤销/恢复两种事务顺序；不得复活已撤销 Assignment |
| 恢复失败原子性 | 已有 auth-version Outbox 故障回滚测试 | 并发阻塞后失败时另一事务结果正确，检查两类 Outbox 和所有状态 |

### 双向顺序的可判定结果

- Delete 事务先取得 USER/Membership 锁：assign/revoke 必须等待；delete 提交后，后续主体资格检查必须拒绝；不得新增 Assignment、SubjectRevision 或 Subject Outbox。删除自身的 SubjectRevision 与 auth-version Outbox 依生产规则保留。
- Assign 事务先取得 USER/Membership 锁并持有到提交：delete 必须等待；assign 提交后 delete 继续，最终真实删除流程撤销该 ACTIVE Assignment、更新 SubjectRevision，并写入同事务 Outbox；不能留下 ACTIVE Assignment。
- Revoke 事务先提交：delete 随后不得重复撤销、重复递增 revision 或重复写撤销事件；若生产路径定义为按当前 ACTIVE 集合撤销，应断言唯一合法事件数量。
- Restore 事务先提交：随后 assign 可作为显式新授权成功；历史 Assignment 仍应为 REVOKED，不能因恢复自动变回 ACTIVE。
- Assign/Revoke 先取得 USER/Membership 锁：恢复必须等待并按串行顺序继续；恢复路径应撤销历史 ACTIVE Assignment，最终状态以恢复策略为准，不能把先前指派当作恢复后自动授权。
- 注入任一 New RBAC Outbox 或 auth-version Outbox 失败时，失败事务内的 Membership/Assignment/SubjectRevision/Outbox 必须整体回滚；竞争事务只能观察到已提交状态，不得观察到半套数据。

### 重要实现风险

- 当前 `AdminServiceTenantLifecyclePostgresIT.TestConfig` 对 `RoleMenuDataPolicyBindingSnapshotService`、Menu Repository 和部分非目标服务使用 mock；测试必须断言目标 User/Membership/Command Repository/Outbox 都是真实 bean，不能仅依赖类名或配置声明。
- 既有 `AdminServiceCrossTenantDeleteRacePostgresIT` 的 `RealRepositoryConfig` 真实化了 UserRepository、UserTenantRepository 和 Outbox Producer，但需要继续核对其基础 TestConfig 对 New RBAC CommandRepository、MembershipLifecyclePort、SubjectRevisionWriter 的注册，避免目标路径实际落入 mock。
- 现有直接 revoke/delete IT 断言删除后 Assignment 仍 ACTIVE，因为其 SQL 模拟删除 helper没有执行生产的 `revokeAllActiveAssignments`；该结果不能作为生产 deleteUser 最终状态的预期。
- 现有 restore IT 已经在恢复后执行真实 assign；新增测试重点必须是事务交错与锁等待，而非重复写一条顺序测试。
- 不主动调用 Backfill；测试数据库准备只使用显式夹具，不启动 Outbox Worker；PEP 保持 OFF。

### 当前 CI 证据刷新

- Backend main 仍为 `bd2697e24860e1682b166746e64b338ec3879c23`；最近五个 `backend-ci` Run 均为 `queued`，其中最新 Run `51654169810` 的 Guard Job `159667290922` 已 failure，其他四个 Job queued。
- 最新 Guard Job 日志读取再次失败，连接返回 Azure `BlobNotFound`；不能据此确定 guard 的具体失败命令或 Runner 状态。
- Admin main 仍为 `c399a3c9ede73cff055a2807017ed39748dfbcf0`；最新 Run `51495946684` 仍为 completed/failure。
- Backend/Admin open PR 均为 0；没有 rerun 或新建 workflow run。

### 本轮执行边界

- 仅远程读取并审查现有 PostgreSQL IT、测试 Spring 配置和 GitHub Actions 状态；没有修改 Backend/Frontend 业务源码或测试源码。
- 未执行本地测试、PostgreSQL IT、Java 编译、Frontend typecheck/build 或 E2E；所有新增测试场景均为待实现设计，不得标为通过。
- 不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`REAL_LIFECYCLE_FIXTURE_REUSE_CONFIRMED / NEW_ASSIGNMENT_LIFECYCLE_RACE_IT_DESIGN_READY / LOCAL_NOT_RUN / HOSTED_CI_BACKLOG_UNDIAGNOSED / PEP_OFF`。


## 65. 2026-12-25 Backend Actions 队列积压与 self-hosted Runner 可观测边界复核

本节基于最新 GitHub Actions REST 可读数据与 Backend workflow 源码复核，不将队列现象误判为 Runner 离线，也不通过重复触发制造更多排队任务。

### 当前主线与最近运行状态

- Backend `main`：`bd2697e24860e1682b166746e64b338ec3879c23`。
- Admin Frontend `main`：`c399a3c9ede73cff055a2807017ed39748dfbcf0`。
- Backend 最近 10 个 workflow runs（Run #15642 至 #15651）全部为 `queued`、`conclusion=null`；最新 Run `51654169810` / #15651 对应当前 main SHA。
- 最新 Run 的 jobs：
  - `Architecture and authorization source guards`（Job `159667290922`）：completed / failure。
  - `Linux Java 25 compile and architecture checks (Docker on Mac)`（Job `159667290493`）：queued。
  - `Unit tests`（Job `159667290766`）：queued。
  - `PostgreSQL integration tests`（Job `159667290917`）：queued。
  - `Alert adapter security smoke`（Job `159667290951`）：queued。
- 最新 Frontend Run `51495946684` / #4072：completed / failure。
- Backend 与 Admin main refs 未变化；当前仍没有可供复核/验收的 open PR。

### workflow 配置可直接证明的执行路由

Backend `.github/workflows/backend-ci.yml` 当前明确配置：
- `architecture-guards` 使用 `ubuntu-latest`。
- `linux-compile`、`unit`、`postgres-integration`、`alert-channel` 均使用标签 `[self-hosted, macOS, ARM64, onevue-mac]`。
- concurrency group 按 `ref + SHA + event` 隔离，`cancel-in-progress: false`，因此不同 SHA/event 的运行不会互相替代或自动取消。
- `workflow_dispatch` 要求 `expected_sha`，但它不是 Runner 可用性的修复机制；当前不应为了重试而手动再触发一批工作流。

由此可确认：最新 Run 中四个 queued job 对应专用 Mac self-hosted Runner 执行池；Ubuntu 架构守卫已独立启动并失败。不能把 Ubuntu Guard failure 与 Mac Runner 排队混成一个根因。

### Runner 状态为何仍未定论

- 最新 Job 查询未返回有效的 `runner_id`、`runner_name`、steps；queued jobs 没有开始时间。
- GitHub Connector 的通用 fetch 对仓库 `/actions/runners` endpoint 返回 endpoint-not-allowed；不能从当前连接读取 Runner registration/online/busy/last-seen 信息。
- Job logs 对 Guard failure 仍返回 Azure `BlobNotFound`；workflow run artifacts 列表为空，无法恢复具体失败 step 的输出。
- 因此状态应记录为：
  - Mac jobs：`QUEUED_NO_RUNNER_ASSIGNMENT_OBSERVED`；
  - Runner online/offline/busy：`NOT_VERIFIED`；
  - Guard failure root cause：`UNDIAGNOSED_LOG_UNAVAILABLE`。
- 不得推断 Runner 已离线、被删除、权限错误或容量不足；这些都需要 Runner 管理端观测或管理员侧证据。

### 不应采取的错误修复

1. 不要将四个 Mac jobs 全部改成 `ubuntu-latest`：这会绕过用户要求的 Mac mini ARM64 + Docker Desktop/Linux ARM64 验收目标，且无法替代真实 Mac 环境。
2. 不要取消旧 SHA 的 queued runs：用户要求每个待验收 SHA 有独立证据；除非明确建立可审计的过期任务取消策略，否则不能静默丢弃。
3. 不要重复 dispatch 或 rerun：这只会扩大队列，不会恢复 Runner 注册或诊断 Guard failure。
4. 不要将 Guard failure 标为 Runner 问题：Guard 使用 GitHub-hosted Ubuntu，必须先取得其实际日志。
5. 不要把 workflow queued 解释为测试已运行或通过。

### 下一步可执行的恢复顺序

1. 由有仓库 Runner 管理权限的操作者，在 GitHub Settings → Actions → Runners 核对 `onevue-mac` Runner 的 Online/Idle/Busy 状态、最近心跳、标签、Runner group 仓库授权和并发上限；记录截图/导出信息与时间。
2. 若 Runner Online/Idle 但 jobs 仍不分配，检查 Runner group access、标签精确匹配、组织/仓库并发额度及排队限制；若 Offline，恢复本机 runner service 和 Docker Desktop，再观察一个既有 queued job 是否被接手，不新建 run。
3. 对 Guard Job，优先在 GitHub Actions 页面打开 Job 的具体失败 step 和 annotations；若 GitHub 页面也无法取日志，则从 workflow 的 Step Summary/artifact 恢复。当前 artifact 为 0，因此需要管理员确认 GitHub Actions 日志保留/存储服务状态，不能猜测源码 guard 哪条失败。
4. Guard 根因确认后先修复具体失败项，再在可执行本地工作区运行对应 Python unittest；随后仅对修复提交的确切 SHA 运行完整 local + GitHub 验收。
5. 恢复后仍需处理历史 queued backlog：先建立每个 SHA 的有效性/是否仍需验收判定与审计记录，再按用户确认的保留策略处理，不直接批量取消。

### 本轮执行边界

- 已重新读取 Backend/Admin main refs、最近 Actions runs、最新 Backend jobs 和 Backend workflow 文件。
- 只完成远程状态与 workflow 静态复核；未访问 Runner 管理端、未运行本地测试、未修改 Backend/Admin 源码。
- 没有 rerun、dispatch、取消任何 workflow；不合并、不部署、不执行 Backfill、不启用 Outbox Worker；PEP OFF。

状态：`BACKEND_RUN_QUEUE_BACKLOG_CONFIRMED / MAC_RUNNER_ASSIGNMENT_NOT_OBSERVED / RUNNER_HEALTH_NOT_VERIFIED / UBUNTU_GUARD_FAILURE_UNDIAGNOSED / NO_NEW_RUNS / LOCAL_NOT_RUN / PEP_OFF`。


## 66. 2026-12-25 Frontend Run #4072 Check Run 元数据与日志/annotations 访问边界复核

基线 Admin `main@c399a3c9ede73cff055a2807017ed39748dfbcf0`，Workflow Run `51495946684`，attempt 2。继续利用 Check Runs API 补足此前仅有 Job summary 的状态证据。

### Check Run 元数据补充

- Run #4072 的 5 个 check runs 均对应同一 HEAD SHA `c399a3c9ede73cff055a2807017ed39748dfbcf0`。
- `Typecheck and build`：check run `159632236235`，failure，annotations_count=1，job labels 为 `ubuntu-latest`，runner_id=0，runner_name 为空。
- `Admin page standard unit tests`：check run `159632238059`，failure，annotations_count=0；job payload 的 runner_id/runner_name 为空，steps=[]。
- `Changed admin page standard`：check run `159632238678`，failure，annotations_count=0；job payload 的 runner_id/runner_name 为空，steps=[]。
- 两个 authenticated E2E check runs 均为 skipped；标签是 `[self-hosted, macOS, ARM64, onevue-mac]`，runner_id/runner_name 为空，steps=[]。
- Typecheck check run 报告恰好 1 条 annotation，但当前 GitHub fetch connector 对 `/check-runs/{id}/annotations` 子资源拒绝访问（endpoint-not-allowed）；job logs 下载返回 Azure `BlobNotFound`。另外两个失败 check run 没有 annotations。
- Workflow run payload 显示 attempt 2、event=push、head_branch=main、head_sha 与 main 相同；没有关联 PR。

### 证据解释边界

- Frontend 三个失败 Job 的 status/conclusion 已确认；但 steps=[] 与 runner_id 空值不能直接证明命令执行过，也不能证明 job 没有被 Runner 接手。Typecheck 的 runner_id=0 也不是有效 runner 身份证据。
- Typecheck 有一条 annotation 只证明 GitHub Check Run 记录了一个 annotation；内容当前不可读取，不能推断具体 TS 错误、依赖错误或构建错误。
- Unit tests / Changed admin page standard 没有 annotations，不代表没有失败原因；日志不可读取仍是诊断阻塞。
- 两个 E2E skipped 不是通过，也不能以此判定 E2E 测试内容失败；它们未执行。
- 不能因 job 元数据异常而 rerun；先恢复 annotation/log 读取并确认实际失败步骤，避免重复消耗 Runner 和产生更多无诊断记录。

### 本轮执行边界

- 新读取 Frontend main workflow runs、Run #4072 详情、attempt 2 jobs、Commit Check Runs。
- 已确认 Frontend 失败类型的元数据、annotations 数量与 Runner 字段缺失；未读取到 annotation 正文或 job logs。
- 未修改 Frontend/Backend 源码，未执行本地 typecheck、unit tests、changed-page tests 或 E2E；没有 rerun 或 dispatch。
- 不合并、不部署；PEP OFF，不执行 Backfill，不启用 Outbox Worker。

状态：`FRONTEND_FAILURE_CHECK_RUN_METADATA_REFINED / ONE_ANNOTATION_BODY_UNAVAILABLE / JOB_LOGS_BLOB_NOT_FOUND / E2E_SKIPPED_NOT_PASSED / LOCAL_NOT_RUN / PEP_OFF`。


## 67. 2026-12-25 Backend #15651 Guard Workflow 诊断覆盖缺口复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`，Run `51654169810` / #15651。读取该 SHA 实际执行的 `.github/workflows/backend-ci.yml`，对照失败 Job 的诊断附件与 Summary 生成逻辑。

### 本次确认的 Workflow 配置事实

`architecture-guards` Job 的步骤顺序中，前置诊断步骤包括：

1. `scripts/acceptance/discover_workflow_jobs.py --json | tee workflow-job-discovery.json`
2. `python3 -m unittest scripts.acceptance.tests.test_discover_workflow_jobs -v 2>&1 | tee workflow-job-discovery-tests.log`
3. `test_verify_postgres_workflow_module_references.py` unittest（未 tee 到独立日志）
4. 后续 authorization inventory、System role field permission、Auth-version Outbox、AI boundary、module dependency、menu permission、role menu snapshot、role permission caller guards/tests。
5. 最后执行 `bash -n scripts/ci-local.sh`，没有 tee 到日志文件。

当前 `Preserve architecture guard diagnostics` artifact path 和 `Publish architecture guard diagnostics summary` 循环都没有包含：
- `workflow-job-discovery.json`
- `workflow-job-discovery-tests.log`
- PostgreSQL Workflow Maven module audit 的独立日志（当前步骤也没有 tee 输出）
- `scripts/ci-local.sh` shell syntax 的独立日志

因此，即使 artifact 上传和 Summary 步骤正常执行，这几项前置步骤的输出也不会被该 Job 当前配置显式保存到指定 artifact 或逐项 Summary。尤其当失败发生在这些前置步骤时，现有诊断归档覆盖不足。

### 证据边界

- 当前 Run #15651 的 Guard Job 已确认 failure，Check Run annotations_count=1；Job steps API 返回空数组，logs 下载返回 Azure `BlobNotFound`，Run artifacts 为空。
- Workflow YAML 证明存在上述诊断归档缺口，但不能证明本次失败发生在哪一个步骤；不得把配置缺口误报为此次失败的根因。
- Guard 的真实失败原因仍是 `UNDIAGNOSED_LOG_UNAVAILABLE`。
- 本轮未修改 Workflow，也未 rerun；没有本地 shell/runner 可执行该 YAML 的完整验证。

### 建议的最小修复（待可执行环境验证后实施）

- 所有可能失败的 Python/Node/Shell 检查均通过 `set -o pipefail` 与 `tee` 写入独立日志。
- discovery JSON、discovery tests、PostgreSQL module audit、shell syntax 检查均纳入 artifact 与 Step Summary。
- 使用统一清单驱动 artifact 与 Summary，避免两份手工文件列表再次遗漏；每个缺失日志标记 `NOT_RUN`，保留命令退出码。
- 保留现有 `if: !cancelled()` 独立步骤语义；诊断上传与 Summary 仍使用 `if: always()`，不得用诊断步骤覆盖原始 Job 结果。

本轮状态：`BACKEND_GUARD_DIAGNOSTIC_COVERAGE_GAP_CONFIRMED / FAILURE_ROOT_CAUSE_UNKNOWN / WORKFLOW_NOT_MODIFIED / LOCAL_NOT_RUN`。


## 68. 2026-12-25 Backend Workflow Job ID 映射复核（更正疑似不一致判断）

针对上一轮初步发现的 `integration` / `postgres-integration` 疑似命名差异，按 Backend SHA `bd2697e24860e1682b166746e64b338ec3879c23` 重新严格限定到顶层 `jobs:` 区段解析后，确认实际 Job ID 为：

- `architecture-guards`
- `linux-compile`
- `unit`
- `alert-channel`
- `integration`

同 SHA 的 `scripts/acceptance/workflow-job-map.json` 恰好包含以上五个 ID，缺失映射为 0，过期映射为 0。发现器测试也明确断言真实 Workflow 的 discovered_job_count=5、non_executable_job_count=0，并断言 `integration: IMPLEMENTED_NOT_VERIFIED executable=true`。

因此，先前根据历史摘要中“PostgreSQL integration”显示名称推断 Job ID 为 `postgres-integration` 的判断不成立；`integration` 映射命名不是本次 Guard failure 的已证实原因。Workflow 的显示名称与 job_id 必须区分。

### 本轮静态复核补充

- `discover_workflow_jobs.py --json` 的结构性映射检查与当前映射文件在静态内容上吻合。
- 角色权限写入守卫源码仍使用原始 Java 文本正则与大括号深度识别，尚未实现 Java lexical masking；其潜在误报/漏报边界与 §62 相同，但没有日志证据将其认定为 #15651 失败根因。
- Guard Check Run 仍为 failure、annotations_count=1；annotation 正文与 Job logs 不可读取；steps API 为空；artifacts 为空。故本次具体失败步骤仍未定位。

本轮未修改 Workflow/业务源码，未运行本地脚本或测试，未 rerun/dispatch。状态：`WORKFLOW_JOB_IDS_AND_LOCAL_MAPPING_MATCH / PREVIOUS_MISMATCH_HYPOTHESIS_REJECTED / GUARD_FAILURE_ROOT_CAUSE_UNKNOWN`。


## 69. 2026-12-25 Backend/Admin CI 状态与日志下载二次复核

本轮重新通过 GitHub API 查询默认分支最新提交及对应 push Workflow：

- Backend main SHA 仍为 `bd2697e24860e1682b166746e64b338ec3879c23`；Run #15651 / `51654169810` 仍为 queued。
- Backend 五个 Job：Architecture and authorization source guards（Job `159667290922`）completed/failure；Linux Java 25 compile、Unit tests、PostgreSQL integration tests、Alert adapter smoke 四个 Job 仍 queued。
- Admin main SHA 仍为 `c399a3c9ede73cff055a2807017ed39748dfbcf0`；Run #4072 / `51495946684` 仍为 completed/failure。
- Admin Typecheck/build、Admin page standard unit tests、Changed admin page standard 三个 Job 仍 failure；两个 authenticated E2E Job 为 skipped。

### 日志下载重试结果

再次调用 Backend Guard Job 与三个 Admin 失败 Job 的日志下载接口，四次均返回 HTTP 404 对应 Azure `BlobNotFound`，本次响应时间集中在 `2026-12-24T20:28:14Z` 至 `20:28:17Z`。这证明当前连接器日志下载路径仍无法提供这些 Job 的日志；它不证明 GitHub 原始日志必然已被删除，也不提供失败根因。

Jobs API 仍返回正确 Job 状态，但没有步骤明细；Backend guard 的 Check Run annotation 正文仍未取得。没有发现新的 Runner 状态信息。未触发 rerun/dispatch，避免给当前排队系统增加负载。

### 工程边界

本轮只完成状态刷新与日志可用性复核，没有修改 Workflow、业务源码或测试；没有执行本地命令，不能提供本地退出码/测试数。当前失败根因仍为 `UNKNOWN`，失败与 skipped 均不能计为通过。PEP 维持 OFF。



## 70. 2026-12-25 Backend 本地 CI Job 映射与 Workflow 执行步骤覆盖复核

基线 Backend `main@bd2697e24860e1682b166746e64b338ec3879c23`。本轮重新读取以下文件并核对 Job ID、Workflow steps、本地映射和发现器测试：

- `.github/workflows/backend-ci.yml`（blob `c56bd1238b8c60e9b0dc59b9698a274c18d24915`）
- `scripts/ci-local.sh`（blob `7158a019039dcc8c6c1fc16753a4d04d83f256eb`）
- `scripts/acceptance/workflow-job-map.json`（blob `1bfd40b0f88f881c5c53db9529375dc015d72705`）
- `scripts/acceptance/run-local-architecture-guards.sh`（blob `bcb09cd111f101c720a69a4bf391363a70cb1fbc`）
- `scripts/acceptance/discover_workflow_jobs.py`（blob `19e0e4d1be737673a0b09946a85c375fe726f747`）
- `scripts/acceptance/tests/test_discover_workflow_jobs.py`（blob `efb05340c3ed3745700690a6fb1b14ed9f7c7208`）
- `scripts/acceptance/run_postgres_workflow_locally.py`（blob `7caaa8f58bfc52488c8cb550ea1977f895729c2f`）

### 确认的覆盖问题

1. `ci-local.sh` 调用发现器后，仍使用静态 `run_step` 序列执行本地任务；没有读取发现 JSON 或 `workflow-job-map.json`，没有按发现的 Job ID 调度，也没有逐个核对每个发现 Job 的实际执行结果。
2. `workflow-job-map.json` 的 `local_commands` 并不完整表达 Workflow Job 的所有执行步骤和证据步骤：
   - `linux-compile` 只映射 Java 25 容器脚本；Workflow 还包含 Docker Desktop 可用性/启动检查、Docker 版本诊断和有界镜像拉取重试测试。
   - `alert-channel` 只映射冒烟脚本；Workflow 还包含 workflow_dispatch 精确 SHA 校验、Runner 诊断、结果发布和诊断附件步骤。
   - `unit` 映射了主要测试命令，但未表达 Runner 诊断和 XML 测试结果汇总/归档步骤。
   - `architecture-guards` 的本地脚本自行维护一份 Guard/测试列表；Workflow 也独立维护一份步骤列表，当前没有机器校验两者步骤覆盖一致。
3. `discover_workflow_jobs.py` 仅检查 Job ID 映射是否存在、是否 executable、是否有 stale ID；不会比较 Workflow 的 step 名称/命令与本地映射覆盖。
4. `test_discover_workflow_jobs.py` 覆盖顶层 Job 发现、缺失/过期 Job ID、executable 状态和 JSON 输出；没有测试顶层 runner 是否消费映射，也没有测试 Workflow step 与本地执行步骤的覆盖一致性。
5. PostgreSQL `integration` runner 与上述静态路径不同：它会解析 Workflow integration Job 的具名 shell steps，并对声明/解析数量进行校验。它仍需真实本地执行验收，且其历史 report 清理风险见既有记录。

### 影响与边界

这是静态源码核对确认的架构缺口：Job 级别的发现、映射和实际执行没有形成统一闭环；部分 Job 的本地映射也不能单独证明与 Workflow 的所有执行/诊断步骤等价。不能据此断言上述遗漏的辅助步骤已经造成某次业务测试失败，也不能把该问题认定为 Backend Run #15651 Guard failure 的根因。

### 建议修复方向

- 将映射改为结构化步骤定义，明确区分测试/验收步骤、环境准备、诊断和证据归档；不要直接对任意字符串使用 `shell -c` 执行。
- 顶层 runner 消费发现结果和结构化映射，逐个 Job 产出 EXECUTED / NOT_RUN / BLOCKED / NOT_MAPPED 状态。
- 对能够从 Workflow 安全解析的 Job（至少 architecture-guards、linux-compile、unit、alert-channel）增加 step 覆盖审计；对不支持的表达式或 action 明确标为 NOT_SUPPORTED/NOT_VERIFIED，不静默忽略。
- 新增回归测试：新增/删除 Job、映射缺失/过期、命令变更、步骤缺失、独立 Job 失败继续执行、依赖失败阻断、诊断步骤未执行、报告状态一致性。
- 保留 integration runner 已有的 Workflow-driven 执行方式，避免为统一调度而退化为第二套硬编码命令表。

### 本轮执行边界

本轮仅读取远程源码并进行静态比较；没有修改 Backend 源码或 Workflow，没有运行测试，没有创建修复分支/PR，也没有触发 GitHub Actions。当前执行容器没有仓库工作区，无法安全完成本地实现与验证。PEP 继续 OFF；不合并、不部署、不执行 Backfill、不启用 Outbox Worker。

状态：`LOCAL_CI_JOB_MAPPING_STEP_COVERAGE_GAP_CONFIRMED / TOP_LEVEL_RUNNER_DOES_NOT_CONSUME_MAPPING / DISCOVERY_TESTS_LACK_EXECUTION_PARITY_COVERAGE / SOURCE_UNMODIFIED / LOCAL_NOT_RUN / PEP_OFF`。


## 71. 2026-12-25 本地 Workflow 映射不可执行状态必须阻断 CI（验收分支修复）

在 Backend 验收分支 `acceptance/local-guard-failure-20261225` 继续核查 §70 指出的 Job 发现与本地执行映射闭环时，确认一个可独立修复的门禁缺口：

- `discover_workflow_jobs.py` 已支持 `--require-executable`，且现有测试已覆盖真实 Workflow 映射完整时通过；但 `scripts/ci-local.sh` 与 `scripts/acceptance/run-local-architecture-guards.sh` 均未传入该参数。
- 因此，当 Job 映射存在但 `executable=false` 时，发现器会输出 `LOCAL_WORKFLOW_DISCOVERY=PARTIAL` 并返回 0；本地 CI 可能继续执行静态任务序列，最终造成映射不完整未被强制标记失败。
- 在验收分支将两个本地入口改为 `--require-executable --json`，确保未映射、过期映射或不可执行 Job 映射不能作为完整本地 CI 通过。
- 新增 `test_require_executable_rejects_non_executable_mapping`，通过临时 Workflow/Mapping 验证不可执行映射返回非零并保留可解析 JSON 报告；修正测试 fixture 的换行转义。
- 更新 `CONTINUATION-ENGINEERING-RULES.md` 至 1.96，新增规则要求本地 CI 与 Architecture Guard 均采用严格 discovery，并明确失败隔离与 LOCAL_NOT_RUN 证据要求；同步更新本地 Guard 交接单，说明独立 Guard 与完整 Backend 本地 CI 的执行边界。

### 变更证据

- 验收分支：`acceptance/local-guard-failure-20261225`，基线 `bd2697e24860e1682b166746e64b338ec3879c23`。
- `scripts/ci-local.sh` 提交：`2ef6920aeb1b02a0a73e49f9ecf57efea2109855`。
- `scripts/acceptance/run-local-architecture-guards.sh` 提交：`f7c8b92e64f428ed09831bacaa4af7fbcea3398f`。
- 发现器回归测试新增提交：`fedd02c4bbb1bb79869ebb60717d936f37d75617`；fixture 转义修正提交：`0d53d8a0eb47ee6918df9a631af409208a5d9873`。
- 规则 1.96 提交：`4c041bd0a217578aadcb507ed3effc46f811a776`。
- 交接单同步提交：`21a5515aa50e97bfe2ea24b99f0388003cbada8a`。

### 验证边界

- 已通过 GitHub 文件回读确认两个 runner 都包含 `--require-executable --json`、测试用例存在且 fixture 文本已修正、规则版本为 1.96、交接单包含完整 CI 入口说明。
- 未运行 Python unittest、Bash、Node、Maven、Docker 或 PostgreSQL；本轮变更状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`，不是测试通过。
- 未触发在线 Workflow；未创建 PR、未合并、未部署。PEP 保持 OFF。
- 该修复只收紧 Job 级 executable 门禁，不解决 §70 中顶层 runner 尚未消费结构化步骤映射、Workflow step 覆盖审计不足等更大范围问题；这些仍需独立设计与真实本地验收。

## 72. 2026-12-25 本地 PostgreSQL 验收仅清理 Maven 测试报告（避免误删业务报告）

复核 `scripts/acceptance/run_postgres_workflow_locally.py` 时发现，本地 integration runner 在执行前清理 `target` 下所有名称包含 `-reports` 的目录。该条件超出了其注释所述的“清理 Maven 测试报告”范围，可能删除业务或其他工具生成的报告数据。

在 Backend 验收分支 `acceptance/local-guard-failure-20261225` 收紧清理边界：

- 抽取 `clean_maven_test_reports(root)`，只删除 `target/surefire-reports` 与 `target/failsafe-reports`。
- 跳过符号链接目录，避免沿链接误触外部工作区数据。
- 保留 `target` 下的其他 `*-reports` 目录。
- 新增 `test_cleanup_removes_only_surefire_and_failsafe_reports`，覆盖 Surefire/Failsafe 删除与业务报告保留行为。
- 同步更新 `workflow-job-map.json` 的 integration 说明，明确清理范围及尚未验收状态。

### 变更证据

- Runner：`803d733090f66bd59f61ba9f72177dd049d0b70a`
- 回归测试：`7abab566b1f4c9c24f8ab21540bcfc8e5127a190`
- Job 映射说明：`2bd527f716d1785b831a818dd7128a9f427522fe`
- 验收分支：`acceptance/local-guard-failure-20261225`

### 验证边界

- 已通过远程源码回读确认清理函数、调用点、回归测试及映射说明。
- 未运行 Python unittest；未执行真实文件清理、Maven、Docker 或 PostgreSQL 集成测试。状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未触发 GitHub Actions；不创建 PR、不合并、不部署。PEP 保持 OFF。


## 73. 2026-12-25 补齐本地 CI 的 Docker 重试与 Bash 语法回归步骤

继续核对 Backend Workflow 与本地 ci-local.sh 时，确认两项可直接补齐的步骤遗漏：

- linux-compile Workflow Job 包含 scripts/acceptance/tests/test-docker-pull-with-retry.sh，原本地入口只运行 Linux Java 25 容器脚本，没有执行该 Docker 拉取重试回归。
- architecture-guards Workflow Job 显式运行 bash -n scripts/ci-local.sh，原本地入口没有对应语法检查。

在 Backend 验收分支 acceptance/local-guard-failure-20261225 更新：

- scripts/ci-local.sh 新增独立 docker-pull-retry-tests 与 local-ci-shell-syntax 步骤，均通过既有 run_step 记录命令、退出码和独立日志；失败不会阻止后续独立任务。
- scripts/acceptance/workflow-job-map.json 将两项命令加入对应 Job 映射。
- 同步把 Unit Job 的 runner diagnostics/JDK 安装/XML 汇总证据步骤、Alert Job 的 dispatch SHA 校验/runner diagnostics/结果发布与诊断附件明确标为尚未逐项对齐，避免把主要测试命令映射误读为完整 Workflow step parity。

### 变更证据

- scripts/ci-local.sh：commit 28de5f8aad2b2dee00dea917152806a8d82c5c0e，blob a228ef371eba2c157e13a3c52ade6a76d75c4ef1。
- scripts/acceptance/workflow-job-map.json：commit 25479f73c4fa54053b460a8e13e2a17920959909，blob a5a7386d2cf9ea16613499672fba2e09fb1f54e3。
- 分支相对基线 bd2697e24860e1682b166746e64b338ec3879c23：ahead 18、behind 0；远程 compare 显示预期文件变更包含上述两个文件。

### 验证边界

- 已通过 GitHub 远程回读确认两个新增步骤及其映射均存在。
- 未运行 bash -n、Docker retry tests 或完整本地 CI；状态为 SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN，不是验收通过。
- 未触发 GitHub Actions，未创建 PR、未合并、未部署。PEP 保持 OFF。
- Workflow step parity 仍未闭环：Unit 与 Alert 的环境/诊断/证据步骤尚未逐项映射；顶层 runner 仍未消费结构化映射。下一步应在可运行的本地工作区实现并测试机器可审计的 step coverage，而不是继续扩张未经本地验证的静态命令表。


## 74. 2026-12-25 Workflow Job 映射配置结构与可执行命令约束

继续检查验收分支中的 `scripts/acceptance/discover_workflow_jobs.py`，发现映射审计虽然检查 Job 是否存在及 executable 标记，却未验证映射 JSON 的内部结构。错误类型可能导致未处理异常；更重要的是，`executable=true` 却没有实际本地命令时，发现器仍可能将该 Job 当作可执行。

在 Backend 验收分支 `acceptance/local-guard-failure-20261225` 收紧校验：

- 新增 `validate_mapping()`，要求顶层为对象、`jobs` 为对象、Job 映射为对象。
- 校验 `schema_version=1`、非空 `workflow`、非空 `local_status`，以及 `executable`、`local_commands`、`reason` 的类型。
- 强制 `executable=true` 的 Job 至少包含一条本地命令，避免空命令映射被标记为可执行。
- 扩展发现器回归测试，覆盖错误顶层结构、错误字段类型、不支持的 schema 版本、空 workflow 和 executable=true 但命令为空等情况；同步修正既有测试 fixture，使其符合正式映射 schema。

### 变更证据

- `scripts/acceptance/discover_workflow_jobs.py`：提交 `21dc1f8140e0a0217c50070e389234572610cf20`、`2daab2803923ee0b04b3113ccf4804bce43dc4ab`；最终 blob `9aa50e4623fd86743c565736afed43ff507fd11a`。
- `scripts/acceptance/tests/test_discover_workflow_jobs.py`：提交 `9b71e12edf7d2a9a6a06f39e61e03d0a2d87b66a`、`0a7287ac5d266412776d33af84ccf37dd0f753ce`、`a4614a725cdffb951ec7e1a31a90ae50f3ea7d5f`、`9d74546f3f9851614eb609d22b62eded844a7145`；最终 blob `230907e632fff279f10e6df373530675ddf37817`。
- Backend 验收分支相对基线 `bd2697e24860e1682b166746e64b338ec3879c23`：远程 compare 为 ahead 24、behind 0。

### 验证边界

- 已通过 GitHub 远程回读确认 validator、测试用例、修正后的 fixture 与正式映射 schema。
- 未运行 Python unittest、静态类型检查或完整本地 CI；状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`，不能视为测试通过。
- 未触发 GitHub Actions，未创建 PR、未合并、未部署。PEP 保持 OFF。
- 此项只加强 Job 映射文件的 schema 与命令声明自洽性，不解决 Workflow Step 覆盖审计、顶层 runner 消费结构化映射的问题。


## 75. 2026-12-25 Workflow 映射必须绑定实际 Workflow 文件，并修复严格门禁测试夹具

继续复核 §74 的严格映射 Schema 后发现两个关联问题：

- 映射文件虽声明 `workflow`，发现器此前只检查该字段非空，没有核对它是否指向本次实际审计的 Workflow；因此可把另一条 Workflow 的 Job 映射误用于当前 Workflow。
- 新增 `schema_version` 与 `workflow` 必填校验后，既有 `test_require_executable_rejects_non_executable_mapping` 的临时 JSON fixture 仍使用旧格式，缺少这两个字段，会在到达 executable 门禁断言前就因 Schema 错误退出。

修复内容：

- `build_report()` 比对映射声明的 Workflow 路径与实际 Workflow 文件路径；仓库内使用相对仓库根目录路径，临时测试文件使用文件名，路径不匹配即 fail closed。
- 新增 `test_mapping_must_target_the_selected_workflow`，覆盖将 admin Workflow 映射误用于 backend Workflow 的场景。
- 修复 strict executable rejection 测试 fixture，补齐 `schema_version=1` 和 `workflow` 字段，确保测试真正到达不可执行门禁。
- 重新回读确认正式映射声明为 `.github/workflows/backend-ci.yml`，与默认审计目标一致。

### 变更证据

- `scripts/acceptance/discover_workflow_jobs.py`：提交 `179d2bda77b4ef0bb541f463660367a2e9a3292e`，blob `6600f7ec46943e638e14c7fed51f05402923ae04`。
- `scripts/acceptance/tests/test_discover_workflow_jobs.py`：提交 `fb00031c42babcde226b6f5d538d9c28a3f19b2c`、`6ca46968f315f20eeaa791e35f11015bfb8b5868`，blob `13849b96b15c917650bfa9c3174758f1c4d95a08`。
- Backend 验收分支相对基线 `bd2697e24860e1682b166746e64b338ec3879c23`：远程 compare ahead 27、behind 0。

### 验证边界

- 已远程回读确认路径匹配逻辑、新增回归用例、修复后的严格门禁 fixture，以及生产映射路径。
- 未运行 Python unittest 或本地 CI；状态仍为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未触发在线 Workflow，未创建 PR、未合并、未部署。PEP 保持 OFF。


## 76. 2026-12-25 严格拒绝空白的本地可执行命令

继续审计 Workflow Job 映射校验时发现：`executable=true` 只要求 `local_commands` 数组非空，因此 `[""]` 或 `["   "]` 仍可能被错误认定为具备本地执行命令。

修复：

- 对标记为可执行的 Job，除检查命令数组非空外，还逐项要求命令去除首尾空白后仍有内容。
- 空命令和纯空白命令均抛出明确的映射校验错误，fail closed。
- 扩展 `test_invalid_mapping_schema_is_rejected`，分别覆盖空字符串与纯空白字符串。
- 远程回读确认生产 `workflow-job-map.json` 中所有现有可执行命令均为非空字符串。

### 变更证据

- 发现器提交：`c86237b39e3f6550587968ff2dafd37a668a40bc`，blob `4e3ae3570544517154216efec7032d962b404e13`。
- 测试提交：`5acd25aaf5d2daaebecc14719792d6b1de3ce14e`，blob `2578356d5b44d0ea75dc7f1eab240976e3e628bb`。

### 验证边界

- 已远程回读发现器、两种非法 fixture 和生产映射。
- 未运行 Python unittest、本地 CI 或在线 Workflow；状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未创建 PR、未合并、未部署；PEP 保持 OFF。


## 77. 2026-12-25 PostgreSQL Workflow 本地执行器拒绝重复可执行 Step 名称

复核 Workflow-driven PostgreSQL runner 的证据与依赖跟踪后发现：本地执行器使用 Step 名称生成日志文件名，并使用 Step 名称关联前置依赖结果。若 Workflow 中两个可执行 shell Step 同名，后一个日志会覆盖前一个，依赖状态也可能被错误覆盖或引用。

修复：

- `parse_integration_steps()` 在解析完可执行 shell Step 后检查名称唯一性。
- 发现重复名称时明确抛出 `ValueError`，拒绝继续执行，避免证据覆盖和依赖关联歧义。
- 新增 `test_duplicate_executable_step_names_fail_closed`，构造两个同名可执行 Step，确认解析器 fail closed。
- 该约束只针对可执行 shell Step；纯 `uses` 步骤不进入本地 shell 执行结果索引。

### 变更证据

- Runner 提交：`b54715b3fa316a2fbe1e496d3331a8f3c261094b`，blob `6a690f4877ffa30a5bc8e2682740ef1df33297b5`。
- 回归测试提交：`ee0513e20ba5e834ea3f4e312c5274f30cec6cab`，blob `1b6888abcbd86e4c967962c8a3689bb18bb8ccea`。

### 验证边界

- 已远程回读确认 Runner 与测试变更。
- 未运行 Python unittest、Workflow parser 或 PostgreSQL 集成验收；状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未触发在线 Workflow，未创建 PR、未合并、未部署；PEP 保持 OFF。


## 78. 2026-12-25 PostgreSQL Workflow 所有具名 Step 均要求名称唯一

继续检查 integration Job 的 Step inventory 后发现，§77 的唯一性检查只针对可执行 shell Step。具名的 `uses` action Step 会被本地 shell runner 排除，因此即使两个 action Step 同名，也不会触发原有检查；这会使 Workflow 清单和后续 Step parity 审计出现歧义。

修复：

- 在解析 shell 命令前，先扫描 integration Job 中所有具名 Step（包括 `uses` action）。
- 所有具名 Step 名称必须唯一；重复即 fail closed。
- 保留原有 unnamed `run` Step 拒绝逻辑。
- 新增 `test_duplicate_names_across_action_steps_fail_closed`，覆盖两个同名 action Step。

### 变更证据

- Runner 提交：`f38fdcb68681eee7d3a0aeac96035b57e65d92ac`，blob `d5db264de313bf4e4c6adbdae2e851e90589420b`。
- 测试提交：`8cb1df03fc4607d263ad22cd4f12f981fa03cc72`，blob `cd0bd1db9f66f3dbf1dd3790f59400892da03839`。

### 验证边界

- 已远程回读确认解析器在 shell 过滤前扫描所有具名 Step，且回归测试覆盖重复 action 名称。
- 未运行 Python unittest、Workflow parser 或 PostgreSQL 集成验收；状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未触发在线 Workflow，未创建 PR、未合并、未部署；PEP 保持 OFF。


## 79. 2026-12-25 PostgreSQL Workflow Step 类型解析拒绝静默遗漏

继续检查 integration Job 的 YAML Step parser，发现具名 Step 如果既没有 `run` 也没有 `uses`，以及未命名且既不是 `run` 也不是 `uses` 的 Step，都会被当作普通非 shell Step 静默忽略。这样新增的未知 Step 类型可能绕过本地验收覆盖检查。

修复：

- 明确识别 `run` 与 `uses` 两类 Step。
- 未命名的 `run` Step 继续 fail closed。
- 未命名的未知 Step 类型 fail closed；未命名 `uses` 仍允许，因为当前 Workflow 已存在此类 Action，且它不作为 shell 命令执行。
- 具名但既不是 `run` 也不是 `uses` 的 Step fail closed。
- 新增三项测试：未命名 Action 合法但不进入 shell 执行列表、未命名未知类型拒绝、具名未知类型拒绝。

### 变更证据

- Runner 提交：`8679260b6ce910a662c0ddadbe8fb8a67ef8809c`，blob `8ad17be294d4e118d85bf21aa6efd71d2a38c214`。
- 测试提交：`c397cd54605cfe8231db71a777bd189adf76cc3f`，blob `b7c17827318a5da27bca1a62bfdeac0062934c8d`。

### 验证边界

- 已远程回读确认解析规则与三项测试源文件已提交。
- 未运行 Python unittest、YAML parser 或 PostgreSQL 集成验收；状态为 `SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未触发在线 Workflow，未创建 PR、未合并、未部署；PEP 保持 OFF。


§79 后续校正：远程回读发现 Action `uses` 检测正则的反斜杠转义多了一层，已修正为 Python raw regex `r"^        uses:\\s*\\S+"`，避免合法的未命名 Action 被误判为未知 Step。修正提交：`c3c3f39d4fa0e698ba413c7727bb50df72d93da5`，blob `cf74bd67cb5702ce49f3c64685d5b5fd0e75abbc`。该修正仍未运行测试。


## 80. 2026-12-25 PostgreSQL Workflow 生成完整 Step Inventory

针对 §78–§79 确认的 Step parity 缺口，新增 integration Job 全量 Step inventory，不再只把 shell 命令当作 Workflow 的全部步骤。

实现：

- 新增 `parse_integration_step_inventory()`，按 Workflow 原始顺序逐项记录 ordinal、名称、类型、条件和本地处理状态。
- `run` 记录为 `SHELL / LOCAL_EXECUTABLE`。
- `uses` 记录为 `ACTION / EXTERNAL_ACTION_NOT_EXECUTED_LOCALLY`，明确本地不执行外部 Action，不再从验收视野中消失。
- 无名 Action 使用稳定的序号占位名称 `unnamed-step-N`。
- `--list-steps` 改为输出完整 inventory。
- 正常验收在报告目录生成 `workflow-step-inventory.json`。
- 新增测试验证 Action/Shell 顺序、类型与仓库 Workflow Step 数量一致。
- 修正 inventory JSON 文件末尾换行及测试 import/Workflow 字符串转义。

### 变更证据

- Inventory runner：`f6c4cacf918c8f1f2c66709fe93e0c512650947d`。
- Inventory tests：`79297e4a24102c39865d12a60cceb395b9f805b9`。
- JSON newline correction：`137ccdbca5ccf6a0db4c1ca9745b1626d3a36182`。
- Test import/fixture correction：`512b04fbe503881863666da3ae9c2ae73ed74591`。

### 验证边界

- 已远程回读检查 runner、测试和 JSON 写入逻辑；尚未运行 Python unittest 或真实 PostgreSQL Workflow。
- Inventory 的 `local_status` 是执行能力分类，不代表该次验收已执行/通过；Shell 的实际结果仍以执行结果报告为准。外部 Action 明确标为本地不执行，后续仍需逐项评估是否有本地等价检查。
- 状态：`SOURCE_UPDATED / REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未触发在线 Workflow，未创建 PR、未合并、未部署；PEP 保持 OFF。


## 81. 2026-12-25 PostgreSQL Workflow Inventory 回填逐步真实执行结果

继续闭环 §80 的完整 Workflow Step Inventory 时发现：workflow-step-inventory.json 在执行前写入，只能说明 Step 类型和本地执行能力；真正执行后生成的 step-results.json 没有回填 Inventory。因此报告中的 Shell Step 即使实际 FAIL、SKIPPED_CONDITION 或 SKIPPED_DEPENDENCY_FAILED，Inventory 仍只显示 LOCAL_EXECUTABLE，无法单独审计 Workflow 每项的最终状态。

修复内容：

- 新增 apply_execution_results()，按已强制唯一的 Step 名称，将 step-results.json 的真实结果映射回 Workflow 原始 Inventory。
- Shell Step 新增 execution_status 与 execution_result：已执行命令保留 PASS/FAIL、退出码、命令、日志和条件；条件跳过保留 SKIPPED_CONDITION 与原因；依赖阻断保留 SKIPPED_DEPENDENCY_FAILED 与失败依赖清单；缺少对应执行记录的 Shell Step 标记 NOT_RUN，不推断通过。
- Action Step 的 execution_status 明确为 EXTERNAL_ACTION_NOT_EXECUTED_LOCALLY，execution_result=null；不伪造本地 Action 执行结果。
- 执行器先保留执行前 Inventory，再于 shell steps 完成并写出 step-results.json 后更新同一 workflow-step-inventory.json，保持原始 ordinal 与 Workflow 顺序。
- 新增回归测试覆盖 Action 未执行、Shell PASS、条件跳过、依赖阻断及 Action 结果为空。

### 变更证据

- Backend 验收分支：acceptance/local-guard-failure-20261225。
- Runner：提交 3a4d7a71fc68a90fac17e35afbdc08c728f6d45a。
- 测试：提交 81ccf77c5051db866430899f85958f0af19f6de7。
- 基线：bd2697e24860e1682b166746e64b338ec3879c23。

### 验证边界

- 变更通过 GitHub Connector 写入远程验收分支；尚需逐文件远程回读核对最终源码与测试。
- 当前会话无本地 OneVue checkout，未运行 Python unittest、compile、Workflow parser、Docker、Maven 或 PostgreSQL 集成测试；状态必须保持 SOURCE_UPDATED / LOCAL_NOT_RUN，不能视为测试通过。
- 不触发新的 GitHub Actions，不创建 PR、不合并、不部署；PEP 保持 OFF。


### §81 后续校正与最终回读

- 远程源码回读发现首次写入的 Inventory JSON 换行转义需要修正，已改为真实换行；并将执行前 Inventory 初始化为 Shell=NOT_RUN、Action=EXTERNAL_ACTION_NOT_EXECUTED_LOCALLY，避免进程中断时只留下能力标记。
- 回归测试 import 补齐 parse_integration_step_inventory，并扩展覆盖 FAIL、NOT_RUN；此前一次测试编辑未完整替换测试函数，已整体重写该测试函数后再次回读。
- 最终相关提交：Runner 结果回填 3a4d7a71fc68a90fac17e35afbdc08c728f6d45a；Runner 换行修正 68759b4f3ab7f6047d3ad817e701a1f238519b10；测试覆盖修正 84c5426c318e8f8ddb10354f67558432cbed0ed4、dcdbbee97a7f19e91f1c282cb30469507dd45151；执行前 NOT_RUN 初始化 9004848722ec4e19b22c1616abcaf3c1d6266393。
- 远程最终回读确认 Runner 的执行前/执行后 Inventory 写入、真实换行、测试导入与 PASS/FAIL/跳过/依赖阻断/NOT_RUN/Action 状态断言；Backend 验收分支相对基线 ahead 47 / behind 0。
- 本地 Python 测试仍未执行；最终状态 REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN，不得标记测试通过。


## 82. 2026-12-25 Workflow Step 结果增量持久化与中断恢复

复查 §81 时发现，执行器此前只在全部 Shell Steps 结束后写出 step-results.json。若进程在中途被 Ctrl-C、异常终止或外部终止，已经完成的步骤结果可能全部丢失；而执行前 Inventory 会继续显示 NOT_RUN，造成证据失真。

修复与规则：

- `execute_steps()` 在开始时初始化 step-results.json 空数组；每个 PASS/FAIL、UNSUPPORTED_CONDITION、SKIPPED_CONDITION、SKIPPED_DEPENDENCY_FAILED 结果产生后立即写入当前完整结果集。
- 主执行入口使用 finally，在正常返回或异常传播前读取已持久化的 step-results.json，并尽可能回填 workflow-step-inventory.json；没有已完成结果的步骤保持 NOT_RUN。
- 明确 `UNSUPPORTED_CONDITION` 是失败状态而不是普通条件跳过，并新增 Inventory 回填测试。
- 新增中断回归测试：模拟首个步骤成功、第二个步骤抛出 KeyboardInterrupt，验证首个步骤的 PASS 仍保留在有效 JSON 结果文件中。
- 工程规则新增 §1.98，要求逐步持久化和中断恢复。

### 变更证据

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- Runner 增量持久化：`774868c909cf944f42541751437730126a8f437c`；JSON 换行修正：`cd402ea78f13a8e8d132333c2486aebb85147f8a`。
- 中断测试：`4cf4fc0792e79907da353c849e1f7aaba99e0003`；UNSUPPORTED_CONDITION Inventory 测试：`60c619276b896a5b8a6d5b0646c5268c4a92a27e`。
- 规则 §1.98：`78b58a3156170916fc21ff11595f99b1498d42bd`。
- 远程回读确认增量写入、finally 回填、中断测试及规则；Backend 分支相对基线当时 ahead 51 / behind 0（新增最后测试提交后应以最新 compare 为准）。

### 验证边界

- GitHub 远程源码回读不等于代码执行；本轮未运行 Python unittest、compile、Docker、Maven 或 PostgreSQL。
- 状态保持 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。


### §82 最终回读补记

- 新增 UNSUPPORTED_CONDITION Inventory 回归测试提交：`60c619276b896a5b8a6d5b0646c5268c4a92a27e`。
- 最终远程回读再次确认 Runner 增量持久化、有效 JSON 换行、主入口 finally 回填；测试含中断持久化与 UNSUPPORTED_CONDITION 两项覆盖；规则 §1.98 存在。
- Backend 分支最新 compare：ahead 52 / behind 0。所有本轮变更仍为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。


### §83 Workflow 验收证据原子持久化与恢复失败隔离

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- `scripts/acceptance/run_postgres_workflow_locally.py` 新增 `atomic_write_text` / `atomic_write_json`：在目标报告目录内创建临时文件，写入并 flush/fsync 后通过 `os.replace` 原子替换，避免中断或磁盘写入失败留下半截 JSON；替换失败时保留既有目标文件并清理临时文件。
- `step-results.json` 的初始化、逐 Step 增量持久化和最终写入统一使用原子写入；Workflow Inventory 与 run metadata 也使用同一原子 JSON 写入入口。
- 新增 `reconcile_inventory_file`，从已持久化的 Step 结果回填 Inventory；JSON 读取/解析失败时不覆盖现有 Inventory。
- 主入口 `finally` 对 Inventory 回填异常进行隔离并写出 `inventory-reconciliation-error.txt`；如果已有原始执行异常（包括 KeyboardInterrupt），回填异常只记录诊断，不覆盖原始异常；若执行本身没有异常，则回填失败继续向上抛出，避免以成功退出掩盖证据损坏。
- 新增回归测试：原子替换失败时保留旧文件且清理临时文件；中断后的部分 PASS 正确回填、未执行步骤保留 NOT_RUN；损坏的 step-results JSON 不覆盖现有 Inventory。
- Backend Runner commit：`22b21d0b4c8389fab24925d1f1aa3d66b73acd6e`；换行修正 commit：`cc955fc9613d75251ab5b6adab449d8c27aa275d`；测试 commit：`f362318e16195a1631ec94a5896e16c8637cc22b`。
- 远程回读验证 Runner 与测试文件内容及 compare 结果；分支相对基线 ahead 55 / behind 0。**本地 Python unittest、compile、Docker、Maven、PostgreSQL 均未执行**，状态为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。
- 未创建 PR、未合并、未部署；PEP 保持 OFF。


#### §83 最终回读补记

- Runner 后续修正提交：`cc955fc9613d75251ab5b6adab449d8c27aa275d`（换行参数）；`d6719a3d2512d352327ea38427ea59449c7b2637`（恢复错误证据换行）。
- 测试后续修正提交：`d90479b35250980f65884bc93890cedc7ddea3e2`（测试 fixture 使用真实换行）。
- 最终远程回读确认原子写入 helper、所有 Step 结果写入点、初始 Inventory/metadata 写入、finally 恢复异常隔离及 3 项新增回归测试均存在。
- Backend 分支相对基线最终 compare：ahead 57 / behind 0。远程文件回读完成；本地测试仍未运行，不能据此判定测试通过。


### §84 Inventory 恢复异常优先级回归覆盖

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 将主入口 `finally` 的恢复错误处理抽取为 `reconcile_inventory_safely()`，显式区分“没有正在传播的原始异常”和“已有原始异常”两种情形。
- 恢复操作现在捕获 `BaseException`：没有原始异常时立即重新抛出，避免恢复中断被吞掉；已有原始异常时，恢复异常只写入 `inventory-reconciliation-error.txt` 并记录 stderr，不覆盖原始异常。诊断文件写入失败同样单独记录，不覆盖原始异常。
- 新增两项回归测试：模拟原始 KeyboardInterrupt 与损坏的 step-results JSON 同时出现，验证既有 Inventory 不被覆盖且恢复诊断落盘；无原始异常时恢复失败必须向上抛出。
- Runner refactor commit：`551f32e425a9d65af151a3ee589360ab5864a181`；诊断换行修正：`520dfce7162eed17e975a4eb9c3ec5f7897c150b`。
- Tests commit：`5da0e552570b44de3f2ef14170eaef3285a7c006`；stderr import：`e90315013016f4aab7211b9cbb5769c4f7bce7e3`；fixture 换行修正：`b03fda21c6f2b563ccd9c743c1635a097288466e`。
- 本轮远程回读确认 helper 和两项测试存在；本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态仍为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。


### §85 本地 Runner 对齐 GitHub 环境文件多行语义

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 发现 `_load_github_env()` 只解析 `NAME=VALUE`，会静默忽略 GitHub Actions 环境文件支持的 `NAME<<DELIMITER` 多行记录，导致后续 Step 环境与 GitHub Runner 不一致。
- 新增 `parse_github_env_file()`：支持单行赋值（只按首个 `=` 分割）、多行 delimiter 赋值、CRLF 输入、重复变量后值覆盖；缺少结束 delimiter、非法记录或非法变量名时明确失败，不再静默丢弃。
- `_load_github_env()` 统一使用解析器，并将变量应用到后续 Step 环境，保持“当前 Step 写入、后续 Step 生效”的执行顺序。
- 新增 3 项测试：单行/多行与 CRLF/重复键；未闭合 delimiter；畸形记录拒绝。
- Runner commits：`fe4fc8ca3ef8c0247bfd49aedbe1f61f313a4fcb`、`2e860cfbbeee0978f2d0e59291e038413ec300d8`；Tests commits：`1ea01e42bf115140f1cb5a6700603a9a4ef0a678`、`cedf865fa2ceace8fa6e747cd061f6370fdaf5fe`。
- 远程回读验证解析器与测试 fixture；本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。


### §86 Step 环境隔离、环境文件错误持久化与表达式 fail-closed

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 修复 Step 之间共用同一个 `GITHUB_ENV` 文件的问题：现在每个 shell Step 使用独立的 `github-env/NN.env` 文件；该 Step 完成后解析并将有效变量应用到后续 Step，避免旧记录污染当前 Step，也符合每个 Step 独立环境文件的生命周期。
- `GITHUB_ENV` 解析失败不再从执行循环直接抛出、丢失当前 Step 结果；记录 `LOCAL_RUNNER_ERROR`、命令退出码、日志和错误原因，逐步持久化后继续执行独立 Step。无效环境记录不会写入共享环境。
- Step `env:` 表达式只允许显式支持的 `runner.temp`、`github.run_id`、`github.run_attempt`；未知表达式在启动 shell 前 fail closed，写入 `LOCAL_RUNNER_ERROR` 并持久化，不将表达式原文传给 shell。
- 新增/调整测试：多 Step 使用不同环境文件；GITHUB_ENV 畸形记录写入后仍持久化 Runner 错误且后续独立 Step 执行；支持表达式正确展开；不支持表达式拒绝且结果持久化。
- Runner commits：`fdc229b73e4cf6c5910fa8f728f004d86a427219`、`87849cde9c9dfb564abdfb7b9153f67af481c6fb`、`0eb0bdc572e206f5de19dd0e8eb44575c124d2c7`；Tests commits：`9256b1c39cffbcc2ff2e8c9c3e2e5c0372256973`、`a31b7846d4b166e591ad105516ceb6f6f85998ca`、`b6cec4d7075215b74421f7ef9ecea2e40efbe806`、`1e18747a5757c1a7248f64a0c9d82677e419b80d`。
- 远程回读验证代码与测试内容；本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。


### §87 GitHub 条件语义回归与 Runner 环境变量保护

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 审查当前 `backend-ci.yml` integration Job 的实际条件：默认/显式 `success()` 仅在此前无失败时运行；`failure()` 仅在此前发生失败时运行；`always()` 与 `!cancelled()` 在本地未取消的执行上下文中即使此前有失败仍继续；手动派发专用 Step 在本地跳过；未知条件保持 fail closed。
- 增加 `always()`、`!cancelled()` 在前序失败后的回归测试，补强现有 `failure()`、默认成功条件和未知条件测试。
- 发现 `GITHUB_ENV` 可覆盖本地 Runner 管理的 Compose 项目名，可能破坏本地任务隔离。新增保护：拒绝覆盖所有 `GITHUB_*`、`RUNNER_*` 以及本地隔离关键变量 `COMPOSE_PROJECT_NAME`；错误会通过既有 `LOCAL_RUNNER_ERROR` 路径持久化，不应用其中任何变量。
- 新增测试验证受保护变量整体拒绝且环境不被部分修改，以及普通变量仍可供后续 Step 使用。
- Runner commit：`7c1d70942497850c07bc529029a7f1706c627c84`；Tests commit：`e956765a48755e85ff210b92b825a6b15b4500c3`。
- 远程回读确认保护逻辑、条件分支和测试存在；本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。


### §88 Workflow / Job / Step 环境变量继承与严格解析

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 修复本地 Workflow Runner 环境变量解析只匹配大写名称的问题；现在支持合法的大小写混合环境变量名。
- `parse_job_environment` 按 GitHub Actions 优先级先读取 Workflow 级 `env`，再读取 integration Job 级 `env`，Job 同名变量覆盖 Workflow 值；Step 级 `env` 仍在执行前覆盖继承值。
- 新增严格缩进/标量映射解析：不支持的嵌套映射、复杂值、未闭合引号或异常缩进明确失败，不再静默漏掉环境变量。
- 新增测试覆盖 Workflow→Job 同名覆盖、大小写混合键，以及 Workflow/Step 不支持的嵌套环境配置 fail closed。
- Runner commit：`db535eb58b505b9c1b179d97ff9e521f7dca6eb4`；Tests commit：`a54c6e810de03043d5dc1ce9916f1ed853650fb1`。
- 远程回读确认解析实现和测试已写入分支；本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。

- §88 后续校正：环境映射键值分隔符的空白正则已修正为正确识别空格与制表符；Runner 最新提交：`9da831be66f3a25f4018d4bbcda76057057dd0d8`。


### §89 外部 setup-java Action 的本地等价前置检查

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 确认 integration Job 的 `actions/setup-java` 配置要求 Temurin Java 25，但本地 Runner 之前仅把外部 Action 标为未在本地执行，没有在 Maven 测试前验证本地 Java 版本。
- 新增 Workflow 解析：从 integration Job 的 setup-java Action 读取 `java-version`；缺失、不支持或多个 Action 声明冲突版本时 fail closed。
- 在本地步骤序列最前面插入明确标记的等价检查：核对 `java -version` 和 `./mvnw -v` 都使用 Workflow 要求的 Java 主版本。该步骤的命令、退出码、日志和结果进入逐步持久化的执行报告。
- 所有 Maven 步骤增加该前置依赖；Java 检查失败时 Maven suites 被标记为依赖失败跳过，但不阻止独立 Python 等非 Maven 检查继续执行。
- Inventory 保留原始 setup-java Action 的 `EXTERNAL_ACTION_NOT_EXECUTED_LOCALLY` 状态，并附加本地等价前置检查证据；不把外部 Action 伪装成已执行成功。
- 新增测试覆盖版本解析、缺失/冲突配置拒绝、外部 Action 与本地等价证据关联，以及 Java 检查失败只阻断 Maven suites。
- Runner commits：`eb442c37b7fbf7c66f43a7c60e3f122c8b34fad9`、`825a23cccc60466a199009b7c87f6b1c77da06c8`、`34909b237b888981283c7a6d62ea80648cfbdf11`、`d9182b4c53b43727eefc2db0cf84fe96f0b9ecc2`、`09029dd83c76030a4a30336fd9b3cfd0dcfffe57`、`0beb968db49e60d4007f9a6118ed63c3c155c41f`。
- Test commits：`ce1898b2a075b984eee2b20c8e8f112d18448eba`、`f2d3ec179b5aed78b5a7f08f2d7a7f354c010bab`、`2ac32a2b975f2f673146a9a330f9c54055fe4bd4`、`c702e7fe8d886d84cb1c8140333d343fa80da36f`、`6190983cbd52dc326a256cd00a33c7f4c25af876`、`6160f85ea84505b062f40df8a0009e457274f638`、`53a2593bd13d65d430b6ad569774e62804986492`、`838f606eb3e35857374ea802ddccfabcdf2f2c4f`。
- 本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态仍为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未创建 PR、未合并、未部署；PEP 保持 OFF。


### §90 外部 Action 未知结果的三态条件语义与本地等价检查

- Backend 验收分支：`acceptance/local-guard-failure-20261225`。
- 修复本地 Runner 的条件语义漏洞：外部 Action 被排除在本地 Shell 步骤列表之外时，不能把它的未知执行结果当成“没有失败”，再据此错误判定 `success()` 或 `failure()`。
- `WorkflowStep` 增加前序未解析外部 Action 记录。解析 Workflow 时，`actions/checkout` 与 `actions/setup-java` 仍明确记录为本地未执行的外部 Action，但分别通过本地 checkout 工作区检查和 Java/Maven 版本检查提供等价证据；其他没有本地等价检查的 Action 会将未知状态传递给后续 Shell Step。
- 条件采用三态判定：
  - 已知本地失败优先于未知 Action：`success()` 明确跳过，`failure()` 明确执行。
  - 没有已知失败但存在未执行外部 Action：`success()` 与 `failure()` 均记录 `INDETERMINATE_CONDITION`，作为验收失败，不执行依赖该判断的命令。
  - `always()` 与 `!cancelled()` 不依赖成功/失败推断，前序有失败或未知 Action 时仍继续执行。
- 新增 checkout 本地等价前置检查，并将其作为后续本地步骤的依赖；Java 版本探针只依赖 checkout，不错误依赖数据库初始化或自身。Maven 测试套件仍依赖 Java 检查及原有数据库前置条件。
- Inventory 对 checkout/setup-java 继续保留 `EXTERNAL_ACTION_NOT_EXECUTED_LOCALLY`，并分别关联本地等价检查结果；没有把等价检查报告为外部 Action 已执行。
- 新增测试覆盖未知 Action 条件三态、已知失败优先级、`always()`/`!cancelled()` 持续执行、解析器传播未知 Action、indeterminate 结果持久化、checkout 等价检查及依赖隔离。
- Runner commits：`faec86421b43691211da829ddf3a4cdbb2368449`、`24a969c1745aa348953bfc13fdf7a977c6014d3b`、`ed469a30bee1b73cbdd37b3dae1809c9eb0603e8`、`7268a3bce6b8dd6cc3599998983346ea7aaf19f0`、`b04462268af548a97c29dd43c75064dfdaec731a`、`04480663d1702437e2148679bb6f54422c7b4f09`。
- Test commits：`13b18508503be1fee29791616ba0b3dadb7e7855`、`b79af6d36e0ed6d48f121c02b02ca94f345ea10a`、`5db66ff852dc6a8c9e8625f039ec03217e72c908`、`efac7d9599c22a3c99e4349566b4198d9f6e3614`、`3dd05261a216586647216bd4700119f07bba6f13`、`7774e8694b31e3955171f96ba9e1a1ae3190c64e`。
- 本地 unittest/compile/Docker/Maven/PostgreSQL 未执行，状态为 `REMOTE_READBACK_VERIFIED / LOCAL_NOT_RUN`。未触发 Workflow、未创建 PR、未合并、未部署；PEP 保持 OFF。


- §90 后续校正：将本地 checkout 等价检查设为后续本地步骤的显式前置条件；Java/Maven 版本探针只依赖 checkout，不被误识别为 Maven 集成测试套件，也不依赖数据库初始化或自身。Inventory 的本地预检序号调整为 0、1，原 Workflow 步骤顺延；Maven suite coverage gate 排除 Java 版本探针。补充提交：Runner `9b7b7c1e46d22985800047f82e5ecd324e7be653`；相关测试依赖夹具修正见 `efac7d9599c22a3c99e4349566b4198d9f6e3614`、`7774e8694b31e3955171f96ba9e1a1ae3190c64e`。
