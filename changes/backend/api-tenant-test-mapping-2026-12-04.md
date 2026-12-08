# Backend 第二批 API、租户数据边界与测试映射（2026-12-04）

## 1. 核验范围与证据口径

- 源仓库：`jake1012wj/onevue-webflux`
- 分支：`main`
- 直接读取文件：FileManagerController、FileManagerService、BpmModelController、BpmDefinitionController、BpmFormController、BpmScriptController、BpmCategoryController、BpmModelService、BpmFormService、BpmScriptService、DataPolicyController、DictController。
- 本轮使用 GitHub main 递归 Tree 定位文件，并逐个读取 raw 源码。
- 本文件记录源码可见事实；未读取的 SQL migration、运行结果、全量测试仍标记 NOT_RUN。

## 2. File 模块：FileManager API 清单

Controller：`onevue-file/src/main/java/com/onevue/file/FileManagerController.java`
根路径：`/file`；类级权限：`isAuthenticated()`。

| 方法 | 路径 | 权限 | 功能 |
|---|---|---|---|
| GET | `/file/files` | `system:file:list` | 文件列表，scope/keyword/tag/folderId |
| GET | `/file/files/page` | `system:file:list` | 分页，响应头 X-Total-Count |
| POST | `/file/files/upload` | `system:file:upload` | 上传，支持 tags/shared/folderId/provider |
| POST | `/file/ai-studio/input-assets` | `ai:studio:workflow:write` | 上传 AI Studio 输入资产 |
| GET | `/file/ai-studio/input-assets` | `ai:studio:workflow:write` | 当前用户输入资产列表 |
| GET | `/file/ai-studio/input-assets/{id}/preview` | `ai:studio:workflow:write` | 当前用户输入资产预览 |
| POST | `/file/files/editor-upload` | `system:file:upload` | 富文本编辑器上传 |
| GET | `/file/files/{id}/editor-content` | `system:file:upload` | 富文本内容读取 |
| GET | `/file/ai-studio/input-assets/{id}/content` | `system:file:read` | 受短期委托令牌约束的输入资产读取 |
| GET | `/file/ai-studio/generated-assets/{assetId}/probe-content` | `system:file:read` | 生成资产探测内容 |
| GET | `/file/files/{id}/download` | `system:file:read` | 文件下载 |
| GET | `/file/ai-studio/generated-assets/{assetId}/preview` | `ai:studio:execution:read` | 生成资产预览 |
| GET | `/file/ai-studio/generated-assets/{assetId}/download` | `ai:studio:execution:read` | 生成资产下载 |
| PUT | `/file/files/{id}` | `system:file:edit` | 更新文件元数据 |
| GET | `/file/files/{id}/preview` | `system:file:read` | 文件预览 |
| POST | `/file/files/{id}/share` | `system:file:edit` | 共享文件 |
| POST | `/file/files/{id}/shares` | `system:file:edit` | 创建/更新共享对象 |
| GET | `/file/files/{id}/shares` | `system:file:read` | 查询共享对象 |
| POST | `/file/files/{id}/restore` | `system:file:delete` | 恢复文件 |
| DELETE | `/file/files/batch` | `system:file:delete` | 批量删除 |
| DELETE | `/file/files/{id}` | `system:file:delete` | 删除文件 |
| POST | `/file/files/batch-move` | `system:file:edit` | 批量移动 |
| GET | `/file/files/{id}/versions` | `system:file:read` | 版本列表 |
| POST | `/file/files/{id}/versions` | `system:file:upload` | 上传新版本 |
| GET | `/file/files/{id}/versions/{versionId}/download` | `system:file:read` | 下载历史版本 |
| POST | `/file/files/{id}/versions/{versionId}/restore` | `system:file:edit` | 恢复历史版本 |
| GET | `/file/folders` | `system:file:list` | 文件夹列表 |
| POST | `/file/folders` | `system:file:folder` | 创建文件夹 |
| POST | `/file/folders/{id}/share` | `system:file:folder` | 文件夹共享 |
| DELETE | `/file/folders/{id}` | `system:file:folder` | 删除文件夹 |
| POST | `/file/files/{id}/move` | `system:file:edit` | 移动文件 |
| GET | `/file/tags` | `system:file:list` | 标签列表 |
| POST | `/file/tags` | `system:file:tag` | 创建标签 |
| DELETE | `/file/tags/{id}` | `system:file:tag` | 删除标签 |

### 2.1 FileManagerService 已核验的数据边界

源码：`onevue-file/src/main/java/com/onevue/file/FileManagerService.java`

- 文件列表统一过滤条件显式要求 `tenant_id = :tenantId` 且 `is_deleted = FALSE`。
- 可见性根据 scope、uploader_id、shared、分享记录、平台管理员标志和 `onevue_data_scope_visible(...)` 决定。
- 分享子查询同时校验 `onevue_file_share.tenant_id = :tenantId`。
- 下载前通过 `id + tenant_id + is_deleted` 定位文件，并再次调用可读性校验；共享访问也限定当前 tenant。
- AI Studio 输入资产读取增加 `uploader_id = :userId`、租户和数据范围约束；委托读取同时校验文件 ID、tenant 和 storage key。
- 上传先取得 `TenantContext.requireTenantId()`，存储 key 以 tenantId 作为前缀；对象操作锁也带 tenantId/provider/storageKey。
- 排序字段由 `SORT_COLUMNS` 白名单映射到真实列，非法字段回退默认排序，避免将原始用户排序字段直接拼接进 ORDER BY。

本轮未读取全部 Repository 和 migration，因此不能据此宣称数据库约束、索引、清理任务、对象存储补偿全链路已通过。

## 3. BPM 模块：模型、定义、表单、脚本、分类 API

### 3.1 模型

Controller：`BpmModelController`，根路径 `/bpm/models`。

| 方法 | 子路径 | 权限 |
|---|---|---|
| GET | `/` | `bpm:model:list` |
| GET | `/{id}` | `bpm:model:list` |
| POST | `/` | `bpm:model:create` |
| PUT | `/{id}` | `bpm:model:edit` |
| PUT | `/{id}/category` | `bpm:category:edit` |
| DELETE | `/{id}` | `bpm:model:delete` |
| GET | `/{id}/versions` | `bpm:model:list` |
| GET | `/{id}/versions/{version}` | `bpm:model:list` |
| PUT | `/{id}/xml` | `bpm:model:edit` |
| GET | `/{id}/xml` | `bpm:model:list` |
| POST | `/{id}/validate` | `bpm:model:list` |
| POST | `/{id}/import` | `bpm:model:edit` |
| GET | `/{id}/export` | `bpm:model:list` |
| POST | `/{id}/deploy` | `bpm:model:deploy` |

### 3.2 流程定义

Controller：`BpmDefinitionController`，根路径 `/bpm/definitions`。

| 方法 | 子路径 | 权限 |
|---|---|---|
| GET | `/{id}` | `bpm:definition:list` |
| POST | `/{id}/suspend` | `bpm:definition:suspend` |
| POST | `/{id}/activate` | `bpm:definition:activate` |

### 3.3 表单

Controller：`BpmFormController`，根路径 `/bpm/forms`。

| 方法 | 子路径 | 权限 |
|---|---|---|
| GET | `/` | `bpm:form:list` |
| POST | `/` | `bpm:form:edit` |
| PUT | `/{id}` | `bpm:form:edit` |
| DELETE | `/{id}` | `bpm:form:edit` |

### 3.4 脚本

Controller：`BpmScriptController`，根路径 `/bpm/scripts`。

| 方法 | 子路径 | 权限 |
|---|---|---|
| GET | `/` | `bpm:script:list` 或 `bpm:model:list` |
| GET | `/{id}` | `bpm:script:list` 或 `bpm:model:list` |
| POST | `/` | `bpm:script:edit` 或 `bpm:model:edit` |
| PUT | `/{id}` | `bpm:script:edit` 或 `bpm:model:edit` |
| DELETE | `/{id}` | `bpm:script:edit` 或 `bpm:model:edit` |
| POST | `/test` | `bpm:script:test` 或 `bpm:model:list` |

### 3.5 分类

Controller：`BpmCategoryController`，根路径 `/bpm/categories`。

| 方法 | 子路径 | 权限 |
|---|---|---|
| GET | `/` | `bpm:category:list` |
| GET | `/{id}` | `bpm:category:list` |
| POST | `/` | `bpm:category:edit` |
| PUT | `/{id}` | `bpm:category:edit` |
| DELETE | `/{id}` | `bpm:category:edit` |

### 3.6 BPM Service 租户隔离证据

直接读取：
- `BpmModelService.java`
- `BpmFormService.java`
- `BpmScriptService.java`

已核验：
- 三个 Service 均通过 `BpmTenantContext` 获取 tenant/user。
- Model Service 的类别、模型、模型版本查询/更新/删除 SQL 均可见 `tenant_id=?` 条件；模型与分类关联 JOIN 同时约束双方 tenant_id。
- Flowable 查询使用 `processDefinitionTenantId` / `processInstanceTenantId`，部署时写入 tenantId。
- Form Service 的列表、详情、更新和删除 SQL 可见 tenant_id 条件。
- Script Service 的列表、详情、更新和删除 SQL 可见 tenant_id 条件。

风险/待验证：
1. BPM Service 使用 JDBC 同步调用；需验证其在线程切换后读取的 SecurityContext 是否稳定，不能只靠源码静态判断。
2. 需要检查所有新增、复制、导入、部署、删除路径是否都保持 tenant_id；本轮只抽取了关键 SQL 证据。
3. 需要检查 Flowable 与业务表写入是否处于一致事务，以及部署失败补偿。
4. 脚本 test 权限表达式允许 `bpm:model:list`，这是源码现状；需产品确认这是预期授权，不能擅自改权限。

## 4. System：数据策略与字典

### 4.1 DataPolicyController

根路径：`/system/data-policy`。

- GET 查询和 PUT 更新均要求 `ADMIN`、`TENANT_OWNER`、`TENANT_ADMIN` 角色之一。
- tenantId 从 `TenantContext.requireTenantId()` 获取，不从请求参数读取。
- 可选策略仅为 `DENY`、`ADMIN`、`TENANT`。
- SQL 以 tenant_id 作为主键冲突键，按租户更新 `ownerless_visibility`。
- 默认值为 `ADMIN`。

注意：Controller 当前没有显式 `system:data-policy:read/write` authority，仅做角色约束。需核对菜单权限设计与角色授权是否一致。

### 4.2 DictController

根路径：`/system/dict`。

已核验接口与权限：
- GET `/{dictCode}`：`system:dict:list`，按受保护 GLOBAL 字典、当前 TENANT 字典优先级读取。
- GET `/type/list`：`system:dict:list`，通过 repository 查询可见字典。
- GET `/type/page`：`system:dict:list`，page 至少 1、size 1–100，响应头 X-Total-Count，排序字段经 ColumnWhitelists + SortSpec。
- POST `/type/save`：管理角色 + `system:dict:edit`。
- DELETE `/type/{id}`：管理角色 + `system:dict:delete`。
- GET `/data/{typeId}`：`system:dict:list`，先校验字典类型对当前租户可见。
- POST `/data/save`：管理角色 + `system:dict:edit`，先校验字典类型可见，再校验必填项和树父子关系。

字典规则明确禁止读取其他租户字典；受保护 GLOBAL 字典不可被租户覆盖。需要继续检查 DictRepository 的每个方法 SQL 和 Flyway 唯一约束。

## 5. 测试文件发现

通过 Backend main Tree 定位到以下测试文件：

- `onevue-file/src/test/java/com/onevue/file/FileManagerControllerAuthzTest.java`
- `onevue-file/src/test/java/com/onevue/file/FileManagerRangeHttpContractTest.java`
- `onevue-file/src/test/java/com/onevue/file/FileManagerServiceRangeTest.java`
- `onevue-system/src/test/java/com/onevue/system/admin/controller/DictControllerTest.java`
- `onevue-system/src/test/java/com/onevue/system/admin/service/DictTreeValidatorTest.java`

本轮只确认测试文件存在，未读取全部测试方法，也未执行测试。BPM 测试尚未建立明确映射，需继续从 Tree 中按 BPM 包和测试命名检索。

## 6. 本轮验收记录

| 项目 | 状态 | 证据/说明 |
|---|---|---|
| Backend main Tree 读取 | PASS | 递归 Tree 未截断 |
| FileManagerController API/权限映射 | PASS | 直接读取 Controller，提取全部映射注解 |
| FileManagerService 租户/数据范围 SQL | PASS | 直接读取 Service 并定位关键过滤 SQL |
| BPM 五类 Controller API/权限映射 | PASS | 直接读取 Controller 注解 |
| BPM Model/Form/Script 租户 SQL 抽查 | PASS | 直接读取 Service 关键 SQL |
| DataPolicy/Dict Controller 读取 | PASS | 直接读取 Controller |
| 测试文件路径发现 | PASS | Tree 中存在对应测试路径 |
| 测试用例语义核验 | NOT_RUN | 尚未逐项读取测试方法 |
| Flyway DDL/索引/约束映射 | NOT_RUN | 尚未读取 migration |
| Maven/JUnit/PostgreSQL 执行 | NOT_RUN | 本轮没有本地运行环境 |
| WebFlux/JWT 上下文传播 | NOT_RUN | 需要运行集成测试 |

## 7. 下一轮实施顺序

1. 读取 FileManagerControllerAuthzTest、Range HTTP contract 和 Service Range tests，逐项映射到 API。
2. 读取 BPM 全部 Controller、Service、Repository/JDBC SQL 和 Flyway 表结构，建立租户边界闭环。
3. 读取 Dict repositories 与相关 migration，核对 GLOBAL/TENANT 唯一性及跨租户读写。
4. 对 DataPolicy 增加/核验权限码契约和 tenant isolation 测试；未经测试前不改授权行为。
5. 核对前端 File/BPM/Dict 页面调用路径、分页协议和 permission code。
6. 将确认的功能、权限、数据约束、测试和源码 SHA 逐模块同步到 code-history；未验证内容继续标 NOT_RUN。

## 8. 结论

本轮已将 File 模块 API 清单扩展到上传、AI Studio 资产、下载预览、分享、回收恢复、版本、文件夹和标签；将 BPM 模型、定义、表单、脚本、分类 API 与服务层租户 SQL 建立初步映射；并补充 DataPolicy 与 Dict 的租户策略。该成果是源码静态核验，不等同于测试通过或产品功能验收。
