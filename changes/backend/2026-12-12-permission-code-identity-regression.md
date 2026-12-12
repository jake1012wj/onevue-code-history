# 权限挂载历史编码身份回归修复记录

日期：2026-12-12

## 背景与风险

权限挂载功能进入 Backend 主干后，复核最终主干文件发现历史权限编码被 `trim()`。权限编码是授权关联的身份字段，不是展示文本。对其做规范化会改变原始身份，可能使菜单 BUTTON.permission 与权限目录 code、角色权限关联 permission_code 不再逐字一致。

## 主干与修复分支证据

- Backend 主干基线：`647403ba6813d7c8809ec9944de5250343247f47`
- 主干问题文件 Blob：`81e1583b64a306dafada3236518efecb95e96e1f`
- 原功能分支正确实现 Blob：`4f061971dd9da0ba8c35f4a8997173aaca1d2ce3`
- 修复 PR：[#1684](https://github.com/jake1012wj/onevue-webflux/pull/1684)
- 修复分支：`fix/authz-preserve-historical-permission-code-20261212`
- 修复 Head：`eff788765f371f299974c0173157c51dbeab283f)
- 修复提交：`c0c072c6d045a46c1aeb01139c8984ff039ab012`（源码）；`eff788765f371f299974c0173157c51dbeab283f`（测试）

## 修复范围

1. 查重比较使用权限编码原始值，不执行 trim。
2. 创建 BUTTON 时原样复制历史权限编码。
3. 增加首尾空格编码的精确保留回归测试。
4. 恢复并覆盖锁顺序、锁获取失败关闭等既有测试边界。
5. 保持变更仅涉及挂载服务与对应单元测试，不改权限目录和 role_permission 关联。

## 验收状态（按实际查询记录）

Backend PR #1684 Run：`48968355850`（Run #10053），Head：`eff788765f371f299974c0173157c51dbeab283f`。

最近查询时：
- Alert adapter security smoke：QUEUED
- Unit tests：QUEUED
- PostgreSQL integration tests：QUEUED
- 本地 Maven/JUnit：NOT_RUN
- PostgreSQL 服务级事务与并发验收：NOT_RUN / NOT_VERIFIED

Admin 主干 Run：`48967987743`（Run #3034），Head：`2d53c3974e0c7c900f0da2da2953d2f93f54cfdb`。最近查询的 Admin page standard unit tests、Changed admin page standard、Typecheck and build 均为 QUEUED。

以上排队状态不构成通过。不得将 Mock、静态分析或 repository-only SQL 测试等同于真实 Spring R2DBC service transaction 验收。

## PostgreSQL 服务级验收缺口

必须使用隔离测试数据库、完整权限/菜单/角色关联 schema、独立连接和生产式 R2DBC TransactionManager/Spring transactional proxy，覆盖：

1. 成功挂载后原 permission 与 role_permission 关联不变。
2. BUTTON 写入后注入失败，整个事务回滚。
3. 两个独立连接并发将同一 permission 挂载到不同 MENU，只有一个成功创建。
4. attach 与 permission code 更新/删除竞争，验证锁顺序与保护规则。
5. GLOBAL/TENANT 同编码隔离。
6. 同一事务重复获取 advisory lock 不死锁，释放符合预期。

## 操作边界

PR #1684 当前为 Draft/Open，未合并、未部署。未获得明确授权前不合并、不部署。验收结论以对应 SHA 的实际运行记录为准。
