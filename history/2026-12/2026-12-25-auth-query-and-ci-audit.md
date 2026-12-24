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
