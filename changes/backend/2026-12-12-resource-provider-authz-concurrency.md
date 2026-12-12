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


## 五、后续复核与本轮修正（2026-12-12）

### 资源版本语义修正

- Backend PR：[#1693](https://github.com/jake1012wj/onevue-webflux/pull/1693)
- 分支：`fix/resource-provider-version-semantics-20261212`
- Head：`19803913dc324229f845765a2cc982b6ce39e483`
- LocalFile、Classpath exploded/JAR 不再把修改时间+大小、URL 或 CRC32 当作可信内容版本；来源无法提供可信版本时返回 null。
- 补充 LocalFile 与 Classpath exploded/JAR 测试断言。
- CI Run：`48975491029` / #10086，PENDING，Jobs 为空。
- 本地 Maven/JUnit：NOT_RUN。

### 权限锁原语测试确定性改进

- Backend PR：[#1694](https://github.com/jake1012wj/onevue-webflux/pull/1694)
- 分支：`test/authz-menu-tree-lock-deterministic-20261212`
- Head：`56f5af6b065ba6c62b12fc496c2144468e0f0a09`
- 移除固定 250ms 等待；先通过两个 `pg_backend_pid()` 断言连接独立，再通过 `pg_try_advisory_xact_lock` 立即验证持锁期间 false、提交释放后 true。
- CI Run：`48975576785` / #10087，QUEUED，Jobs 尚未分配。
- 本地 Maven/JUnit：NOT_RUN。
- 仍只验证 PostgreSQL advisory lock 原语，不能替代权限挂载服务的真实双请求并发验收。

### 当前明确未完成项

- 权限挂载服务级 attach/attach、attach/update、attach/delete 真实双请求竞争。
- GLOBAL/TENANT 真实隔离和多表事务失败回滚。
- LocalFile 符号链接检查与打开之间的并发替换（TOCTOU）防护，需要基于安全目录句柄/平台能力进一步设计和验证。
- 资源内容强版本（如显式 SHA-256）尚未实现；当前 null 是诚实表达“未知”，不是缺陷性伪值。
- 远程 Provider 尚未实现；真实协议集成测试未运行。

### 最新总体验收状态

- #1691 CI：Run `48974995907` PENDING，Jobs 为空。
- #1692 CI：Run `48974699130` PENDING，Jobs 为空；其固定等待测试由 #1694 提供确定性替代版本。
- #1693 CI：Run `48975491029` PENDING，Jobs 为空。
- #1694 CI：Run `48975576785` QUEUED，Jobs 尚未分配。
- 本地 Maven/JUnit：均 NOT_RUN。
- 所有以上 PR 均未合并、未部署。


## 六、本地文件读取 TOCTOU 加固与权限业务并发缺口澄清

### LocalFile SecureDirectoryStream

- Backend PR：[#1695](https://github.com/jake1012wj/onevue-webflux/pull/1695)
- 分支：`fix/resource-localfile-secure-open-20261212`
- Head：`c0a5f33e2c960b367749657236dd0dedd11f255f`
- `read` 改为从挂载根目录通过 `SecureDirectoryStream` 逐级相对打开目录；中间目录和最终文件均使用 `NOFOLLOW_LINKS`。
- 不支持 `SecureDirectoryStream` 的文件系统失败关闭，不回退到普通路径打开。
- 显式拒绝绝对路径及包含 `..` 的路径段，补充对应测试。
- PR 依赖 Backend #1691，base 为 `feat/onevue-common-resource-core-20261212`。
- CI Run：`48975813037` / #10088，QUEUED；Unit tests、PostgreSQL integration tests、Alert adapter security smoke 均 QUEUED。
- 本地 Maven/JUnit：NOT_RUN。
- 范围限制：本 PR 加固 read 内容读取；stat/list 尚未全部改为安全目录句柄操作，不得宣称整个 LocalFile Provider 已彻底消除 TOCTOU。

### 权限业务并发验收缺口

- 新建 Backend Issue：[#1696](https://github.com/jake1012wj/onevue-webflux/issues/1696)
- 复核发现既有 `MenuPermissionMountServicePostgresIT` 使用 `ConnectionPool maxSize(1)`。它可以验证真实事务和回滚，但不能运行两个并发事务。
- #1694 仅验证两个独立 PostgreSQL backend 上 advisory lock 原语，不是挂载服务业务并发。
- #1696 要求唯一隔离 schema、每连接设置 search_path、至少两个独立 backend、真实 Service/Repository/事务路径及 barrier，并覆盖相同/不同 BUTTON 挂载、attach/update、attach/delete、GLOBAL/TENANT 隔离和失败回滚。
- 已在 Backend PR #1688 说明该边界；不把既有顺序测试标记为并发验收通过。

### 本轮最新 CI 快照

- #1691：Run `48974995907` PENDING，Jobs 为空。
- #1692：Run `48974699130` PENDING，Jobs 为空。
- #1693：Run `48975491029` PENDING，Jobs 为空。
- #1694：Run `48975576785` QUEUED，三类 job 均 QUEUED。
- #1695：Run `48975813037` QUEUED，三类 job 均 QUEUED。
- 本地 Maven/JUnit：本轮未执行，统一标记 NOT_RUN。
- 未合并、未部署。


## 七、本地 Provider 全操作安全句柄与权限多连接测试基础（2026-12-12）

### LocalFile stat/list 安全句柄化

- Backend PR：[#1697](https://github.com/jake1012wj/onevue-webflux/pull/1697)
- 分支：`fix/resource-localfile-secure-stat-list-20261212`
- Head：`2117f691f6320cb928c7fe6ccfafaa1999643181`
- 基于 #1695 的 SecureDirectoryStream 读取分支继续推进：
  - `stat` 使用父目录安全句柄和 `BasicFileAttributeView` 读取属性。
  - `list` 在安全目录句柄上枚举，通过相对属性视图读取子项元数据。
  - 拒绝最终符号链接，列表隐藏符号链接。
  - 不支持 SecureDirectoryStream/属性视图时失败关闭。
  - 移除对用户子路径的普通 `Files.list` 和 `Files.readAttributes(path)` 调用。
  - 增加挂载根 stat/list、嵌套文件 stat、符号链接隐藏测试。
- CI Run：`48976153232` / #10090，QUEUED；PostgreSQL integration、Unit tests、Alert adapter security smoke 均 QUEUED。
- 本地 Maven/JUnit：NOT_RUN。
- PR 依赖 #1695 和 #1691，尚未合并。
- 为避免通过不安全路径探测 MIME，当前普通文件媒体类型暂时回退 `application/octet-stream`；后续需要独立安全 MIME 映射器。

### 权限 PostgreSQL 多连接隔离基础

- Backend PR：[#1698](https://github.com/jake1012wj/onevue-webflux/pull/1698)
- 分支：`test/authz-postgres-isolated-schema-20261212`
- Head：`1e848319f7f35a219aec92023091c3e26688b2c7`
- 每次测试生成唯一 schema；使用 admin connection 创建/清理。
- ConnectionFactory 包装器确保每个新建连接执行 `SET search_path` 到该 schema。
- 连接池 maxSize 从 1 提高至 4；TEMP TABLE 改为隔离 schema 普通表。
- 新增双连接验收：两个不同 `pg_backend_pid()`，但 `current_schema()` 相同。
- 既有真实 Repository/事务代理成功挂载和事务回滚测试保留。
- CI Run：`48976286423` / #10091，QUEUED；Unit tests、PostgreSQL integration、Alert adapter security smoke 均 QUEUED。
- 本地 Maven/JUnit：NOT_RUN。
- 这只是并发业务测试基础设施，不是 mount/mount 等业务竞争验收通过。

### 当前边界

- #1696 业务并发矩阵仍未完成，下一步应基于 #1698 增加真实 service 双请求。
- #1697/#1698 尚未合并，且均未部署。
- CI queued 不等于测试执行成功；本地 Maven/JUnit 仍 NOT_RUN。


### 权限真实业务并发第一场景

- Backend PR：[#1698](https://github.com/jake1012wj/onevue-webflux/pull/1698)
- 最新 Head：`63192cdc54910ad1b005c40d09cbb8b2df6ba04a`
- 在唯一 schema + maxSize=4 + 每连接 search_path 初始化基础上，新增真实 `MenuPermissionMountService.mount` 两请求并发：
  - 相同历史 BUTTON、相同 MENU 同时挂载。
  - 断言两个请求返回相同 BUTTON 菜单 ID。
  - 断言一个请求创建、另一个请求返回 `alreadyMounted=true`。
  - 最终数据库只存在一条 BUTTON。
- CI Run：`48976378747` / #10092，PENDING，尚无 jobs 结果。
- 本地 Maven/JUnit：NOT_RUN。
- 仍待不同 MENU 冲突、不同 BUTTON 同 MENU、attach/update、attach/delete、GLOBAL/TENANT 隔离及并发回滚场景。


## 八、本轮复核修正与屏障并发（2026-12-12）

### LocalFile 源码复核

- PR #1697 复核发现根路径辅助方法曾包含被转义的字面量换行，属于编译阻断问题。
- 已修复，最新 Head：`882057d7272d3be65f31a10d963de4c42db9e5ac`。
- CI Run：`48976540677` / #10094，PENDING；尚未获得 job 结论。
- 本地编译/Maven：NOT_RUN。
- PR #1697 API 快照：Open、Draft、mergeable=true；未合并。

### 权限并发屏障

- PR #1698 最新 Head：`c9a8d964457f41b0b45d8ef9f00b5738018f3346`。
- 同一历史 BUTTON/同一 MENU 两个请求新增 Reactor `Sinks.One` 屏障：两个请求分支均订阅后才同时释放，避免固定 sleep。
- 补齐 `MenuPermissionMountResult` DTO import。
- 双连接 backend PID 测试与真实挂载服务并发测试均仍待 CI 执行。
- 最新 Head 的 workflow 查询暂未返回 Run；此前 Run `48976378747` / #10092 仍 PENDING。
- 本地 Maven/JUnit：NOT_RUN。
- PR #1698 API 快照：Open、Draft、mergeable=true；未合并。

### 验收边界

- 屏障只同步两个请求的启动，不等同于精确控制数据库事务内部交错；需要进一步在测试层观测两个业务事务实际 backend PID/事务边界。
- 其他业务竞争矩阵仍未完成。


## 九、LocalFile 根目录属性与异常清理修复（2026-12-12）

### 本轮实现

- Backend PR：[#1697](https://github.com/jake1012wj/onevue-webflux/pull/1697)
- 最新 Head：`3475c8bc138faff6bc9453d9d5c78d3e3ec26227`
- 根目录 `stat` 不再通过 `Files.readAttributes(root, ...)` 普通路径读取；改用 SecureDirectoryStream 根句柄的 `BasicFileAttributeView`。
- `stat/list` 关闭目录句柄时保留主异常，关闭异常通过 suppressed 附加，不覆盖原始失败。
- `read` 在关闭目录句柄失败时关闭已打开的文件 channel；只有清理成功后才将 channel 交给 ResourceContent，避免资源泄漏。
- CI Run：`48976841705` / #10097，PENDING，jobs 列表为空。
- 本地 Maven/JUnit：NOT_RUN。
- PR #1697 Open、Draft、mergeable=true；未合并。
- 剩余安全边界：每次操作仍从根路径重新打开目录句柄，尚未用持久化根目录句柄固定挂载根身份。

### 权限并发验收状态

- Backend PR #1698 最新 Head：`c9a8d964457f41b0b45d8ef9f00b5738018f3346`。
- 最新 Head workflow Run：`48976613341` / #10096，PENDING。
- 旧 Head `63192cdc54910ad1b005c40d09cbb8b2df6ba04a` 的 Run `48976378747` / #10092 已 CANCELLED；不能视为测试失败或通过。
- 本地 Maven/JUnit：NOT_RUN。
- 业务并发屏障仅同步两个请求启动，尚未直接采集各事务 backend PID 和事务边界；Issue #1696 的证据要求仍未完成。


## 十、通用资源格式解析、转换与 Codec SPI（2026-12-12）

- Backend PR：[#1699](https://github.com/jake1012wj/onevue-webflux/pull/1699)
- 分支：`feat/resource-format-codec-conversion-20261212`
- 最新 Head：`56416098c0ffaceef1e07a7f5f4b651f47b376f5`

### 首批格式

- JSON：结构化解析和序列化。
- XML：安全 DOM 解析/输出；属性映射 `$attributes`，文本映射 `$text`，重复同名子节点映射数组。
- Properties：UTF-8 键值读取和标量 JSON 对象输出；补充前导空格、分隔符、制表符、换行等转义。
- HTML/SQL：当前按不透明文本封装到 JSON `content` 字段；结构化树输出到文本格式时使用稳定 JSON 表达，不宣称 HTML DOM/SQL AST 语义转换，不执行 SQL。
- ZIP：相对路径到 Base64 内容的 JSON 清单和 ZIP 重建；拒绝绝对路径、盘符、`.`/`..` 段和重复条目名，不自动解压落盘。

### Codec 扩展机制

- `ResourceFormatCodec`：独立格式 SPI。
- `ResourceFormatCodecRegistry`：并发安全注册/卸载、重复注册冲突拒绝、不可变快照。
- `BuiltInResourceFormatCodecs`：将六种内置格式接入注册表。
- `ResourceFormatConversionService`：统一执行源 Codec 解码为 JSON 树、目标 Codec 编码；自定义格式无需修改核心枚举。
- 新增测试覆盖注册冲突、并发注册、不可变快照、自定义格式互转、内置 JSON 到 Properties 转换和 Properties 特殊字符往返。

### 安全和性能边界

- XML 禁止 DOCTYPE、外部实体、外部 DTD/Schema 和 XInclude。
- ZIP 限制条目数量和展开总量，拒绝 Zip Slip 路径。
- 默认输入 8 MiB、输出 16 MiB、ZIP 条目 2000、展开总量 64 MiB。
- 当前 Codec SPI 使用 `byte[]` 与 `JsonNode`，转换中间树是有界内存实现；不是大文件流式转换。
- HTML5 DOM、SQL 方言 AST、YAML/CSV/TOML/Markdown、归档流式访问仍待后续阶段。

### 验收

- 最新 Head workflow 查询未返回 Run：CI NOT_VERIFIED。
- 旧 Head Run `48977816736` / #10098：Unit tests、PostgreSQL integration tests、Alert adapter security smoke 均 QUEUED；不代表最新代码验收。
- 本地 Maven/JUnit：NOT_RUN。
- PR #1699 Open/Draft、mergeable=true；未合并、未部署。


### YAML 纳入第一批格式（2026-12-12）

- Backend PR #1699 最新 Head：`66f531aa9f13f083503025f7bafdd99db5aab5d9`。
- 新增 YAML 内置格式，使用 SnakeYAML `SafeConstructor`，禁止任意 Java 对象构造。
- 拒绝重复键和多文档；限制别名数量、嵌套深度和代码点数。
- 支持 YAML 对象/数组/标量与 JSON 树互转；输出 UTF-8 Block Style。
- YAML 注释、锚点原始形式、键顺序、标量样式不承诺往返保留。
- 测试新增嵌套结构往返、重复键拒绝、多文档拒绝、自定义对象标签拒绝。
- 最新 Head workflow 未返回 Run：CI NOT_VERIFIED；本地 Maven/JUnit NOT_RUN；PR 未合并、未部署。


### YAML 深层安全边界补充（2026-12-12）

- Backend PR #1699 最新 Head：`c4ed2e9b9f8843b1fbe03093c3f8375550a95f1e`。
- YAML 安全解析后，不直接把 SnakeYAML 对象图交给 Jackson；先显式归一化为 JSON 节点。
- 检测并拒绝循环别名，最多 100,000 个归一化节点、最大嵌套深度 50。
- 时间戳转换为 ISO-8601 文本；二进制标量转换为 Base64；非字符串映射键及 JSON 不支持的类型拒绝。
- 数值不经过 double 中转，避免大整数精度损失。
- 新增循环别名拒绝和时间戳规范化测试；本地及最新 Head CI 仍 NOT_RUN/NOT_VERIFIED。


### YAML 大整数精度回归与最新验收快照

- Backend PR #1699 最新 Head：`5593dd442655f8f01a6917bb5bd4174428809193`。
- 新增超出 signed 64-bit 范围的大整数往返测试，确保不经 double 中转、不丢精度。
- 上一 Head 的 CI Run `48978571043` / #10121 为 PENDING，Jobs 尚未分配；不覆盖最新 SHA。
- 最新 SHA workflow 查询未返回 Run：CI NOT_VERIFIED；本地 Maven/JUnit NOT_RUN。


### YAML 严格 UTF-8 与安全回归修复（2026-12-12）

- Backend PR #1699 最新 Head：`1e128c4d8402b747cc253566254ef72c4c8d9778`。
- 修复循环别名、时间戳和大整数测试输入中的换行字面量，确保测试实际提交多行 YAML，而不是带反斜杠的普通标量。
- YAML 解析改为严格 UTF-8 Decoder；非法/不可映射字节拒绝，不以 U+FFFD 替换后继续解析。
- 新增非法 UTF-8 输入拒绝测试。
- Hosted CI Run `48978942839` / #10125 对应测试代码提交 `a4568032046ddf05ba7e7b405b8e9b8607127c6e`，当前 PENDING、Jobs 尚未分配。
- PR #1699 最新 Head 为文档提交 `1e128c4d8402b747cc253566254ef72c4c8d9778`，PR Open/Draft、mergeable=true；本地 Maven/JUnit NOT_RUN，未合并、未部署。


## 十一、权限历史挂载业务并发矩阵扩展（2026-12-12）

- Backend PR：[#1698](https://github.com/jake1012wj/onevue-webflux/pull/1698)
- Issue：[#1696](https://github.com/jake1012wj/onevue-webflux/issues/1696)
- 分支：`test/authz-postgres-isolated-schema-20261212`
- 最新 Head：`070516eb2705b662967c762552f26251985f9545`

新增两个真实业务并发场景，均调用真实 `MenuPermissionMountService.mount`、R2DBC Repository、事务代理和 PostgreSQL 隔离 Schema：

1. 同一历史 BUTTON 并发挂到不同 MENU：根据现有业务契约，一个成功，另一个因 `PERMISSION-ALREADY-MAPPED` 被拒绝，数据库最终只保留一个 BUTTON。
2. 不同 BUTTON 并发挂到同一 MENU：两个请求均成功，数据库最终保留两个 BUTTON。

沿用 #1698 的 Reactor Sinks 请求启动屏障，无固定 sleep。屏障只证明请求分支同时启动，尚未在真实服务事务内部采集和断言 backend PID、事务边界；因此不能宣称事务内部交错验收已完成。

待补场景：attach/update、attach/delete、GLOBAL/TENANT 隔离、并发失败回滚；并补充事务内部连接身份和 DB snapshot 证据。

验收：
- Hosted CI Run `48979132894` / #10127：PENDING，Jobs 尚未分配。
- 本地 Maven/JUnit：NOT_RUN。
- PR #1698 Open/Draft、mergeable=true，未合并、未部署。


### 权限挂载事务级 PostgreSQL 证据（2026-12-12）

- Backend PR #1698 最新 Head：`d3a74bed53ce1a05dbf279914331cdac0b16c15c`。
- 隔离 Schema 新增 AFTER INSERT 触发器，仅记录 BUTTON(type=3) 的 `pg_backend_pid()` 与 `txid_current()`。
- 不同 BUTTON/同一 MENU 的并发业务场景要求两个按钮都成功落库，并断言两个触发器记录具有不同 backend PID 和不同事务 ID。
- 该证据证明真实业务写入由两个独立 PostgreSQL backend/事务执行；菜单树 advisory lock 会串行化结构写操作，不宣称两个写入临界区同时执行。
- 最新 Head workflow 查询尚无 Run；本地 Maven/JUnit NOT_RUN；PR Open/Draft、mergeable=true，未合并、未部署。


- 最新权限 Head `d3a74bed53ce1a05dbf279914331cdac0b16c15c` 已关联 Hosted CI Run `48979295285` / #10129：PENDING，Jobs 尚未分配；本地 Maven/JUnit NOT_RUN。


### GLOBAL/TENANT 权限挂载隔离测试（2026-12-12）

- Backend PR #1698 最新 Head：`4ffd5ac158468f7976779c639248a91309ff0960`。
- 新增 TENANT 77 权限挂载至 TENANT 88 菜单的拒绝测试，要求 `PERMISSION-SCOPE-MISMATCH` 且无 BUTTON 写入。
- 新增 GLOBAL 权限由非平台管理员挂载的拒绝测试，要求 `PERMISSION-SCOPE-FORBIDDEN` 且无 BUTTON 写入。
- 已有不同 BUTTON/同一 MENU 场景通过 AFTER INSERT 触发器采集真实 backend PID 和 transaction ID，断言两个独立事务完成两次 BUTTON 写入。
- 最新 Head workflow 查询尚未返回 Run；前一 Head Run `48979295285` / #10129 为 PENDING，不覆盖最新改动。本地 Maven/JUnit NOT_RUN。
- PR #1698 Open/Draft、mergeable=true，未合并、未部署。


- 最新权限 Head `4ffd5ac158468f7976779c639248a91309ff0960` 对应 Hosted CI Run `48979432184` / #10131：PENDING，Jobs 尚未分配；本地 Maven/JUnit NOT_RUN。


## 十二、中文方法备注规范与本轮落地（2026-12-12）

项目新增/修改方法统一补充中文方法备注，不限于 Controller：

- API/Controller：说明职责、调用方/页面/调用位置、参数语义、返回结果和异常；Swagger 注释同步说明调用位置。
- Service/Repository/Provider/Codec/策略/工具：说明职责、调用链位置、事务/权限/租户边界、资源限制和副作用（适用项）。
- private/helper：说明抽取目的、输入输出约束和关键边界。
- 接口定义说明契约；覆写实现说明具体行为。
- 测试方法说明验证场景、预期结果和真实/模拟依赖边界。
- 新增方法必须在同一 PR 完成备注；修改旧方法同步校正。既有代码分批补齐，不以批量注释阻塞功能开发。
- 禁止无意义模板备注，如“处理数据”“执行方法”；所有备注使用中文。

本轮落地：
- Backend PR #1699：Codec、注册表、内置适配器、转换服务、转换器及其测试方法补充中文备注。
  - 最新 Head `0f6e06da296b4e224a1efd50c1b47f89d48c6009`
  - CI Run `48979925632` / #10135：PENDING，Jobs 尚未分配。
- Backend PR #1698：隔离 Schema 生命周期、连接身份查询、真实挂载并发、租户边界、事务代理、数据准备和触发器方法补充中文备注。
  - 最新 Head `2b8a52847add4faeb02fa82432daef3f3152c6be`
  - CI Run `48979950432` / #10136：PENDING，Jobs 尚未分配。
- 两条 PR 本地 Maven/JUnit 均 NOT_RUN；PR 均 Open/Draft、未合并、未部署。


### Resource Codec 方法备注二次复核（2026-12-12）

复核发现接口契约与转换编排入口的调用方/流所有权说明还不够明确，本轮继续补充：
- `ResourceFormatCodec.formatId/decode/encode`：补充注册表唯一键、转换服务调用方、IOException 失败语义和 Options 资源限制契约。
- `ResourceFormatConverter.convert`：说明由 ResourceService/格式转换 API 调用，输入输出流由调用方持有且本方法不关闭。
- `ResourceFormatConverter.ConversionResult`：说明格式标识和字节计数用途。
- `normalizeYamlValue`：说明祖先集合循环引用检测、共享节点计数器、字符串键约束。
- 合并重复的 `parseYaml` Javadoc，避免相邻注释导致安全限制说明不再附着于方法。

最新 Resource PR #1699 Head：`e1e2747692513bcc65fc3d89d8b3f9e544c1f2e4`。该 SHA 暂未查询到 pull_request workflow run；前一 SHA Run #10135（`48979925632`）仍 PENDING，不能作为最新 SHA 的验收。本地 Maven/JUnit NOT_RUN。PR Open/Draft、mergeable=true，未合并、未部署。


- 最新复核：Resource PR #1699 Head `e1e2747692513bcc65fc3d89d8b3f9e544c1f2e4` 对应 Hosted CI Run #10138（48980278308）：PENDING，Jobs 尚未分配；本地 Maven/JUnit NOT_RUN。



## 十三、21:34 并行工作状态复核与文档纠偏（2026-12-12）

本节以本轮 GitHub 实时查询结果为准；较早章节中的“六种格式”“待支持 YAML”等历史快照保留为当时记录，不代表当前状态。

### Resource 格式转换

- Backend PR [#1699](https://github.com/jake1012wj/onevue-webflux/pull/1699)，分支 `feat/resource-format-codec-conversion-20261212`。
- 当前 Head：`e1e2747692513bcc65fc3d89d8b3f9e544c1f2e4`；Open、Draft、mergeable=true；未合并、未部署。
- 当前首批七种格式为 YAML、JSON、XML、Properties、ZIP、HTML、SQL；YAML 已进入内置 Codec 注册表，不再属于“待支持”。
- YAML 采用 SafeConstructor、严格 UTF-8、重复键/多文档/循环别名/非字符串键拒绝、节点与深度限制；数值不经 double 中转。
- HTML/SQL 仍为有界不透明文本封装；Codec 仍基于 byte[]/JsonNode，不是大文件流式语义转换。
- 当前 Head 对应 Run #10138（48980278308），状态 PENDING；本轮查询 Jobs 返回空数组，尚无可报告的 Job 结果。本地 Maven/JUnit NOT_RUN。

### 权限业务并发

- Backend PR [#1698](https://github.com/jake1012wj/onevue-webflux/pull/1698)，分支 `test/authz-postgres-isolated-schema-20261212`。
- 当前 Head：`2b8a52847add4faeb02fa82432daef3f3152c6be`；Open、Draft、mergeable=true；未合并、未部署。
- 已覆盖真实 PostgreSQL 隔离 Schema、多连接 backend PID、同 BUTTON/同 MENU 幂等、同 BUTTON/不同 MENU 冲突、不同 BUTTON/同 MENU 双事务写入，以及 TENANT 跨租户和非平台管理员 GLOBAL 拒绝。
- advisory lock 会串行化菜单树结构写操作；当前证据不宣称事务临界区并行执行。
- 尚缺 attach/update、attach/delete、平台管理员 GLOBAL 成功路径、失败回滚矩阵及对应数据库快照。
- 当前 Head 对应 Run #10136（48979950432），状态 PENDING；本轮查询 Jobs 返回空数组。本地 Maven/JUnit NOT_RUN。

### AI Dev 与 AI Studio 并行边界

- AI Studio Issue [#1192](https://github.com/jake1012wj/onevue-webflux/issues/1192) 仍 OPEN；目标部署环境 Docker、Gateway readiness、七菜单逐项 HTTP 回归和 AI 对话/AI Dev 隔离回归均不得以 mock 或普通集成测试替代。
- AI Dev Issue [#1193](https://github.com/jake1012wj/onevue-webflux/issues/1193) 仍 OPEN；Outbox claim/lease/retry、可信进程环境、真实 Backend↔Ops stdio、PostgreSQL 并发和崩溃恢复验收仍按 Issue 边界执行。
- 两条 Issue 与权限及 Resource 独立并行；不开放未完成门禁的 Worker 自动应用/晋升，不以文档或 Issue 评论代替代码实现与真实验收。

### 本轮方法备注与验收规则

- 新增/修改方法必须同步写中文备注，覆盖调用方/调用位置、输入输出、异常、事务、权限/租户和资源所有权（适用项）；测试方法明确真实依赖边界。
- CI Jobs 为空只表示尚无 Job 结果，不代表成功或失败；旧 SHA 的 Run 不覆盖当前 Head。
- 本轮未执行本地 Maven/JUnit、Docker 部署或目标环境 HTTP 回归，均保持 NOT_RUN；未合并、未部署。


## 十四、Resource 文本编码边界修复（2026-12-12）

Backend PR [#1699](https://github.com/jake1012wj/onevue-webflux/pull/1699) 在源码复核中发现：HTML/SQL 通过普通 UTF-8 String 构造读取文本，Properties 使用普通 InputStreamReader，非法 UTF-8 字节可能被替换字符掩盖，与 YAML 严格 UTF-8 策略不一致。

本轮代码提交（同一 PR 分三笔连续提交）：

- `bc8b7ad768f246bb4adddad26036906782338545`：HTML、SQL 改用严格 UTF-8 Decoder；Properties 先严格解码再交给 StringReader；公共 parse/write 入口增加空参数校验。
- `838c5330bcd59c35850be941387ee3edc397b795`：删除转换服务 convert 方法相邻重复 Javadoc；明确输出流写入失败时可能存在部分写入，目标资源回滚由调用方负责；输入长度判断改用剩余容量比较，避免 long 累加溢出。
- `f1648486b4c9248e55bb7bd3e162855efe8ac725`：增加 HTML、SQL、Properties 非法 UTF-8 拒绝测试，以及公共解析/序列化入口空参数测试。

最新 Backend PR #1699 Head：`f1648486b4c9248e55bb7bd3e162855efe8ac725`。该 SHA 的 pull_request workflow 查询未返回 Run；本地 Maven/JUnit NOT_RUN。PR Open/Draft、mergeable=true，未合并、未部署。新增测试尚未执行，不标记 PASS。


## 十五、权限 PostgreSQL 并发测试辅助方法备注补齐（2026-12-12）

Backend PR [#1698](https://github.com/jake1012wj/onevue-webflux/pull/1698) 的隔离 Schema、多连接 PostgreSQL 集成测试中，主测试方法已有场景备注，但连接身份查询、管理连接 DDL、并发屏障、事务代理、基线数据和表/触发器初始化等私有辅助方法此前缺少独立方法级备注。

本轮为 `backendPid`、`currentSchema`、`executeAdminSql`、`gatedMount`、`transactionalService`、`seedTenantMenuAndPermission`、`createTables` 补充中文方法备注，明确调用位置、连接所有权、资源释放、并发门闩及真实实现/故障注入 Mock 的边界。

提交：`fe02e7f6a61f0f554f554f80a30585d9ac1455e5`。最新 Head 对应 CI Run #10143（48981086386）PENDING，Jobs 尚未分配；本地 Maven/JUnit NOT_RUN。attach/update、attach/delete、平台管理员 GLOBAL 成功和完整失败回滚矩阵仍待实现，不将备注完善记作业务验收完成。


## 十六、平台管理员 GLOBAL 权限挂载正向验收用例（2026-12-12）

Backend PR #1698 新增与既有非平台管理员 GLOBAL 拒绝用例配对的正向测试：平台管理员将 tenant_id=0 的历史权限挂载到 tenant_id=NULL、scope_type=GLOBAL 的菜单，断言返回作用域、原权限码、父菜单关系及数据库中唯一 BUTTON 记录。

同时前一提交已补齐 PostgreSQL 集成测试辅助方法的中文方法级备注。相关 Backend 提交：
- `fe02e7f6a61f0f554f554f80a30585d9ac1455e5`：连接身份、Schema DDL、并发屏障、事务代理、数据准备及表结构初始化辅助方法备注。
- `957ce26101f02fff1a6496d0fd9661d0c8538b1f`：平台管理员 GLOBAL 成功路径测试。

最新 Backend PR #1698 Head：`957ce26101f02fff1a6496d0fd9661d0c8538b1f`，Hosted CI Run #10144（48981152979）PENDING，Jobs 尚未分配；本地 Maven/JUnit NOT_RUN。该正向用例尚未执行，不标记 PASS。attach/update、attach/delete 和更完整的故障回滚矩阵仍待补齐。


## 十七、权限挂载失败回滚证据闭环（2026-12-12）

Backend PR #1698 的 `failureAfterButtonInsertRollsBackTheWholeMountTransaction` 原本已验证 BUTTON 主记录回滚、历史 role_permission 授权关系保留。本轮再增加 `onevue_menu_mount_tx_evidence` 断言，要求 AFTER INSERT 触发器写入的 backend PID / transaction ID 证据也随事务回滚，避免主表无记录但事务证据残留。

提交：`9215f6c513999b5ac644143fc3741336adabbe2b`。最新 Head CI Run #10145（48981422887）PENDING；本地 PostgreSQL IT NOT_RUN。新增断言未执行，不标记 PASS。


## 十八、Resource 转换流所有权与超限输出测试（2026-12-12）

Backend PR #1699 新增 `preservesCallerStreamOwnershipAndDoesNotWriteOversizedOutput`，覆盖两条边界：
- 目标 Codec 编码结果超过 `maxOutputBytes` 时，必须在调用 OutputStream.write 前失败，输出保持零字节。
- 成功和失败路径均不关闭调用方持有的 InputStream / OutputStream；流生命周期由调用方管理。

提交：`b8137a06d2512381197c704af50e04e9a1d8e75b`、`d5bcdfc014305e1bd605c8032ab59fdeeea4f629`。最新 Head 的 Actions Run 暂未返回，本地 Maven/JUnit NOT_RUN；不标记 PASS。


## 十九、权限验收 PR 状态迁移说明（2026-12-12）

Backend PR #1698 在本轮复核时已被关闭，状态为 CLOSED、merged=false；未执行重新打开原 PR。为保留既有代码和审计轨迹，从其最终提交 `9215f6c513999b5ac644143fc3741336adabbe2b` 建立跟进分支 `test/authz-postgres-isolated-schema-followup-20261212`，新建 Backend PR #1700（Draft/Open）。新 PR 当前 mergeable=false，需检查 GitHub 返回的冲突/合并状态，不合并、不部署。

PR #1700 复用原有测试提交，未声称新增测试已执行。原 Head 对应 CI #10145（48981422887）仍 PENDING，Jobs 为空；本地 PostgreSQL IT NOT_RUN。

Resource PR #1699 最新 Head `d5bcdfc014305e1bd605c8032ab59fdeeea4f629` 对应 CI #10148（48981585180）PENDING，Jobs 为空；本地 Maven/JUnit NOT_RUN。
