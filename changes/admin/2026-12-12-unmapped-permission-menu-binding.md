# 历史未关联权限归入菜单资源树

日期：2026-12-12  
项目：onevue-admin / onevue-webflux  
关联：Backend Issue #1464

## 用户要求

将未关联菜单的历史权限添加到对应菜单下面，继续推进权限模块下一阶段。最终菜单管理以一棵统一资源树维护目录、菜单和按钮权限；BUTTON 必须是 MENU 子节点，不再作为独立页面或平行授权资源。

## 当前主干事实

Admin `src/pages/admin/MenuPage.tsx` 当前通过一次 `fetchAuthorizationResourceCatalog()` 读取：

- `menus`：菜单资源树；
- `unmappedPermissions`：历史上尚未关联菜单按钮节点的权限；
- `menuDataPolicySummaries`：菜单数据策略摘要。

当前 `PermissionPage` 仍作为菜单树外的历史未关联权限治理面板。目录接口中的未关联权限字段只有 `id/code/name/status/selected`，没有菜单归属字段或服务端候选关系。普通 BUTTON 已通过菜单 `type=3` 子节点表达，不能把这两种情况混为一谈。

`MenuSaveRequest` 支持 `parentId/type/permission`，但不能仅凭前端接口形状推断后端 `MenuController.syncPermission()` 对既有权限记录会幂等复用。必须先核实其数据库唯一约束、写入/更新语义及角色授权关系维护行为。

## 目标交互

1. 未关联权限在菜单资源树内部以“待归属”治理分组呈现，不再成为独立平行页面。
2. 每条历史权限提供“归属菜单”操作，管理员明确选择目标 MENU 后，作为该 MENU 下的 BUTTON 子节点呈现。
3. 归属成功后，同一统一资源树响应将其从 `unmappedPermissions` 移入对应 MENU.children。
4. 归属建议可按权限编码、模块名、接口路径生成，但只作为候选，不自动提交；无法判断的记录留在待归属分组。
5. 保留既有三分区角色授权保存语义；归属后按现有 authorization_revision 机制处理并发和快照失效。

## 数据完整性与安全要求

- 精确复用既有 permission ID/code；保留 name、status、租户/GLOBAL 作用域及全部 role_permission 关系。
- 禁止删除重建权限记录、改写 permission code、重置角色授权或把历史授权静默迁移给其他菜单。
- 归属操作必须验证目标菜单存在、类型为 MENU、租户/作用域允许、权限编码唯一、权限当前确属 unmapped。
- 重复提交必须幂等；并发修改必须返回明确 revision conflict；事务失败不得留下半迁移状态。
- 未确认归属的权限不可自动删除或隐藏。
- 该映射只改变资源树归属，不改变后端 API 的实际鉴权规则；每个 API 仍由服务端强制授权。

## 实施顺序

### 阶段 A：后端语义核实

检查 `MenuController.syncPermission()`、菜单保存服务、权限 Repository、`onevue_permission` 唯一约束、`onevue_role_permission` 外键/关系及租户字段。形成“已有权限复用”证据；若现有保存 API 不具备安全幂等语义，新增专用归属命令，不复用普通 CRUD 写入。

### 阶段 B：后端归属命令与统一资源树

实现带 revision/幂等校验的归属操作；事务中完成菜单 BUTTON 子节点创建/关联与资源目录一致性校验，保留历史权限身份和授权关系。统一目录返回中，成功归属的记录只出现在目标 MENU.children，不再出现在 unmapped 集合。

### 阶段 C：Admin 单树交互

移除树外独立历史权限面板，将待归属记录纳入菜单树管理视图；提供目标菜单选择、归属确认、失败提示、刷新与缓存失效。按钮权限的新增/编辑仍在所属菜单节点下完成。

### 阶段 D：验收

- 已归属权限不再出现在待归属分组，且作为正确 MENU 的 BUTTON 子节点返回。
- 原 permission ID/code/name/status 不变。
- 所有角色的 role_permission 关联前后完全一致。
- 归属前后既有 API 权限码行为不变。
- 跨租户、GLOBAL/TENANT、禁用菜单、重复 code、已归属记录、并发 revision 冲突均有正反向测试。
- 失败事务无部分写入；重复命令幂等。
- MenuPage 初次加载只调用一次统一资源树 GET；归属后刷新同一资源树，不额外请求权限目录。
- 本地与在线验收独立记录 exact SHA、命令、退出码、测试数、失败数和日志路径；未执行标记 NOT_RUN/NOT_VERIFIED。

## 当前状态

- Admin 主干源码已静态复核：统一资源目录单次加载已存在，但历史未关联权限仍在树外治理面板。
- Backend Issue #1464 已记录上述下一阶段方案与安全门禁。
- 本文为实施记录/验收标准，不代表产品代码已修改。
- 本地测试：NOT_RUN；在线验收：NOT_RUN（尚未为本文触发验收）。
- 不合并、不部署，不改生产授权数据。
