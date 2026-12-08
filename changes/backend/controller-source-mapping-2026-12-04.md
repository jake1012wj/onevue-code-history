# Backend 主线 Controller 与权限源码映射（第一批，2026-12-04）

## 1. 本轮核验范围

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`main`
- 核验方式：GitHub main 递归 Git Tree + 直接读取 raw 源码。
- 重要限制：本文件是第一批 Controller 源码映射，不代表模块全部 API 已盘点完毕；没有读取的 Controller、Service、Repository、Entity、DDL 和测试仍标记 NOT_RUN。

## 2. 源码树证据

本轮读取 `GET /repos/jake1012wj/onevue-webflux/git/trees/main?recursive=1`：

- Tree 条目：3457
- truncated：false
- 已确认 Controller 路径：
  - System：`onevue-system/src/main/java/com/onevue/system/controller/UserController.java`
  - System：`onevue-system/src/main/java/com/onevue/system/controller/MenuController.java`
  - System：`onevue-system/src/main/java/com/onevue/system/admin/controller/DataPolicyController.java`
  - File：`onevue-file/src/main/java/com/onevue/file/FileManagerController.java`
  - File：`onevue-file/src/main/java/com/onevue/file/controller/FileObjectQuarantineReviewController.java`
  - BPM：`onevue-bpm/src/main/java/com/onevue/bpm/controller/BpmController.java`
  - BPM：`onevue-bpm/src/main/java/com/onevue/bpm/support/BpmTenantContext.java`

## 3. System：用户 API 第一批

源码：`onevue-system/src/main/java/com/onevue/system/controller/UserController.java`

已直接读取并核验的类级信息：

- Controller 根路径：`/system/user`
- 依赖：`UserService`、`RoleService`、`PermissionService`、`AdminService`、`LoginUnlocker`、`UserUnlockGuard)。
- 当前用户上下文通过 `SecurityUtils` 和 `TenantContext.requireTenantId()` 读取。

已直接核验的接口：

| 方法 | 路径 | 权限表达式 | 功能 |
|---|---|---|---|
| POST | `/system/user/save` | ADMIN/TENANT_OWNER/TENANT_ADMIN 且 `system:user:edit` | 创建用户 |
| GET | `/system/user/password/state` | `isAuthenticated()` | 当前用户初始密码状态 |
| POST | `/system/user/password/change` | `isAuthenticated()` | 修改本人密码 |
| PUT | `/system/user/profile` | `isAuthenticated()` | 修改本人资料 |
| POST | `/system/user/security-question` | `isAuthenticated()` | 修改本人密保问题 |
| GET | `/system/user/info` | `isAuthenticated()` | 查询当前用户信息、权限和角色 |
| GET | `/system/user/list` | `system:user:list` | 用户列表 |
| GET | `/system/user/page` | `system:user:list` | 用户分页；page 最小 1、size 限制 1–100，响应头 `X-Total-Count` |
| GET | `/system/user/export` | 管理角色且 `system:user:edit` | CSV 导出 |
| POST | `/system/user/import` | 管理角色且 `system:user:edit` | CSV 导入 |
| POST | `/system/user/batch-delete` | 管理角色且 `system:user:delete` | 批量删除 |

注意：上述为本轮读取片段中已核验的接口，不代表 UserController 的完整接口清单；需要继续读取剩余源码后补齐。分页接口返回 Flux，并通过响应头传递总数，不应在前端假定它一定是统一 Page DTO。

## 4. System：菜单 API 第一批

源码：`onevue-system/src/main/java/com/onevue/system/controller/MenuController.java`

- 根路径：`/system/menu`
- 依赖：`OnevueMenuService`、`OperationAuditLogger`、`DatabaseClient`。
- 菜单查询要求租户上下文；用户菜单查询同时使用当前用户 ID 和租户 ID。

已直接核验的接口：

| 方法 | 路径 | 权限表达式 | 功能/边界 |
|---|---|---|---|
| GET | `/system/menu/list` | `system:menu:list` | 当前租户可见菜单（全局 + 租户） |
| GET | `/system/menu/findAllList` | `system:menu:list` | 菜单树 |
| GET | `/system/menu/findAllList/page` | `system:menu:list` | 根节点分页，保留完整子树；响应头 `X-Total-Count` |
| GET | `/system/menu/findListByParentId` | `system:menu:list` | 按父节点查询 |
| GET | `/system/menu/findListByUserId` | `isAuthenticated()` | 当前用户菜单 |
| GET | `/system/menu/findListByUserId/page` | `isAuthenticated()` | 当前用户菜单根节点分页 |
| POST | `/system/menu/save` | 管理角色且 `system:menu:edit` | 保存菜单；调用租户/平台管理员上下文并记录审计 |

菜单树分页是对根节点列表分页，不是对子节点逐行分页。过滤逻辑保留命中节点的祖先，并在节点自身命中时保留完整子树。不能将其描述为数据库层分页：源码先取得菜单树、过滤，再在内存中切片。

## 5. File：隔离审核 API

源码：`onevue-file/src/main/java/com/onevue/file/controller/FileObjectQuarantineReviewController.java`

- 根路径：`/file/object-quarantine/reviews`
- 类级权限：`system:file:object:review`，覆盖类内所有接口。
- Reviewer 和 tenant 均从已认证 `LoginUser` principal 读取；不接受客户端传入 tenantId。
- tenantId 必须可解析为正数；userId 必须为正数。
- 决策备注最大长度 1000。
- 列表 limit 默认 50，范围 1–100。

| 方法 | 路径 | 功能 |
|---|---|---|
| GET | `/file/object-quarantine/reviews` | 当前租户待审核列表 |
| GET | `/file/object-quarantine/reviews/history` | 当前租户审核历史 |
| POST | `/file/object-quarantine/reviews/{reviewId}/approve` | 批准；状态不匹配返回 409 |
| POST | `/file/object-quarantine/reviews/{reviewId}/reject` | 拒绝；状态不匹配返回 409 |

Repository SQL、审计落库、并发条件更新和 Flyway DDL 尚未在本轮直接读取，均为 NOT_RUN。

## 6. BPM：租户上下文和 API 第一批

源码：
- `onevue-bpm/src/main/java/com/onevue/bpm/controller/BpmController.java`
- `onevue-bpm/src/main/java/com/onevue/bpm/support/BpmTenantContext.java`

BpmTenantContext：

- 只从 Spring Security 已认证上下文中的 JWT 读取 `userId`、`tenantId`、`username`。
- `tenantId` 缺失或格式不正确时抛出错误。
- Flowable tenantId 使用租户 ID 的字符串形式。
- 不信任前端传入的 tenantId/Header。
- 该类直接依赖 `SecurityContextHolder`，需要在 WebFlux/Reactor 调度切换和安全上下文传播场景继续核验；本轮未执行运行测试，不能据此认定上下文传播全链路正确。

BpmController 已直接核验的接口：

| 方法 | 路径 | 权限表达式 | 功能/租户边界 |
|---|---|---|---|
| GET | `/bpm/health` | 无显式 PreAuthorize | 引擎健康和定义数量；需要继续核验 SecurityWebFilterChain 是否允许匿名访问 |
| GET | `/bpm/definitions` | `bpm:definition:list` | Flowable 查询带当前租户 |
| GET | `/bpm/instances/history` | `bpm:instance:list` | 历史实例查询带当前租户 |
| PUT | `/bpm/definitions/{id}/category` | `bpm:category:edit` | Flowable 定义租户过滤；业务分类 SQL 同时使用 tenant_id |
| GET | `/bpm/definitions/{id}/xml` | `bpm:definition:list` | 先按当前租户查定义再读取 XML |
| DELETE | `/bpm/definitions/{id}` | `bpm:definition:delete` | 按当前租户定位定义后删除部署 |
| GET | `/bpm/instances/{id}/activities` | `bpm:instance:list` | 实例先按租户验证，再读取活动轨迹 |
| POST | `/bpm/deploy` | `bpm:model:deploy` | 部署时写入 Flowable tenantId |

本轮只列出已读取片段内的 API；BpmController 后续方法、其他 BPM Controller 及所有 Service/Repository 未完整核验。

## 7. 当前明确发现的风险与待核验项

1. MenuController 的根节点分页在内存构建完整菜单树后切片，数据量增长时需要评估；当前不能称为数据库分页。
2. UserController 的用户分页返回 Flux + `X-Total-Count`，前后端分页协议需要统一契约测试。
3. BpmTenantContext 直接读取 `SecurityContextHolder`。需通过 WebFlux 安全上下文传播测试验证异步执行时是否始终读取当前请求 JWT。
4. BpmController 的 `/bpm/health` 没有方法级 PreAuthorize；是否匿名可访问必须结合 SecurityWebFilterChain 规则确认。
5. BPM 历史活动查询按 processInstanceId 读取活动；虽然先校验同租户历史流程实例，仍需验证并发删除/引擎数据变化场景。
6. File 审核控制器的租户和审核人来源明确，但 Repository 的 SQL 租户过滤、审批状态 CAS、审计持久化尚未读取。

## 8. 验收状态

| 检查 | 状态 | 证据 |
|---|---|---|
| Backend main 递归 Tree | PASS | 3457 条、truncated=false |
| System UserController 源码读取 | PASS | 本轮 raw 源码读取 |
| System MenuController 源码读取 | PASS | 本轮 raw 源码读取 |
| File Quarantine Controller 源码读取 | PASS | 本轮 raw 源码读取 |
| BPM BpmController 源码读取 | PASS | 本轮 raw 源码读取 |
| BPM BpmTenantContext 源码读取 | PASS | 本轮 raw 源码读取 |
| Controller 完整 API 清单 | NOT_RUN | 尚未读取所有 Controller 完整内容 |
| Service/Repository/Entity/DDL 映射 | NOT_RUN | 未完成调用链追踪 |
| 权限集成测试 | NOT_RUN | 未执行 |
| WebFlux JWT 上下文传播测试 | NOT_RUN | 未执行 |
| Maven/JUnit/PostgreSQL | NOT_RUN | 本轮没有本地运行环境 |

## 9. 下一轮执行

1. 读取并映射 UserController 剩余接口，以及 MenuController 剩余接口。
2. 读取 FileManagerController 全量源码，逐个列出上传、列表、下载、Range、分享、删除 API 和权限。
3. 读取 BpmModelController、BpmDefinitionController、BpmFormController、BpmScriptController、BpmCategoryController，形成完整 BPM API/权限矩阵。
4. 从每个 Controller 跟踪到 Service、Repository、Entity 和 Flyway SQL。
5. 将逐项结果写入对应模块功能契约和变更历史；任何未读取/未运行项保持 NOT_RUN。
6. 所有新增说明使用中文，保留源码标识符、路径、权限码原样。

## 10. 结论

本轮首次通过仓库 Tree 和 raw 源码，建立了 System 用户/菜单、File 隔离审核、BPM 租户上下文/API 的直接源码映射。该成果可用于继续完善模块功能历史，但不代表 API 全量盘点、权限验证或运行验收已经完成。
