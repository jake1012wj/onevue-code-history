# V328 导航目录事务锁序门槛补充（2026-12-25）

## 变更对象

- Backend：`jake1012wj/onevue-webflux`
- 分支：`docs/v328-navigation-lock-order-gate-20261225`
- 文档：`apidoc/统一架构边界与标准验收流程.md`
- 提交：`7f7a22d5a2413c5357f7d973f75b480893608ff6`
- 文档 Blob：`f699b48bcc84f4511971cd32b3bf6b21d103357b`
- 新增章节：`A.29.4.9 导航目录事务锁序与原子性验收门槛`

## 本次确认

1. 菜单写路径当前先取得 menu-tree advisory lock；未先取得 RBAC GLOBAL registry 行锁。
2. 通用 RBAC Resource/Action 写仓储自行锁 GLOBAL registry、变更目录、递增 revision 并写 RESOURCE_CATALOG Outbox。菜单服务不能持有 menu-tree 锁后再调用它们。
3. N2 必须由独立导航目录 Command Repository/Adapter 统一事务，严格按 registry → menu-tree → 菜单及资源目录写入 → 单次 revision → Outbox 执行。
4. 必须增加真实 PostgreSQL 锁顺序、并发串行化、事务回滚、revision/Outbox 一致性测试。
5. 菜单删除/恢复与 V328 迁移尚未实现；PEP 和 Outbox Worker 维持关闭。

## 回读验证

- 远程重新读取工作分支文件，确认 Blob 为 `f699b48bcc84f4511971cd32b3bf6b21d103357b`。
- 确认 `A.29.4.9`、registry/advisory 锁顺序、`LOCAL_NOT_RUN` 和未完成边界均存在。
- 本次仅为文档约束补充，不修改业务源码，不创建 PR，不合并，不部署。

## 验收状态

- 远程文档写入与回读：PASS
- Java/Maven 测试：NOT_RUN（当前会话无本地仓库工作区）
- PostgreSQL 集成测试：NOT_RUN
- V328 Migration：NOT_IMPLEMENTED
- 菜单逻辑删除/恢复：NOT_IMPLEMENTED
- 导航目录事务适配器：NOT_IMPLEMENTED
- PEP：OFF
- Outbox Worker：OFF
