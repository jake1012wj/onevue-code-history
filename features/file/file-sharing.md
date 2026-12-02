# 文件分享

- feature_key: `file.file-sharing`
- menu: 文件分享
- path: `/extension/files/file-shares`
- component: `system/FilePage` (section=share)
- permission: `system:file:list`
- status: IMPLEMENTED (menu seed and route section exist)

## 目标
查看和管理当前用户/租户授权的文件分享关系。

## 安全约束
分享链接需受期限、权限、目标用户/租户和撤销状态约束；不得泄露对象存储原始凭证。

## 验收
分享创建/查询/撤销、过期、权限范围、下载授权、租户隔离和审计。
## 待核实
分享类型、链接策略、API 和可管理对象范围。
