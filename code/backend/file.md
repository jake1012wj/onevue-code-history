# onevue-file：文件管理、存储与对象治理

- Maven 模块：onevue-file
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：FileManagerController.java blob 3e964ee9e774b1c8214a720224a9fb63616ca7e5；FileManagerService.java blob 70eb2ed182edbc87c621c3cb2175d1757c0acb29
- 状态：SOURCE_RECONCILED（主业务入口、存储适配、对象完整性与隔离审查接口已定位）

## 功能范围

1. 文件列表与分页：GET /file/files、GET /file/files/page；支持 scope、keyword、tag、folderId、page/size/sort，分页通过 X-Total-Count 返回总数。
2. 文件上传、读取/下载、删除、复制、分享、标签和文件夹管理；统一通过 FileStorageProvider 抽象存储对象。
3. UEditor 上传兼容入口。
4. 存储 Provider 注册与能力协商：LocalFileStorageProvider、PluginFileStorageProvider、CanonicalStorageKeyFileStorageProvider、CapabilityAwareFileStorageProvider。
5. 对象清单、物理完整性检查、checksum recheck、孤儿对象候选、隔离与人工审核。
6. 后台对象清理、库存扫描、一致性扫描、隔离审核 Worker。
7. 内部 AI Studio 输入资产统计和内部 metrics。

## 数据与权限

- 主 API 根路径 /file，要求认证；文件列表使用 system:file:list 权限。
- 文件元数据按 tenant_id、uploader、共享范围、用户授权和数据范围过滤；业务附件继承父消息/推送对象的可见性。
- 文件对象完整性和隔离审核接口使用 system:file:object:review；审核者和租户从认证 LoginUser 推导，不能从请求体覆盖。
- 存储 key 不应暴露给无权限客户端；文件下载需校验实际对象可见性。
- 上传内容不可信；内联文档响应使用 sandbox CSP，不能继承 SPA 允许 inline script 的宽松策略。
- Range 读取必须使用 Provider 原生有界读取能力；不支持时 fail closed，禁止全量下载再 skip。

## 存储一致性与治理

- 上传使用 staging/metadata 流程，必须核对对象写入成功与元数据事务的补偿边界。
- 对象清理、复制、版本快照和删除需要 operation lock/idempotency，避免并发覆盖和孤儿对象。
- Integrity 状态：NOT_CHECKED、MATCH、MISMATCH、UNAVAILABLE；物理状态包括 UNVERIFIED、PRESENT、MISSING、UNSAFE_PATH、ORPHAN_CANDIDATE、QUARANTINED。
- Quarantine 审核包含 pending/history、approve/reject、reviewer、reason/note；审核决策必须 tenant-scoped 并留痕。
- 文件域当前未在 onevue-file 自身目录发现 Flyway migration；共享文件元数据表来自平台历史 schema，后续需核对迁移归属与最小权限，不得误称文件域已有独立 Flyway history。

## 关键源码

FileManagerController、FileManagerService、FileStorageProviderRegistry、FileObjectInventoryRepository、FileObjectConsistencyWorker、FileObjectCleanupWorker、FileObjectQuarantineReviewWorker、FileObjectIntegrityController、FileObjectQuarantineReviewController。

## 验收

租户/用户/数据范围、分享撤销、业务附件继承、上传 staging 补偿、checksum、Range 内存边界、存储 Provider 能力、对象清理并发、隔离审核、恶意内容 CSP、下载头、超大文件和存储后端故障。当前 Maven/PostgreSQL/真实对象存储 NOT_RUN。
