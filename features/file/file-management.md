# 文件管理

- feature_key: `file.file-management`
- menu: 文件管理
- path: `/content/files`（历史入口 `/extension/files`）
- component: `system/FilePage` (section=files)
- permission: `system:file:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理文件对象、元数据、版本、完整性和访问权限。

## 验收
上传/下载、文件夹、版本、校验和、预览、软删除/回收、对象存储失败恢复、租户隔离和授权下载。
## 待核实
页面支持的上传/预览操作、存储 Provider、API、分页和权限细分。
