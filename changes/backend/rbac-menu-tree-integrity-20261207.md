# Backend RBAC 菜单树完整性补强

## 变更信息

- 仓库：`jake1012wj/onevue-webflux`
- PR：[#1475](https://github.com/jake1012wj/onevue-webflux/pull/1475)
- PR 状态：`CLOSED`、未合并；本记录不推断关闭原因，也不自动重开。
- 分支：`fix/rbac-menu-tree-integrity-20261207`
- 基线 main：`b391cf87b4a98f196e3c84313d3c709046c7d461`
- 当前分支 HEAD：`e5d09e06d45bde74f39a997c11831559d84f630c`
- 变更文件：2
- 比较结果：ahead 3 / behind 0

## 背景与风险

授权资源树通过菜单实体的 `parentId` 关系组装嵌套菜单和按钮节点。此前构建过程以菜单主键作为 Map 键，重复主键会覆盖前一节点；循环父级关系可能导致根节点无法到达，或在存在可达入口时触发递归溢出。两种情况都会破坏资源树完整性。

## 实施内容

- 拒绝空节点或空主键，避免构造无效资源节点。
- 使用 `putIfAbsent` 检测重复菜单主键，发现重复时明确拒绝，不再静默覆盖。
- 在递归构建响应前，沿真实父级引用进行线性链路检查；自引用和多节点循环均明确拒绝。
- 保留既有租户目录兼容语义：父级不在当前可见菜单集合中的节点仍作为根节点返回。
- 不通过权限码字符串推断父菜单，不修改认证、Session、TenantContext、RBAC evaluator、数据库结构或授权写入接口。

## 测试增量

新增 `AuthorizationMenuResourceTest`，覆盖：

- null 菜单节点拒绝；
- 重复菜单 ID 拒绝；
- 两节点循环父级拒绝；
- 自引用父级拒绝；
- 缺失父级节点仍作为根节点返回。

## 数据模型边界

当前 `OnevueMenu` 包含 `scopeType`，角色实体包含 `dataScope`、`bizScope` 和 `fieldPermissions`；当前已核实模型中没有可证明的 `menuId -> dataScope` 持久化关联。因此现有资源树只能如实标注角色级数据范围为 `ROLE`，不能将其复制或伪装为菜单级数据权限。菜单级数据权限需要先完成数据模型、迁移、读写契约、历史数据回填和多租户隔离方案评审。

## 验收证据

- GitHub 源码差异与父级链算法静态审查：已执行。
- 旧精确 HEAD `c0653f329e98c69a61a561af382090b790474c3c` 的 Hosted Run #9059 / ID `47798917983`：Unit tests Job（ID `146559643738`）`completed / success`；可见 AI domain/database boundary、AI domain regression、Maven module reference、Runner diagnostics、Run unit tests、OneVue model Agent tests、WAL retention regression 等步骤成功。
- 同一旧 SHA 的 Alert adapter security smoke（Job ID `146559643007`）和 PostgreSQL integration tests（Job ID `146559643903`）最新复核仍为 `queued`。
- 当前精确 HEAD `e5d09e06d45bde74f39a997c11831559d84f630c` 已生成 Hosted Run #9060 / ID `47800014740`，状态 `pending`；Jobs API 暂未返回 Job 明细。
- 不得把旧 SHA 的 Unit tests success 作为当前 HEAD 的测试结果；新增 null 节点用例仍未获得可引用的精确 HEAD 测试结果。
- Maven、定向 JUnit、资源树集成、PostgreSQL、Controller HTTP、Local Runner：`NOT_RUN`。

## 后续

1. 核实 PR #1475 关闭后是否需要另开 PR；在关闭原因未确认前不擅自重开。
2. 等待当前精确 HEAD 的 Run #9060 进入执行并读取 Job 结果。
3. 通过本地 Runner 执行新增 DTO 测试和受影响的 RBAC 定向套件，记录命令、退出码、测试数和日志路径。
4. 设计菜单级数据权限的真实持久化模型与迁移方案，再实现菜单级读取和写入。
5. 增加真实 PostgreSQL 多租户与 Controller HTTP 验收；不重复运行未受影响的核心登录公共套件。
