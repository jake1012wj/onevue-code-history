# 安全审计

- feature_key: `system.security-audit`
- menu: 安全审计
- path: `/system/security-audit`
- component: `system/SecurityAuditPage` / React `SecurityAuditPage`
- permission: `system:security:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
统一查询安全相关审计，包括菜单授权审计和按用户审权限能力。

## 菜单合并规则
旧菜单 `/system/menu-audit`（按菜单审计）和 `/system/user-audit`（按用户审权限）由 `onevue-menu-security-audit-merge.sql` 隐藏并收敛到安全审计页；两条 React route 仅作兼容，不应重新显示为独立菜单。

## 验收
安全事件查询、用户/角色/菜单权限视角、授权差异、分页筛选、审计不可篡改、租户隔离和敏感信息脱敏。
## 待核实
当前页面 tabs/区块、查询 API、权限差异计算和当前 local acceptance。
