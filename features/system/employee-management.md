# 员工档案

- feature_key: `system.employee-management`
- menu: 员工档案
- path: `/system/employee`
- component: `system/EmployeePage` / React `EmployeePage`
- permission: `system:employee:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
维护员工档案及其与用户、机构、公司、岗位的关联。

## 关键约束
员工档案与登录用户是不同实体；用户 CRUD 可能同步创建/更新员工记录，但不能无条件合并生命周期。

## 验收
员工 CRUD、员工编码唯一、用户关联、机构/公司/岗位引用、状态、删除约束、租户隔离和历史用户兼容。
## 待核实
完整字段、用户/员工双向绑定策略、API 和删除级联。
