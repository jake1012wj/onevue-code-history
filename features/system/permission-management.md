# 权限管理

- feature_key: `system.permission-management`
- menu: 权限管理
- path: `/system/permission`
- component: `system/PermissionPage` / React `PermissionPage`
- permission: `system:permission:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
维护权限资源目录与权限码，供菜单、按钮、API 和角色授权使用。

## 功能边界
权限资源定义与角色授权分离；权限码必须稳定、唯一、可追溯。不能把隐藏菜单等同于删除权限。

## 验收
权限目录查询、创建/编辑（若允许）、唯一性、权限码引用、角色授权联动、删除被引用保护、租户/平台范围和缓存刷新。

## 待核实
页面 CRUD 范围、权限资源分类、API 与权限码映射、数据表字段。

## 2026-12-10 框架调整开发基线

权威专项计划：`knowledge/authorization-priority-execution-plan-20261210.md`。本契约定义功能范围；具体接口和实现必须以当前 `onevue-webflux/main`、`onevue-admin/main` 的精确 SHA 复核，不得从历史验收分支继承实现。

### 领域对象与页面职责
- **资源目录（Resource Catalog）**：维护菜单、按钮/权限码等可授权资源的定义、层级、状态和归属。
- **角色授权快照（Role Grants Snapshot）**：展示某个角色当前已授予的菜单、按钮/权限码及适用范围；它是授权关系，不是资源定义。
- **当前用户有效授权快照（Effective Authorization Snapshot）**：用于核实当前主体最终可访问的资源；不得用管理员资源目录或角色配置快照冒充。
- 孤儿权限/未映射权限必须可被发现并保留兼容处理；迁移完成前不得静默删除或丢弃。

### 安全与数据边界
- 资源目录读取和修改必须执行后端权限校验、租户归属校验和资源状态校验；前端隐藏按钮不是安全边界。
- GLOBAL 与 TENANT 资源必须明确区分；不能只根据角色名称推断跨租户权限。
- 权限码唯一性、资源引用、删除保护和审计由服务端最终保证。
- 菜单数据策略摘要只表示配置状态；不得宣称其已对列表、详情、写入、统计、导出、下载或后台任务执行过滤。
- ABAC PDP/PEP 是后续分阶段能力；Phase 0 盘点和 RBAC 兼容语义未完成安全评审前，不得接入生产放行决策。

### 开发顺序
1. 盘点全部资源类型、权限码、表结构、租户字段、软删除状态和引用关系。
2. 核实 Resource Catalog API、Role Grants Snapshot API、Effective Snapshot API 的 DTO、revision、权限点和调用位置；未从源码确认的字段/接口写 UNKNOWN。
3. 保留旧授权 API 兼容，先完成目录/快照契约与 Admin 页面边界，再推进版本化原子授权命令。
4. 每个 Endpoint 方法上方必须标注真实调用位置；前端记录 API 文件、导出函数、页面/组件和处理函数，内部调用记录类/方法/触发场景。
5. 新增或修改接口时同步更新本契约、调用链清单和中文注释。

### 验收矩阵（按变更范围选择）
- 资源目录：租户/平台隔离、资源层级、权限码唯一性、未映射资源、引用保护、审计。
- 角色联动：资源目录与角色快照区分、缓存刷新、旧接口兼容、无权限用户拒绝。
- 安全边界：跨租户 ID 猜测、伪造租户上下文、禁用资源、孤儿权限和失败回滚。
- 文档门禁：Endpoint 调用位置统计与未核实清单；功能契约和菜单目录同步。
- 本地 Runner 未执行时一律 NOT_RUN；只有精确 SHA 的本地证据完整才可 PASS。
