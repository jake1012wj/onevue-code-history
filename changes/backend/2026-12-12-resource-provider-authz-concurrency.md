# 2026-12-12：通用资源 Provider 验收规范与权限并发验收推进

## 本轮目标

权限模块继续保持最高优先级；通用资源模块并行推进，但不把资源模块的设计/文档进展误报为运行时验收。

## 一、权限模块

### 双连接 PostgreSQL 锁验收

- Backend PR：[#1692](https://github.com/jake1012wj/onevue-webflux/pull/1692)
- 分支：`test/authz-menu-tree-lock-two-connection-20261212`
- Head：`aa855a7927cf9e8dce89af61f98990297e07373c`
- 新增 `MenuTreeWriteLockPostgresIT`，使用两个独立 R2DBC PostgreSQL 连接和事务验证 advisory transaction lock 的互斥与释放。
- CI Run：`48974699130` / #10082，查询时为 PENDING，Jobs 列表为空。
- 本地 Maven/JUnit：NOT_RUN。

### 后续业务并发验收范围

当前测试只证明数据库锁原语，不代表完整业务并发已通过。后续必须补齐真实 PostgreSQL 双连接/双事务场景：

1. 同一历史 BUTTON 权限并发挂载的幂等性/冲突语义；
2. 不同 BUTTON 权限并发挂载到同一菜单；
3. attach 与菜单更新竞争；
4. attach 与菜单删除竞争；
5. GLOBAL/TENANT 隔离；
6. 中途失败后的多表事务回滚。

Mockito、单连接顺序调用和静态检查不能替代以上验收。

## 二、onevue-common-resource

- Backend PR：[#1691](https://github.com/jake1012wj/onevue-webflux/pull/1691)
- 分支：`feat/onevue-common-resource-core-20261212`
- 当前 Head：`df5fa6f666497772e8422fc66358b65b2aa90f68`
- 首批核心模块包含 ResourceId、ResourceMetadata、ResourcePage、ResourceContent、ResourceProvider、ResourceService、ResourceAccessPolicy，以及 LocalFile / Classpath(JAR) Provider。
- 新增 `doc/resource/RESOURCE_PROVIDER_ACCEPTANCE_MATRIX.md`，定义统一 stat/list/read/close/error 契约、协议专属测试、安全约束和集成验收分层。
- 远程 Provider（HTTP/WebDAV、FTP/FTPS、SFTP、Nacos）仍为规划项，不得标记为已实现。
- CI Run：`48974995907` / #10083，查询时为 PENDING，Jobs 列表为空。
- 本地 Maven/JUnit：NOT_RUN。
- 未合并、未部署。

## 三、验收纪律与风险

- CI 必须针对 PR 最新 Head；旧 Head 的结果不得挪用。
- pending 且 jobs 为空时记录 PENDING，不推断为成功或失败。
- Resource Provider 统一支持流式内容；不得要求所有内容读入内存。
- 本地路径必须限制在 mount root；远程重定向逐跳执行 SSRF 校验；凭据不得写入 URI/日志。
- 缓存键必须隔离租户/授权域；通用资源模块不实现 RBAC/ABAC，授权由调用方策略注入。
- i18n 只是 ResourceService 消费者；消息码映射、locale fallback 和 MessageFormat 留在 i18n 模块。

## 四、总体状态

权限：双连接锁原语测试已提交，完整业务并发矩阵待实现；当前 CI PENDING。  
资源：核心 API 与本地/JAR Provider 已提交，统一验收矩阵已补充；当前 CI PENDING。  
本地执行：NOT_RUN。  
生产部署：未执行。
