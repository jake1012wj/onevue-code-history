# 移动端 Refresh Token 旧键迁移与灰度切换方案

- 文档状态：设计基线 + 主线源码静态审计；迁移工具与运行验收尚未完成
- 更新日期：2026-12-10
- 关联问题：`onevue-webflux#1600`
- 关联旧实现 PR：`onevue-webflux#1601`（已关闭、未合并）
- 本轮源码基线：`onevue-webflux/main@280221b5028750d5d10e6114b2bf4f68e3eb4130`
- 目标：在 Redis Cluster、并发刷新、滚动部署和故障恢复条件下，安全迁移旧 Refresh Token key schema，并为后续 Controller 原子轮换接入提供无歧义的部署顺序。

## 1. 主线源码静态审计结果

本轮直接读取 main 的 `MobileLoginController.java`、`MobileRefreshTokenRotationStore.java`、`MobileAuthProperties.java`、`MobileRefreshReplayCipher.java` 和真实 Redis IT 源码，确认如下事实。

### 1.1 旧 schema

- Refresh Token Redis key：`auth:mobile:rt:{base64url(SHA-256(refreshToken))}`，没有 Redis Cluster user hash tag。
- value 格式：`userId|tenantId|deviceId|deviceName`。
- 设备 Hash key：`auth:mobile:devices:{userId}`。
- 设备 Hash value：`deviceName|lastActiveAt|refreshKey`。
- refreshKey 当前存的是 Redis key 字符串（以 `auth:mobile:rt:` 开头），不是原始 Refresh Token。

### 1.2 已确认的读写调用点

| 入口 | 当前源码行为 | 风险/结论 |
|---|---|---|
| `login()` → `issue()` | 先签 Access Token，再普通 Redis SET Refresh Token，随后 HSET 设备索引，再 EXPIRE 设备 Hash | Token 与设备索引不是原子提交；中途失败会留下半状态 |
| `refresh()` | GET 旧 key → 解析 value → DEL 旧 key → authenticateExternal → issue 新 Token | 认证/签名/Redis 写入失败会消耗旧 token；并发请求存在竞争 |
| `logout()` | GET 旧 key → DEL token key → HDEL 设备索引 | 非原子；读取后状态可能变化，设备索引可能误删并发更新 |
| `devices()` | GET token key 验证持有者 → HGETALL 设备 Hash | 依赖旧 token value 格式与旧 key schema |
| `kick()` | GET 当前 token → HGET 目标设备记录 → DEL 记录中的 token key → HDEL 设备字段 | 删除 token 与设备索引非原子，存在并发轮换/误删窗口 |

源码文件：
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileLoginController.java`
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStore.java`
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshReplayCipher.java`
- `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileAuthProperties.java`
- `onevue-auth/src/test/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStoreIT.java`

### 1.3 新状态机组件现状

main 中已经存在 `MobileRefreshTokenRotationStore`、`MobileRefreshReplayCipher` 和相关 Redis IT 源码；状态机新 key 使用 `auth:mobile:{userId}:...` hash tag，支持 Reserve/Release/Commit、owner/fencing、token TTL 检查和 replay 记录。

但 Controller 没有注入/调用 RotationStore 或 Cipher，仍执行上述旧 GET+DEL。组件存在不等于业务路径已切换；测试源码存在也不等于已运行。必须继续完成 Controller 编排、Login/Logout/Kick 对齐、密钥启动校验、幂等键 API 契约和端到端验收。

### 1.4 Redis Cluster 迁移特别说明

旧 token key 的 value 可解析 userId，但 key 本身没有 user hash tag；新 key 使用 `{userId}`。旧 token key 与新 token key 可能处于不同 slot，旧设备 Hash 也没有 hash tag。因此不能将旧 token、旧设备 Hash、新 token、reservation/replay 等 key 放进同一 Lua 脚本并假定跨 slot 原子。

迁移工具应按旧 token key 的 TTL 和 value 建立用户归属，再把新 token 与新设备索引作为目标 schema；但只有在所有旧 writer 停写、在途请求排空后，才能执行跨 slot 的分阶段搬迁与账本恢复。

## 2. 当前事实与禁止推断

- Backend main 当前静态审计基线：`280221b5028750d5d10e6114b2bf4f68e3eb4130`。
- PR #1601 已 CLOSED、merged=false；其关闭原因目前尚未从讨论记录中确认。不能把 PR 状态等同于 main 未包含其代码；本轮已确认 main 中有 RotationStore/Cipher 源码。
- PR #1601 记录的 HEAD `669e5527e8b79f761c847b0e95e4df9dd1e82624` 对应 Run #9699 / ID `48382066393` 曾为 pending、Jobs API 为空；该旧状态不能代替 main 当前 SHA 的验收。
- 本轮没有运行本地 Maven/JUnit、真实 Redis IT 或 Redis Cluster E2E；均 NOT_RUN。
- 旧 Controller 仍使用 GET+DEL 流程；状态机组件未接入线上 refresh 编排。

## 3. 迁移不变量

1. 任一有效旧 token 在切换期间只能有一个权威状态来源。
2. 已消费、已撤销或已过期的 token 绝不能被迁移脚本复活。
3. 迁移不得延长 token 的剩余有效期；新 key TTL 不得大于迁移时旧 key 的剩余 TTL。
4. 同一 token 不得同时被旧写入者与新写入者独立更新。
5. 任一阶段中断后，能够判定每个 token 是旧 schema、目标 schema、已消费还是已撤销；不能靠猜测恢复。
6. 迁移工具不得记录明文 token、完整 Redis value、密钥或可重放的凭证。
7. 旧版服务恢复流量前必须确认不会覆盖或重新创建已迁移/已消费 token。

## 4. 为什么不采用在线双写或简单懒迁移

旧 key 不含 user hash tag，新 key 使用 `{userId}` hash tag。Redis Cluster 对跨 slot Lua 操作有限制；将两个 key 放进同一个脚本并不能保证可执行。

危险的懒迁移模式是：实例 A 读取旧 token value，实例 B 成功消费并删除旧 token，实例 A 随后把先前读到的 value 写入新 key。这样会把已消费凭证复活。无条件删除旧 key也可能误删并发写入的新状态。

因此，在尚无经过证明的跨 slot 协议前，不允许：
- 旧/新 schema 同时作为活跃写入权威；
- 先读旧 value、后无条件写新 key；
- 不比较 value/版本就删除旧 key；
- 迁移期间让旧版本服务重新接收 refresh 流量。

## 5. 推荐迁移路径：停写、排空、分批搬迁、验证、切换

### 阶段 A：部署前准备

- 明确所有 refresh 写入者：Auth 服务实例、定时任务、运维脚本、移动端兼容入口及旧版本部署。
- 统计旧 key 格式、value 结构、TTL 语义、用户 ID 来源、设备索引结构、最大 key 数和 Redis Cluster 拓扑。
- 先完成迁移工具 dry-run：只输出计数、脱敏 hash、TTL 分布、异常分类，不输出 token/value。
- 准备备份/快照与恢复演练；确定维护窗口、最大暂停时间、回滚截止点。
- 新旧服务版本必须具备明确的协议版本/部署标识，监控可识别旧写入者。

退出条件：迁移工具在脱敏快照上能稳定识别所有 key 类别；异常 key 有人工处置路径；回滚演练通过。

### 阶段 B：冻结旧写入并排空

- 进入维护/降级窗口，暂时拒绝新的 refresh 请求（返回明确可重试错误，不消费旧 token）。
- 从负载均衡摘除旧写入实例，停止所有旧版 refresh writer。
- 等待在途 refresh 请求结束；通过请求计数、实例心跳和 Redis 写入监控证明已排空。
- 确认不存在旧 writer 后，记录冻结时刻和 Redis 拓扑快照。

退出条件：旧写入者数量为 0；在途 refresh 数量为 0；冻结后旧 key 集合不再增长/变更。

### 阶段 C：分批迁移

对每个旧 key：
1. 在其所属 Redis primary 上读取 key 的剩余 TTL 和 value；仅在迁移进程内短暂处理明文，不写日志。
2. 通过受控解析从旧 value 提取 userId、token hash、设备关联；解析失败进入隔离清单，不猜测归属。
3. 计算目标新 key（含 `{userId}` hash tag）及设备索引目标 key。
4. 使用目标 key 的 NX 写入语义；写入 TTL 严格使用旧 key 的剩余 TTL。若 TTL 已过期或不存在，标记为过期，不迁移。
5. 读取目标 key 做 value/hash/TTL 核对；不一致立即停止该批次并进入异常处置。
6. 仅在确认目标写入与核验成功后，使用原子 compare-and-delete（比较旧 value/hash 后删除）删除旧 key。若旧值已变化，停止并重新盘点，不得强制删除。
7. 记录迁移审计元数据：批次 ID、脱敏旧/新 key 指纹、用户内部 ID（按审计规则脱敏）、TTL、结果、错误类别；不得记录 token 明文。

注意：compare-and-delete 只能保证单个旧 key 的条件删除，不能把旧 slot 与新 slot 的写入组合成一个跨 slot 事务。因此它必须运行在旧 writer 已冻结且排空之后，并有维护窗口和可恢复批次账本。

### 阶段 D：全量核验

- 再次扫描所有 Redis Cluster primary，核对旧 key 残留数量为 0；若有残留，按异常分类，不得直接切流。
- 核对新 token key 数、设备索引、用户归属、TTL 分布与迁移前快照的差异。
- 核对已过期、已撤销、解析失败和冲突 key 数量；所有差异必须有处置记录。
- 对抽样用户执行 refresh 预演/只读一致性检查；正式启用前仍不得发出可用 token。
- 检查 Redis memory、keyspace、replication lag、cluster slot 健康和错误率。

退出条件：残留为 0 或经审批的明确隔离项；无 token 复活迹象；数量/TTL/索引差异全部解释。

### 阶段 E：启用新协议

- 部署只读兼容的新服务版本，确认所有实例理解新 schema，但 refresh 写入开关仍关闭。
- 逐实例验证配置、密钥、Redis slot 计算、脚本 SHA/版本和健康检查。
- 启用新 refresh writer；观察单实例小流量，再逐步扩大。
- 客户端必须为一次逻辑轮换生成 idempotencyKey，并在响应丢失重试时复用；服务端对同旧 token + 同 key 重放同一加密响应。
- 确认登录写入、刷新提交、logout/kick 精确 token hash 删除均使用一致的数据模型。
- 观察成功率、冲突率、replay 命中、reservation 超时、fencing 拒绝、TTL 异常、Redis 脚本错误和旧 key 残留。

## 6. 回滚策略

- 在新协议启用前，若迁移核验失败：保持 refresh 暂停，按批次账本恢复旧 key（仅在旧 key 不存在且新 key 尚未对外签发时），复核后恢复旧 writer。
- 新协议已对外签发新 token 后，不允许简单回滚到旧版本。旧版本不认识新 schema，回滚必须先停新 writer、排空请求，再执行经设计和验证的反向迁移或强制重新登录策略。
- 不得同时让旧、新 writer 活跃以追求“无停机”；安全性优先于 refresh 可用性。
- 任何无法证明 token 状态的异常，采取 fail-closed，并提供明确重新登录恢复路径。

## 7. 必需自动化测试

- 旧 key TTL 为正、无 TTL、TTL 到期边界；迁移不延长 TTL。
- 目标 key 已存在且值相同/不同；NX 冲突处理。
- compare-and-delete 在旧 value 被并发修改时不删除。
- 迁移进程在目标写入前、写入后、核验后、删除前、删除后崩溃的恢复。
- 多批次重复执行幂等；账本与 Redis 实际状态可重建。
- Cluster 多 primary/slot；脚本只操作同 slot key。
- 旧 writer 未排空时迁移必须拒绝启动。
- 新旧服务混合部署时 refresh 开关必须阻断不兼容 writer。
- logout/kick 与 refresh 并发时不能复活或误删新 token。
- 真实 Redis Cluster + 多 Auth 实例 + Gateway 的故障注入与响应丢失恢复。

## 8. 后续实现顺序

1. 已完成本轮主线源码静态调用点审计，见第 1 节。
2. 建立迁移工具 dry-run、账本、compare-and-delete 和断点恢复。
3. 建立冻结/排空控制与部署门禁。
4. 在真实 Redis Cluster 验证迁移与中断恢复。
5. 再将 Controller 接入 Reserve → AuthContext/AuthVersion → Sign → Commit/Release。
6. 最后联调 Login/Logout/Kick、客户端幂等键和 Gateway 多实例。

## 9. 验收证据模板

每次执行必须记录：
- 仓库、分支、完整 40 位 HEAD SHA；
- Redis 版本/Cluster 拓扑、脱敏环境标识；
- 命令、执行者/Runner、开始结束时间、退出码；
- 扫描总数、迁移数、过期数、冲突数、隔离数、残留数；
- TTL 差异统计、设备索引差异、失败样例指纹；
- 日志/报告路径（不包含明文 token 或密钥）；
- 状态：PASS / FAIL / NOT_RUN / NOT_VERIFIED。

当前状态：主线源码静态审计已完成；迁移工具、冻结/排空、Redis Cluster 实测、Controller 接入与 E2E 均 NOT_RUN/NOT_VERIFIED。


## 10. 2026-12-10 Refresh RotationStore Redis key 类型前置校验

- 关联 PR：`onevue-webflux#1602`（Draft，等待验收）
- 分支：`fix/mobile-refresh-commit-preflight`
- 精确 HEAD：`12c0c0b9329e89d1f2204f877c63fce7428452a4`
- 变更文件：
  - `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStore.java`
  - `onevue-auth/src/test/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStoreIT.java`

### 风险与修复

Redis Lua 脚本具有原子执行隔离，但运行时命令错误不会自动回滚脚本此前已执行的写操作。原 Commit 脚本先 SET 新 token，再 HSET 设备索引；若设备 key 被错误写成 String，HSET 会触发 WRONGTYPE，可能留下新 token 等部分状态。

本轮新增写入前 TYPE 检查：
- Reserve：校验旧 token、reservation、fencing、replay key 类型。
- Commit：校验旧 token、reservation、设备 Hash、replay、fencing key 类型；在任何写入前完成检查。
- 新增 `KEY_TYPE_INVALID` 状态，避免将数据结构损坏误判为普通冲突。
- 真实 Redis IT 新增错误设备索引类型场景，断言旧 token 保留、新 token 不存在、replay 未写入、reservation 未被误删。

### 验收状态

- CI Run #9702 / ID `48386039603`：已创建，初次查询为 queued；三个 Job 均 queued。不可标记 PASS。
- 本地 Maven/JUnit：NOT_RUN。
- 真实 Redis IT：NOT_RUN。
- Redis Cluster / 多实例 Gateway E2E：NOT_RUN。
- 本 PR 只加固存储层前置检查，不代表 Controller 已接入 RotationStore，也不代表整个 Refresh Token P0 已完成。


## 11. PR #1602 第二轮加固：提交时校验 fencing 计数

- PR：`onevue-webflux#1602`（Draft）
- 分支：`fix/mobile-refresh-commit-preflight`
- 最新精确 HEAD：`cd23ff50e40f0467629a9ffdf7c4edc5e9523550`
- 基线：`main@280221b5028750d5d10e6114b2bf4f68e3eb4130`
- 新增测试：`commitRejectsReservationWhenFencingCounterNoLongerMatches`

### 修复内容

Commit 不再只比较 reservation 字符串，还从 reservation 中解析 fencing token，并要求 fencing key 当前值与其完全一致；fencing key 缺失、计数不匹配或 reservation 不匹配时，返回 FENCED，且不写入新 token、设备索引或 replay，不删除旧 token/reservation。

### CI

- 精确 HEAD 对应 PR workflow Run ID：`48386714672`，查询时状态 `pending`，Jobs API 尚未返回 job 项。
- 前一版 HEAD `12c0c0b9329e89d1f2204f877c63fce7428452a4` 的 Run `48386039603` 不能作为最新 HEAD 验收。
- 本地 Maven/JUnit、真实 Redis IT、Redis Cluster E2E：NOT_RUN。
- PR 仍为 Draft、未合并；当前 PR base 与 main 精确 SHA 相同，mergeable=true。

## 12. Reserve 错误类型预检回归用例

- Backend PR #1602 最新精确 HEAD：`1f80d2656ea099688df6045ded89e24f4487fc49`
- 新增真实 Redis IT：`reserveRejectsWrongReservationKeyTypeBeforeChangingTokenOrFence`
- 将 reservation key 故意设为 Hash，验证 Reserve 返回 `KEY_TYPE_INVALID`，旧 Refresh Token 保留，错误类型 reservation 原值保留，且 fencing key 不创建。
- 当前 PR workflow 对该精确 SHA 尚未返回 run；本地 Maven/JUnit 与真实 Redis IT 均 NOT_RUN。
- PR 仍 OPEN + DRAFT，未合并。

## 13. 多设备索引 Hash TTL 防止被单设备轮换缩短

- Backend PR #1602 最新精确 HEAD：`06d93d3755b31ee0a24b647a3acf160a34a9645c`
- 发现 Commit 原逻辑每次轮换都对用户级 devices Hash 执行 `EXPIRE tokenTtl`。该 Hash 汇总多个设备，短 TTL 设备刷新可能缩短仍有长 TTL 设备的索引整体寿命。
- 修复为：新建 Hash 时设置 TTL；已有有限 TTL 仅当新 Token TTL 更长时延长；已有无过期时间的 Hash 不擅自改成过期键。
- 新增两项真实 Redis IT 源码：`commitDoesNotShortenExistingDeviceIndexTtl`、`commitExtendsDeviceIndexTtlWhenNewTokenOutlivesExistingIndex`。
- 精确 HEAD 尚未返回 PR workflow run；本地 Maven/JUnit 与真实 Redis IT 均 NOT_RUN。PR OPEN + DRAFT。

## 14. Release 路径也必须防 Redis WRONGTYPE

- Backend PR #1602 最新精确 HEAD：`c266030a317d6b77ae33c7b133104a9eedcdf07f`。
- Reserve/Commit 已做 Redis Key 类型预检，但 Release 之前直接 `GET reservationKey`；若 Key 被污染为 Hash，Lua 会抛 WRONGTYPE。
- Release 现先检查 reservation key 类型：仅 none/string 允许继续；异常类型返回内部哨兵值，由 Java 层显式失败，不执行删除。
- Release 入参校验同步加强：token hash、owner、数字 fencing token、幂等键长度。
- 新增真实 Redis IT 源码：`releaseRejectsWrongReservationKeyTypeWithoutDeletingIt`。
- 设备索引 TTL 回归测试的 Duration 断言也已修正。
- 最新 SHA 的 workflow 未返回；本地 Maven/JUnit 与真实 Redis IT NOT_RUN。PR 仍 OPEN/DRAFT，尚未验收。

## 15. fencing counter 字符串类型仍需整数有效性校验

- Backend PR #1602 最新提交：`5c1355f3f10f86a10c68e5357718f74a2071c05b`。
- 进一步发现 Redis TYPE=string 不能证明 fencing counter 可被 INCR；若值为非数字字符串或超出 Redis 64 位整数范围，INCR 会让 Lua 脚本报错。
- Reserve 现使用 Lua `pcall(redis.call, 'INCR', fencingKey)` 捕获异常并返回 `FENCING_INVALID`；Java 状态枚举已增加对应值。
- 新增真实 Redis IT 源码 `reserveRejectsNonNumericFencingCounterWithoutMutatingTokenOrReservation`，验证旧 Token 和异常 counter 保持不变，reservation 不创建。
- 代码和测试源码已提交；本地/真实 Redis 测试 NOT_RUN。最新 SHA 尚未返回 workflow run，不得计 PASS。

## 16. 幂等响应读取必须具备 Redis 类型防护

- Backend PR #1602 本轮提交：`4c9391dfbdc8e298a6684402768b79a9ec375fba`。
- 发现 Replay 读取路径原先直接执行 Redis GET；即使 Reserve/Commit 对 replay key 做了类型预检，独立 Replay 读取仍可能遇到错误类型并触发 WRONGTYPE。
- 新增 Lua Replay 读取脚本：先 TYPE 检查，只允许 none/string；错误类型返回 KEY_TYPE_INVALID；不存在返回 NOT_FOUND；存在返回 REPLAY|密文。
- Java 层统一校验 oldTokenHash 与幂等键长度，并将错误类型转换为明确异常。
- 新增真实 Redis IT 源码 `replayRejectsWrongKeyTypeWithoutMutatingCorruptedValue`。
- 本轮代码/测试已提交；本地 Maven/JUnit、真实 Redis IT NOT_RUN；该 SHA 当前无 workflow run，不计 PASS。

- 后续测试卫生修正：最新 Backend HEAD `b6f02a88825662df057dbeb3c9402e6b42aa60c4`，将新增 Replay 错误类型用例的动态 Redis key 纳入 AfterEach 清理，避免集成测试污染共享 Redis。


### 2026-12-10 PR #1602：精确 HEAD 编译失败与修复

- 前一精确 HEAD：`b6f02a88825662df057dbeb3c9402e6b42aa60c4`；workflow Run `48389423081` 已完成，整体 FAILURE。
- Unit Job `148609905128` 与 PostgreSQL integration Job `148609905019` 均在 `onevue-auth` testCompile 阶段失败，日志定位 `MobileRefreshTokenRotationStoreIT.java` 第 195、202 行：Redis `getExpire` 返回的 `Duration` 被赋给 `long`，导致类型不匹配。Alert adapter security smoke Job `148609905202` SUCCESS。
- 已在分支 `fix/mobile-refresh-commit-preflight` 修正两个 TTL 变量为 `Duration`，并将 TTL 保持断言改为 `ttlBefore.minusSeconds(2)`；修复提交：`920beae921f4adec409568778bf86cd56e5578b6`。
- 修复后的新 SHA 必须重新执行精确 SHA CI；前一 SHA 的失败状态不能代表新 SHA 结果。当前本地 Maven/JUnit 与真实 Redis IT 未执行，仍 NOT_RUN。
- 本次失败发生在测试编译阶段，新增 Redis 测试用例没有运行，不可记为 Redis 行为失败或 PASS。

- 后续参数边界加固：提交 `eacf626b933d2ed5bf382423f3197ff23c72f0d6` 对 Commit 的 Reservation owner/fencing token 增加与 Release 一致的非空、长度、分隔符和数字格式校验，避免不可信 Reservation 记录通过字符串拼接进入 Lua 状态比较。该改动仍待精确 SHA 验收。


### 2026-12-10：Controller 全链路切换前置审计（禁止局部接入）

审计基线：Backend PR #1602 最新提交 `eacf626b933d2ed5bf382423f3197ff23c72f0d6`。该提交的 workflow Run `48452601332` 当前 pending，尚无可读取 Job 结果。

已读取该 SHA 的 `MobileLoginController`，确认当前业务入口仍采用旧协议：

- `login -> issue`：先签发 Access Token，再分别 SET 旧格式 Refresh Token、HSET 旧设备 Hash、EXPIRE 设备 Hash；不是原子写入。
- `refresh`：GET 旧 Token 后先 DEL，再调用 `authenticateExternal` 和 `issue`；认证、签名或写入失败时旧凭证可能已经丢失；无幂等键重放契约。
- `logout`：GET 后无条件 DEL Token，再 HDEL 设备索引；与并发 Refresh 交错可能误删新状态。
- `kick`：从旧设备 Hash 取出 tokenKey 后 DEL，再 HDEL；同样是分步操作，缺少版本/指纹 CAS。
- `devices` 依赖旧 value schema。新 RotationStore 的 token/device key 使用 `auth:mobile:{userId}:...`，旧 key 不含 hash tag；两套协议不能假设在 Redis Cluster 中跨 slot 原子化。

**切换门禁**：必须先定义并验证 Login/Refresh/Logout/Kick/Devices 的统一 schema、单用户 hash tag、设备记录与 Token 的关联方式、同幂等键响应重放、Logout/Kick 与 Refresh 的 CAS/fencing 语义、旧 key 冻结/排空/迁移账本/恢复步骤，以及回滚策略。部署顺序必须保证旧 writer 停止并排空后再迁移/启用新 writer；新服务签发新 schema 后，旧版本不能直接回滚接管。未完成这些门禁前，不得只替换 Refresh Controller，也不得将 RotationStore 的单测/IT 视为端到端完成。

本审计为代码读取结论，不代表 Controller 已修改或完成验收；Login/Refresh/Logout/Kick 的真实并发与 Redis Cluster E2E 仍 NOT_RUN。


### 2026-12-10：Controller 全链路切换前置审计

审计基线：Backend PR #1602 提交 `eacf626b933d2ed5bf382423f3197ff23c72f0d6`。workflow Run `48452601332` 当前 pending。

代码读取确认 Controller 仍使用旧协议：Login/issue 分步写 Refresh Token 与设备 Hash；Refresh 先删除旧 Token 再重新认证和签发；Logout 读取后分步删除 Token 与设备索引；Kick 读取设备记录后分步删除 Token 与 Hash 字段；Devices 仍依赖旧 value 格式。上述路径没有与 RotationStore 的新 schema 统一。

切换前必须完成 Login、Refresh、Logout、Kick、Devices 的统一 schema；Refresh 幂等键重放；Logout/Kick 对 Token 版本或指纹的比较删除；Redis Cluster 同用户 hash tag；旧 writer 冻结、在途请求排空、迁移账本、断点恢复和回滚边界。旧 key 不含 user hash tag，新 key 含 `{userId}`，不得假设跨 slot Lua 原子化。未完成这些门禁前不允许只切换 Refresh Controller。

本审计是代码读取结论，不代表 Controller 已修改或 E2E 已通过。真实 Redis IT、并发 Refresh/Logout/Kick 与 Redis Cluster E2E 仍 NOT_RUN。


### 2026-12-10：全链路统一协议的实施拆分（设计基线，尚未实现）

#### Redis Key 约束

所有同一用户生命周期状态必须带相同 hash tag：

- Refresh Token：`auth:mobile:{userId}:rt:<tokenHash>`
- 设备索引：`auth:mobile:{userId}:devices`
- Rotation reservation/fencing/replay：继续使用 RotationStore 已定义的同用户 hash tag。
- 生命周期写入不得引用旧的无 hash-tag key 进入 Lua KEYS；旧 key 只允许由迁移工具在冻结窗口中单独读取/校验。

#### 设备记录约束

设备 Hash 的 field 为 deviceId，value 应采用有版本的结构化格式，至少包含：schemaVersion、tokenHash、deviceName、lastActiveAt、tokenIssuedAt。不能继续依赖 `deviceName|lastActiveAt|refreshKey` 的隐式位置解析。写入与删除都要验证 schemaVersion；未知版本 fail-closed，不得猜测 token key。

#### 原子生命周期操作

1. Login：先完成身份认证/MFA/AuthVersion 检查并生成候选凭证；单用户 Lua 一次性写入 Refresh Token 与设备记录。发生冲突/写入失败时不返回凭证。
2. Refresh：保留现有 Reserve → fresh authenticateExternal → fresh AuthContext/AuthVersion → 候选签发 → Commit。Commit 一次性消费旧 Token、写新 Token、更新设备索引、保存加密响应。相同旧 Token + 相同幂等键重放原响应；不同幂等键竞争返回冲突。
3. Logout：通过当前 Refresh Token 定位 userId/deviceId/tokenHash；Lua 同时校验 Token value 与设备记录 tokenHash 匹配后删除两者。旧请求不能删除已经被 Refresh 替换的新 token。
4. Kick：先校验操作者 Refresh Token；从目标设备记录取 tokenHash，再在 Lua 中校验目标设备记录仍指向该 hash 且目标 Token value 匹配后删除。若目标设备刚完成 Refresh，旧读值必须返回 STALE，不得删除新 Token。
5. Devices：验证当前 Refresh Token 存在且未过期后读取同一 hash-tag 设备 Hash；只解析已知 schemaVersion。

#### 迁移与发布

- 第一阶段：部署只读兼容/观测代码，统计旧格式数量、TTL、异常值，不写新旧双协议。
- 第二阶段：冻结所有旧格式写入入口，停止旧实例接流量并排空在途请求；以用户为单位迁移，目标 key 仅 NX 写入，TTL 不超过源 TTL；迁移前后核验设备记录与 Token 指纹，记录批次账本、源/目标摘要和断点。
- 第三阶段：完成抽样与全量核验后启用新写入；保留迁移账本和告警观察窗口。
- 回滚：一旦新 schema 已有写入，不得直接回滚到不识别新 key 的旧二进制。回滚必须先停写、排空，再执行经过验证的反向迁移；无法安全反迁时强制重新登录优于复活旧 Refresh Token。

#### 必须新增的验收场景

- Login 与 Logout 并发、Refresh 与 Logout 并发、Refresh 与 Kick 并发、两个 Refresh 同幂等键/不同幂等键竞争。
- Commit 成功但 HTTP 响应丢失后同幂等键重放；重放不得生成第二个 token。
- 设备记录指向旧 tokenHash、Token value 与设备记录不一致、未知 schemaVersion、错误 Redis key 类型。
- Redis Cluster：每个 Lua KEYS 的 slot 一致性；旧 key 不得被纳入新协议脚本。
- 迁移中断恢复、NX 冲突、TTL 保持、不复活已消费 token、旧 writer 仍存活时迁移门禁拒绝启动。

**状态**：上述为实施设计与验收清单，不代表业务代码已接入；Controller 当前仍使用旧协议。实施必须拆成可独立 review 的存储原子操作、Controller 编排、迁移工具/门禁三个阶段。


### 2026-12-10：Refresh API 幂等契约接入门禁

当前 `MobileLoginController.RefreshRequest` 仅包含 `refreshToken` 与 `deviceId`，尚无幂等键；Controller 也未注入 RotationStore 或加密重放响应的编码/解码组件。RotationStore 的 Commit 要求写入 `encryptedReplayResponse`，Replay 返回的也是密文，因此 API 编排层不能直接把明文 `MobileTokenResponse` 塞入 replay 存储。

在 Controller 接入前必须完成以下契约：

1. 客户端每次逻辑 Refresh 生成一个不可变幂等键；同一次请求超时重试必须复用同一个键，不同逻辑刷新必须使用新键。
2. 服务端从明确的 API 字段或 `Idempotency-Key` 请求头读取该值，限制长度/字符集并拒绝缺失值；不得用服务端每次请求新生成的随机值代替客户端幂等键。
3. 幂等键必须绑定旧 Refresh Token 的 hash 和用户维度；不得跨用户或跨旧 Token 重用。
4. 成功响应先序列化并使用服务端密钥加密，Commit 原子保存密文；Replay 只返回已保存密文，服务端解密后恢复原始响应。密钥轮换必须支持 replay TTL 窗口内的历史密钥解密。
5. 加密、序列化、fresh authentication、AuthVersion 投影或 Token 签发任一步失败，均必须在旧 Token 尚未被 Commit 消费时 Release 当前 reservation；Release 只允许原 owner/fencing/idempotency 三者匹配。
6. Commit 结果只有 COMMITTED 才返回新 Token；REPLAY 必须返回原始响应；IN_PROGRESS/CONFLICT/FENCED/INVALID/KEY_TYPE_INVALID 必须映射为稳定且不泄露内部状态的 API 错误。
7. 客户端必须在安全存储中保留幂等键直到拿到确定响应；不得把每次 HTTP retry 当作新的 Refresh 操作。

**当前状态**：以上是接入前置契约，不代表客户端或 Controller 已实现。Controller DTO、客户端 SDK/调用方、响应加密组件、RotationStore 编排和端到端测试需作为同一交付链评审，不能只改服务端一个方法。


### 2026-12-10：复核响应加密器现状并修正接入审计

复核基线：`onevue-webflux@eacf626b933d2ed5bf382423f3197ff23c72f0d6`。

此前审计中“尚无响应加密组件”的表述需要更正：该精确 SHA 已包含以下组件与测试源码：

- `MobileRefreshReplayCipher`：使用 AES/GCM/NoPadding、12 字节随机 nonce、128-bit GCM tag；将关联数据作为 AAD；密文带 `v1.` 前缀。
- `MobileAuthProperties.rotationReplayEncryptionKey`：从部署配置读取 Base64 密钥；运行时要求解码后为 32 字节；缺失或非法时加解密调用失败，不存在明文回退。
- `MobileRefreshReplayCipherTest`：覆盖同 AAD 加解密、AAD 篡改拒绝、缺少密钥拒绝、密钥长度错误拒绝。

但以下接入与运维缺口仍然成立：

1. `MobileLoginController` 构造器没有注入 `MobileRefreshTokenRotationStore` 或 `MobileRefreshReplayCipher`；RefreshRequest 仍只有 refreshToken/deviceId，refresh 仍执行旧 GET→DEL→重新认证→issue 流程。
2. `MobileRefreshReplayCipher` 当前只使用单一配置密钥，版本前缀固定为 `v1.`，没有 key ID、历史密钥环或按密文版本选择解密密钥的实现。密钥轮换可能使 replay TTL 窗口内的旧密文无法解密。
3. `MobileAuthProperties` 目前只是普通配置属性；从已审阅源码未见启动阶段对 replay 密钥存在性/长度的 fail-fast 校验。当前是调用 encrypt/decrypt 时才检查，不能证明部署启动时已拒绝不完整配置。
4. 加密器的单元测试不证明 Controller 已调用加密器，也不证明 Commit 原子保存密文、Replay 解密后返回原始 HTTP 响应，或响应丢失恢复链路成立。

因此准确状态应记录为：**AES-GCM 加密原语与单元测试已存在；Controller 编排、客户端幂等键、密钥轮换/启动校验、真实 Redis 响应重放及端到端恢复仍未接通/未验收。** 不得继续写成“加密组件不存在”，也不得将现有 Cipher 单测计为完整 Refresh DoD 通过。


### 2026-12-10：客户端调用方与测试覆盖面复核

基于 Backend `eacf626b933d2ed5bf382423f3197ff23c72f0d6` 与 Admin `main` 树复核：

- Backend 当前可见的移动端认证相关测试只有 `MobileRefreshReplayCipherTest` 与 `MobileRefreshTokenRotationStoreIT`；未发现 `MobileLoginController` 专项集成测试。Store IT 覆盖 Redis 脚本状态，不覆盖 Controller Reserve→fresh AuthContext→签发→Commit/Release 编排。
- Admin 的 `src/api/mobile.ts` 是移动 APP 版本/反馈管理 API，路径为 `/bpm/mobile/app-versions`、`/bpm/mobile/app-feedback`，不是移动端登录/Refresh SDK，不能作为幂等键客户端已接入的证据。
- Admin `e2e/session-refresh-resilience.spec.ts` 验证的是 BFF `/api/auth/session/me` 会话探测重试与 401 登出，不是 `/auth/mobile/refresh`，不得重复计入 Mobile Refresh E2E。
- 当前已审阅仓库范围内，尚未定位到移动端 APP 实际调用 `/auth/mobile/refresh` 的客户端工程/代码路径。此项标记为 `NOT_LOCATED`，不是断言整个组织没有客户端仓库。服务端 API 改造前必须定位真实调用方并做兼容评估；若客户端不在当前两个仓库，需纳入对应仓库/版本的联动验收。

验收隔离：Store IT 的源码存在不代表当前精确 SHA 已执行；当前精确 SHA 的 CI Run 仍以 Actions 状态为准。BFF 会话 E2E 与移动 Refresh E2E 分开记账。


### 2026-12-10：CI 工作流未显式调度 Mobile Refresh Store IT

检查 Backend 精确 HEAD `eacf626b933d2ed5bf382423f3197ff23c72f0d6` 的 `.github/workflows/backend-ci.yml`：

- Unit job 执行 `./mvnw -B -ntp test`，工作流中未见显式 `-Dtest=MobileRefreshTokenRotationStoreIT`。
- PostgreSQL integration job 虽然启动 Redis 并设置 `ONEVUE_REDIS_TEST=true`，但逐个显式调度的 Redis 集成测试目前是 `RedisAuthSessionStoreIT,WsTicketRedisIT` 与 `RedisAuthAttemptLimiterIT`；未见 `MobileRefreshTokenRotationStoreIT`。
- 因此该 CI Run 即使最终 PostgreSQL job 成功，也不能作为 MobileRefreshTokenRotationStoreIT 已执行的证据。Cipher 单测是否由 unit job 执行，应以最终 Surefire 测试报告为准；不能由工作流步骤名称推断测试计数。
- 必须新增独立、可审计的 Mobile Refresh Redis IT workflow step，运行 `./mvnw -B -ntp -pl onevue-auth -am -Dtest=MobileRefreshTokenRotationStoreIT -Dsurefire.excludedGroups= -Dsurefire.failIfNoSpecifiedTests=false test`，保存 Surefire XML、命令、退出码和日志；待 Controller 集成后再增加 Controller/多实例故障注入套件。

当前精确 SHA 的 Run `48452601332` 正在执行其他 PostgreSQL/Redis suites；不应将它们计为 Mobile Refresh Store IT。此项是 CI 覆盖缺口，不是当前代码测试失败。


### 2026-12-10：将 Mobile Refresh Redis IT 加入 Backend CI

发现 `backend-ci.yml` 未显式运行 `MobileRefreshTokenRotationStoreIT` 后，已在 Backend PR #1602 分支补充独立步骤：

- 文件：`.github/workflows/backend-ci.yml`
- 新步骤：`Mobile Refresh Token rotation Redis IT`
- 命令：`./mvnw -B -ntp -pl onevue-auth -am -Dtest=MobileRefreshTokenRotationStoreIT -Dsurefire.excludedGroups= -Dsurefire.failIfNoSpecifiedTests=false test`
- 该步骤复用 integration job 已启动的真实 Redis 服务与测试环境变量，不用 Mock Redis。
- 工作流文件提交：`fd58b551797715a6b0e3dfb78c5a14cea8b39f8e`。
- 新精确 HEAD `fd58b551797715a6b0e3dfb78c5a14cea8b39f8e` 对应 Run #9719 / `48454142759`，刷新时为 `pending`，尚无终态与测试计数；不得把旧 HEAD Run #9718 结果继承到新 SHA。

此提交只补齐现有 Store IT 的 CI 调度，不代表该测试已通过，也不代表 Controller/客户端流程已完成。等待 Run #9719 的独立步骤结果及 Surefire XML。

### 2026-12-10：扩大移动端客户端仓库范围核对

检查当前 GitHub 连接可访问的 `jake1012wj` 仓库清单，除 Backend/Admin/Code History/Ops 外，发现 `uniapp-master`，因此进一步核对其移动端请求层：

- `src/common/http.interceptor.ts` 中 token 是空字符串示例值；没有真实 Token 持久化、Refresh 请求、401 刷新协调或刷新重试逻辑。
- `src/common/request.ts` 是通用 uni.request 封装，包含请求并发跟踪/取消功能，但没有移动 Refresh 协议。
- 在该仓库树中仅发现模板登录页面和通用请求文件；未定位到 `/auth/mobile/refresh` 调用。
- 因此 `uniapp-master` 当前只能判为通用 UniApp 模板/请求底座，不能认定为本项目实际移动客户端，也不能据此设计强制升级或直接改造调用方。
- 当前可访问仓库范围内仍未定位真实 APP 调用方。后端不能贸然把 `idempotencyKey` 改为必填而不做旧客户端兼容策略。建议先确认实际 App repo/package 与发布版本；如暂时无法定位，服务端需采用显式协议版本/灰度兼容窗口，拒绝对旧协议做危险的静默懒迁移。

本次是仓库清单扩展后的证据补充，不代表已经覆盖所有可能的外部/未授权私有仓库。


### 2026-12-10：Store IT 并发覆盖复核与最新 CI 进度

对 Backend 分支 `fd58b551797715a6b0e3dfb78c5a14cea8b39f8e` 的 `MobileRefreshTokenRotationStoreIT` 逐项复核：

- 已有不同幂等键 16 路并发 Reserve 测试，断言恰好 1 个 RESERVED、其余 15 个 CONFLICT。
- 已有同一幂等键顺序重试测试（活动 reservation 返回 IN_PROGRESS）和 Commit 后顺序重放测试（REPLAY 返回同一加密响应）。
- 尚未看到同一幂等键 16 路同时并发的竞态测试。建议增加该测试，断言恰好 1 个 RESERVED、其余 15 个 IN_PROGRESS、无 CONFLICT；这是对同一逻辑请求的并发重试语义覆盖，不等于 Controller/HTTP 层重放验收。
- Cipher 测试目前覆盖同密钥往返、AAD 篡改、缺失密钥、错误密钥长度；尚无 key-id/历史密钥环轮换测试。

最新精确 SHA 的 CI Run #9719 / ID `48454142759`：
- Alert adapter security smoke job 已 SUCCESS。
- Unit tests job 正在执行；Run 总体仍 queued。
- PostgreSQL integration job queued，Mobile Refresh Redis IT 步骤尚未运行。
- 当前没有 artifacts，尚无 Surefire 测试计数。

本记录是覆盖审计，不将未运行的测试标记为通过。Controller 仍未调用 RotationStore/Cipher，移动端真实调用方仍 NOT_LOCATED。


### 2026-12-10：补齐同一幂等键并发 Reserve 测试

在 Backend 分支 `fix/mobile-refresh-commit-preflight` 新增 `concurrentSameIdempotencyKeyProducesOneReservationAndOnlyInProgressFollowers`：对同一 user、old token hash 和同一逻辑幂等键同时发起 16 个 Reserve，断言恰好 1 个 RESERVED、15 个 IN_PROGRESS、0 个 CONFLICT，并确认旧 Refresh Token 未被消费。该测试使用真实 Redis IT 基础设施（不是 Mock Redis），但其执行结果必须以新 SHA 的 CI 日志为准。

提交：`5b97b0e28bb8953a32921d22cfa635567bfddc82`。
该 SHA 新触发 Run ID `48455298379`；刚触发时 run pending，Jobs API 尚未生成结果。旧 SHA `fd58b551797715a6b0e3dfb78c5a14cea8b39f8e` 的 Unit tests SUCCESS、Alert smoke SUCCESS 属于旧 SHA，不转移为新 SHA 的验收结论。

本次仍未解决 Controller 尚未接入 RotationStore/Cipher、单密钥 v1 replay key rotation、真实移动端 APP 调用方 NOT_LOCATED 等系统级缺口。


### 2026-12-10：旧 SHA 的 Mobile Refresh Redis IT 首次完成执行

对旧代码 SHA `fd58b551797715a6b0e3dfb78c5a14cea8b39f8e`，Run ID `48454142759` 的最新 Jobs API 已显示：
- Unit tests job：SUCCESS；
- Alert adapter security smoke：SUCCESS；
- PostgreSQL integration job：仍 IN_PROGRESS；
- 其中独立步骤 `Mobile Refresh Token rotation Redis IT`（step 29）已 COMPLETED / SUCCESS。

重要限定：该步骤执行的是旧 SHA（未包含同一幂等键 16 路并发新测试）的源码。GitHub Job Logs 下载接口返回 404，Run artifacts 列表为空，因此当前只能确认该步骤结论 SUCCESS，无法从可取回的日志核实 Surefire 测试计数。PostgreSQL job 尚未结束，不能将整个 Run 标记为 SUCCESS。

新增同幂等键并发测试的最新 SHA 为 `5b97b0e28bb8953a32921d22cfa635567bfddc82`，Run ID `48455298379` 刚触发时 pending，Jobs API 暂无结果；必须等待该 SHA 自己的 CI 执行结果。


### 2026-12-10：Controller 接入前源码复核（精确到 5b97b0e）

对 Backend SHA `5b97b0e28bb8953a32921d22cfa635567bfddc82` 重新读取了 `MobileLoginController`、`MobileRefreshTokenRotationStore`、`AuthService`、`TokenService` 和 `application.yml`，确认以下事实：

1. `MobileLoginController.RefreshRequest` 仍只有 `refreshToken`、`deviceId`，没有幂等键；不能在没有真实 App 兼容/发布策略的情况下直接改为必填。
2. Controller 的 `refresh()` 仍执行旧格式 Redis GET → DEL → `authenticateExternal(userId, tenantId)` → `issue()`。认证或签发失败时旧 token 已删除；没有 Reserve/Commit/Replay/Release。
3. `issue()` 仍以分步写入旧 key：SET refresh token、HSET 设备索引、EXPIRE 设备 Hash。登录、刷新、注销、踢设备仍是旧 schema。故只替换 refresh() 会制造双 schema 和设备索引不一致。
4. Store 的新 schema 为 `auth:mobile:{userId}:...`，旧 Controller key 为 `auth:mobile:rt:<hash>` 与 `auth:mobile:devices:<userId>`；两者 Redis Cluster slot 不一致，禁止把旧 key 与新 key 放进同一 Lua 脚本。
5. `MobileRefreshReplayCipher` 有 AES-256-GCM、随机 12-byte nonce、AAD、`v1.` 前缀，但只有单个 `rotationReplayEncryptionKey`。当前 `application.yml` 的 `onevue.auth.mobile` 仅配置 Access/Refresh TTL，未配置 replay encryption key 的环境变量映射；运行时没有密钥会在 encrypt/decrypt 时失败。也没有 key-id/keyring、历史密钥保留或启动时 fail-fast。
6. 当前 Backend tree 中没有 MobileLoginController 专项测试；可见专项测试只有 Cipher 单测和 Store Redis IT。不得把 Store IT PASS 等同于 HTTP 层刷新契约通过。
7. `AuthService.authenticateExternal(userId, tenantId)` 提供 fresh AuthContext 入口；`TokenService.generateToken(ctx, Duration)` 提供显式 TTL 签发入口。Controller 接入时必须基于 Reserve 成功后重新加载 fresh AuthContext，检查 userId/tenantId/AuthVersion，再签发；不得复用旧设备 Hash 中的权限快照。

迁移实施约束：先定义版本化请求契约（幂等键由客户端生成并在同一逻辑重试中复用），再统一 Login/Refresh/Logout/Kick/Devices 所有写路径；采用冻结旧 writers、排空在途请求、按批次带账本迁移并核验的方案。迁移过程需支持恢复点，不允许懒迁移造成已消费 token 复活。回滚前必须停止新 schema 写入并确认反向迁移安全，否则要求重新登录而非回滚到不识别新 schema 的旧服务。

本节是源码审计和实施约束，不代表 Controller 已完成改造或新增了 HTTP 测试。


### 2026-12-10：补齐 replay 加密密钥环境变量映射

源码审计发现 `MobileAuthProperties.rotationReplayEncryptionKey` 已支持配置绑定，但 `onevue-auth/src/main/resources/application.yml` 没有把部署环境变量映射到该属性。已在移动端配置段增加：

```yaml
rotation-replay-encryption-key: ${ONEVUE_AUTH_MOBILE_ROTATION_REPLAY_ENCRYPTION_KEY:}
```

生产部署应注入 Base64 编码的 32 字节 AES 密钥；空值不会启用明文降级，Cipher 仍会在 encrypt/decrypt 时 fail-closed。该改动仅修复环境变量入口，不实现 key-id/keyring、历史密钥轮换或启动 fail-fast，也不表示 Controller 已接入 Cipher。

Backend 分支提交：`e8beba001cd0a902429942391993769ecd6ec893`。提交后 PR HEAD 已更新为该 SHA；对应 workflow run 在刷新时尚未返回，验收标记为 NOT_RUN / NOT_VERIFIED，等待 GitHub Actions 触发。


### 2026-12-10：Run #9719 终态刷新更正

再次刷新后，旧 SHA `fd58b551797715a6b0e3dfb78c5a14cea8b39f8e` 对应 Run ID `48454142759` 已从 IN_PROGRESS 转为 `completed / success`。该 Run 的三个 jobs（Unit tests、Alert adapter security smoke、PostgreSQL integration tests）均 completed / success；PostgreSQL job 内 `Mobile Refresh Token rotation Redis IT` 步骤也 completed / success。

仍需保留的限制：GitHub Job Logs 下载返回 404 BlobNotFound，Run artifacts 列表为空，无法确认该 Redis IT 的 Surefire 测试数；且该 SHA 不含随后新增的同幂等键 16 路并发测试。

后续 SHA 状态：
- `5b97b0e28bb8953a32921d22cfa635567bfddc82` / Run `48455298379`：queued；PostgreSQL job 已 in_progress，Unit 与 Alert jobs queued。
- `e8beba001cd0a902429942391993769ecd6ec893` / Run `48456025900`：pending，Jobs API 尚无 job。

不得把 Run #9719 的整体 SUCCESS 或 Redis IT SUCCESS 外推到以上两个新 SHA。


### 2026-12-10：最新 HEAD e8beba00 验收刷新与并发测试复核

本轮重新读取 Backend PR #1602、精确分支文件及 workflow：

- PR 当前 HEAD：`e8beba001cd0a902429942391993769ecd6ec893`；PR OPEN / Draft / mergeable=true，未合并。
- 精确 HEAD 对应 backend-ci Run #9721 / ID `48456025900`，状态 `pending`、conclusion=null；Jobs API 当前返回空数组。当前 SHA 的 Unit、Alert、PostgreSQL/Redis IT 均不得标记 PASS，统一为 NOT_RUN（workflow pending）。
- 已读取该 HEAD 的 `MobileRefreshTokenRotationStoreIT.java`，确认包含 `concurrentSameIdempotencyKeyProducesOneReservationAndOnlyInProgressFollowers`：16 路并发同一逻辑幂等键，断言 1 RESERVED、15 IN_PROGRESS、0 CONFLICT，并确认旧 token 仍存在。该测试确实在当前分支源码中，但执行证据仍待 Run #9721。
- 当前分支同时包含 replay encryption key 环境变量映射 `ONEVUE_AUTH_MOBILE_ROTATION_REPLAY_ENCRYPTION_KEY`；这只补配置入口，不代表 key-id/keyring、历史密钥轮换或启动 fail-fast 已实现。
- 再次核对 `MobileLoginController`：RefreshRequest 仍只有 refreshToken/deviceId；refresh 仍是旧 schema GET → DEL → fresh authenticate → issue。Login/Logout/Kick/Devices 仍使用旧 key schema，Controller 仍未调用 RotationStore/Cipher。该结论来自当前主线源码，且 PR diff 未涉及 Controller 文件。
- 因而当前工作仍是 Store 防护与 Redis IT；不能宣称 HTTP Refresh 轮换、响应丢失恢复、全设备操作原子一致或真实客户端幂等协议已交付。

下一步门禁：等待 Run #9721 生成 jobs 并完成；确认 PostgreSQL job 内独立 Mobile Refresh Redis IT 步骤实际执行，读取 Surefire 报告/原始日志。若 Run 仍 pending，不重复运行旧 SHA 测试；并行推进 Controller 全链路迁移设计与 keyring 兼容设计，但应放在独立分支/PR，避免扩大当前存储防护 PR 的变更面。


### 2026-12-10：Controller 全链路迁移实施门禁细化

结合 Issue #1600 的 Definition of Done 与当前 Controller/Store 实现，迁移不能采用“先把 refresh() 改成新 Store、其他接口以后再说”的切片方式。必须按以下依赖顺序实施，且每阶段独立可回滚：

#### 阶段 A：协议和身份绑定（不改变现有写路径）

- 明确 API 协议版本，例如请求头 `X-Mobile-Refresh-Protocol: 2`；v2 请求携带客户端生成的 `Idempotency-Key`。同一逻辑请求重试复用 key，不同逻辑刷新必须换 key。
- 服务端将 userId、tenantId、deviceId、oldTokenHash、idempotencyKey 规范化后形成 AAD/幂等绑定摘要；不能把客户端明文 token 或可控用户字段单独作为授权依据。
- v1 旧客户端继续走受限兼容窗口；不能在未定位真实 App 与最低支持版本前直接全量拒绝 v1，也不能对 v1 做无锁懒迁移。
- 幂等键缺失、格式不合法、跨用户/设备重用必须返回稳定错误，且不得触碰旧 Token 状态。

#### 阶段 B：Replay 密钥环（先于 Controller 写入）

- 新密文格式应携带明确版本和 key ID，例如 `v2.<keyId>.<base64url(nonce|ciphertext|tag)>`；AAD 必须绑定旧 token hash、user/tenant/device 和幂等键。
- 配置至少包含 active key ID、active 32-byte AES key、历史 key ID→key 映射；encrypt 只用 active key，decrypt 按密文 key ID 查 keyring。禁止未知 key ID、错误 key 长度、缺失 active key 时回退明文。
- 历史密钥保留时间不得短于 replay TTL + 最大部署传播/回滚缓冲；删除历史 key 前必须确认所有对应 replay 已过期或已清理。
- 兼容读取现有 v1 密文需要明确 legacy key 迁移期；不得把 v1 当作新格式继续加密。配置验证应在启用协议 v2 的应用启动阶段 fail-fast，而不是等第一笔 Refresh 请求才报错；若 v2 尚未启用，不应无条件阻断现有服务启动。
- 必测：active key 加密、旧 key 解密、切换 active key 后旧 replay 仍可解密、未知 key ID 拒绝、AAD 篡改拒绝、无 active key 拒绝、错误密钥长度拒绝。

#### 阶段 C：统一 Redis schema 与写入者

- 新 key 全部使用同一 user hash tag：`auth:mobile:{userId}:...`。Lua 只操作同 slot keys；旧格式 key 不得与新格式 key 混合传入 Cluster Lua。
- 统一 login/refresh/logout/kick/devices 的数据模型：Refresh Token 哈希、设备索引中的 token hash/version、reservation/fencing、encrypted replay。设备索引更新必须与 Token 生命周期一致。
- Login 的新 Token + 设备索引使用一个原子脚本提交；Logout/Kick 使用 token hash/version 条件删除，避免旧请求误删并发轮换产生的新 Token。
- Devices 查询必须验证当前凭证属于请求者，并只暴露必要设备元数据；不得从旧 Hash 中复用过期权限快照。

#### 阶段 D：Refresh 两阶段状态机

1. 先检查 replay：若同 key 已提交，按 AAD 解密并返回原响应。
2. Reserve Lua：确认旧 Token ACTIVE，写入短租约 reservation（owner + fencing + idempotency digest），不消费旧 Token。
3. 通过 `authenticateExternal(userId, tenantId)` 重新加载 fresh AuthContext；核验 user/tenant 状态与 AuthVersion 投影，失败则 owner/fencing 条件 Release。
4. 生成新 Token 与完整响应；使用 active key 加密响应。
5. Commit Lua：核验旧 Token、reservation owner、fencing counter、幂等摘要、设备索引 key 类型和新 Token 不冲突；原子写新 Token、设备索引、加密 replay，再删除旧 Token/reservation/fencing。
6. 仅 COMMITTED 返回新响应；相同幂等键 REPLAY 返回原响应；IN_PROGRESS/CONFLICT/FENCED 等映射稳定 API 错误。Commit 结果未知时客户端必须用相同 key 查询/重试，不可生成新 key。

#### 阶段 E：迁移、观测和回滚

- 先冻结旧 writers 的新增入口并统计在途请求；按 user/device 分批迁移，记录 batch ID、输入游标、成功/跳过/失败数量和可恢复 checkpoint。
- 迁移写入采用 NX/版本比较，不延长原 token TTL；每批完成后核对 token hash、设备索引、TTL 和用户/租户归属。
- 灰度期间监控 v1/v2 请求量、Reserve/Commit/Replay/Release 状态分布、密钥 ID 使用量、未知 key ID、迁移失败和旧 schema 残留；设置停止阈值。
- 回滚必须先停 v2 写入、排空在途请求，再做有账本的反向迁移。若无法证明新状态可安全反迁，不得回滚到不识别 v2 schema 的旧服务，应要求客户端重新登录。

#### 验收矩阵（每项均需当前 SHA 的真实证据）

- Store Redis IT：相同 key 并发、不同 key 并发、fencing 迟到 owner、reservation 到期、key 类型损坏、TTL 不缩短、commit/replay。
- Controller HTTP IT：fresh AuthContext/AuthVersion 失败保留旧 Token、Commit 前故障 Release、Commit 后响应丢失同 key 恢复完全相同 JSON、新 key 冲突、旧协议兼容、跨 tenant/device 拒绝。
- 全接口 IT：login/logout/kick/devices 与 refresh 并发交错，不能误删新 Token，设备索引和 Token 一致。
- 部署验收：Redis Cluster 同 slot、多实例并发、滚动发布期间 v1/v2 协议兼容、keyring active/previous key 滚动切换。
- 证据必须包括精确 40 位 SHA、workflow/run/job/step、命令、退出码、测试计数、失败详情与日志路径。没有这些字段时标记 NOT_VERIFIED，不用“看起来通过”代替。

本节是实施门禁和状态机设计，不表示上述阶段已实现。当前 PR #1602 仍只处理 Store 防护与测试调度；Controller/客户端/迁移/Keyring 仍未交付。


### 2026-12-10：独立 PR #1603 实现 Replay keyId 密钥环（等待 CI）

在 Backend PR #1602 的精确基线 `e8beba001cd0a902429942391993769ecd6ec893` 上创建独立分支 `feat/mobile-refresh-replay-keyring`，提交并发起 Draft PR #1603：

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1603`
- 当前 HEAD：`bb3a154470e8043b1ed18dc5180781146ef714ca`
- 变更文件仅 3 个：`MobileAuthProperties.java`、`MobileRefreshReplayCipher.java`、`MobileRefreshReplayCipherTest.java`。
- 新密文格式为 `v2.<keyId>.<Base64URL(nonce|ciphertext|tag)>`；加密只用 active keyId；解密按 keyId 从 keyring 选择活动或历史 AES-256 key。
- 保留 `v1.` 读取路径，只用于迁移期解密；新写入不再产生 v1。
- 测试源码覆盖 active key 加解密、active key 切换后 previous key 解密、未知 keyId、缺失 active keyId、非法 key 长度、AAD 篡改及 v1 迁移读取。轮换测试使用不同密钥材料，避免错误地使用 active key 也能通过。
- 代码未执行本地 Maven；不能宣称测试通过。

PR #1603 Run #9722 / ID `48457512765`（旧 SHA `98ed70619c989d9940ac2ba6a2078e3a1807df24`）当时为 queued，Unit/Alert/PostgreSQL jobs 均 queued。随后测试强化产生新 HEAD `bb3a154470e8043b1ed18dc5180781146ef714ca`，旧 SHA 的 Run 不可作为新 HEAD 的验收证据；需重新查询该精确 SHA 的 workflow。

安全边界：当前 PR 仍未实现启动 fail-fast、运维密钥装载/轮换自动化、密钥保留期强制校验，也未接入 Controller/RotationStore。配置必须提供有效 active keyId 和完整 keyring；历史 key 至少保留 Replay TTL + 部署传播/回滚缓冲期。PR 为 Draft，不合并、不部署。


### 2026-12-10：PR #1603 最终测试源码修正与 CI 重新触发

- 对密钥轮换测试辅助方法进行源码回读时发现，第一次补入不同密钥材料的测试代码包含字面量换行转义，可能导致 Java 编译失败。已修正为真实换行并重新读取文件确认格式正常。
- 修正提交后 PR #1603 当前 HEAD 更新为 `083ed94213f1690a052336001a35c8e02aa84784`；变更仍为 3 个文件，base 仍为 PR #1602 分支，mergeable=true。
- 当前精确 HEAD 对应 Run #9725 / ID `48457787928` 为 pending，Jobs API 暂无 jobs；当前 SHA 测试 NOT_RUN。此前 #9722/#9724 都是更早 SHA，不可继承。
- PR #1602 的 Run #9721 / ID `48456025900` 仍在执行：Alert security smoke completed/success；PostgreSQL job in_progress，其中 `Mobile Refresh Token rotation Redis IT` step 29 completed/success；Unit tests queued。Redis IT 的这个 SUCCESS 仅属于 PR #1602 SHA `e8beba001cd0a902429942391993769ecd6ec893`，不能外推到 PR #1603。
- 当前未获取 Surefire 测试计数或完整日志，故不报告测试数量；PR #1603 尚未本地 Maven 验证。


### 2026-12-10：PR #1602 合并状态刷新

后续再次刷新 GitHub 时发现 PR #1602 已由 GitHub 记录为 merged：

- merge commit：`866a299b8b596832bad681ef8357a1e8dbfafae6`
- PR #1602 head：`e8beba001cd0a902429942391993769ecd6ec893`
- 合并时间：`2026-12-10T02:34:13Z`
- 本轮没有执行合并操作；这是刷新时观察到的远端状态。
- 合并时关联 Run #9721 / `48456025900` 仍在运行：Alert security smoke SUCCESS；PostgreSQL job IN_PROGRESS，其中 Mobile Refresh Token rotation Redis IT step 29 SUCCESS；Unit tests queued。不能将整体 workflow 标记 SUCCESS，合并动作本身也不能替代剩余 job 结果。
- PR #1603 已将 base 从已合并的 PR 分支切换到 `main`，保持仅 3 个 keyring 文件变更；HEAD `083ed94213f1690a052336001a35c8e02aa84784`，Run #9725 / `48457787928` pending，Jobs API 暂无 jobs。

Issue #1600 仍 OPEN。PR #1602 合并仅交付 Store 防护/Redis IT，不代表 Controller HTTP 全链路和客户端响应丢失恢复完成。


### 2026-12-10：PR #1603 增加 Replay v2 条件式启动校验

在 PR #1603 分支 `feat/mobile-refresh-replay-keyring` 上继续补齐密钥环启动配置门禁：

- 新增 `rotation-replay-enabled`，默认 false；未启用时不强制要求 keyring，避免尚未迁移的部署因新配置缺失而无法启动。
- 启用 v2 时，`MobileAuthProperties` 的 `@PostConstruct` 校验活动 keyId、活动密钥存在性、所有 keyId 字符集及所有密钥 Base64/32 字节长度；任一错误直接阻止 Spring Bean 初始化。
- `MobileRefreshReplayCipher` 的 encrypt/decrypt 在 v2 未启用时直接拒绝调用，避免仅配置了密钥却无显式启用开关。
- application.yml 增加环境变量开关、活动 keyId 环境变量及通过 Nacos/安全配置中心提供 `onevue.auth.mobile.rotation-replay-keyring.<keyId>` map 的说明；默认关闭。
- 新增 `MobileAuthPropertiesTest`，覆盖默认关闭兼容、缺失活动 keyId、缺失活动密钥、非法 Base64、非 32 字节密钥及活动/历史密钥配置；Cipher 测试增加 disabled 拒绝行为。
- 当前 PR HEAD：`7181c1d3bc069f2a73373b8251dd481bb484a04b`；Run #9730 / ID `48458469830` pending，Jobs API 暂无 jobs。当前 SHA 测试 NOT_RUN；本地 Maven 未执行。
- PR #1603 仍 OPEN / Draft / mergeable=true，变更文件 5 个。新增启动校验仍不代表密钥保留期被自动强制、Controller 已接入或端到端 Refresh 完成。

配置运维边界：历史 key 的保留期仍是运维约束，需至少覆盖最大 Replay TTL + 发布传播/回滚缓冲；当前实现能验证 key 存在和格式，但不能自动判断某个历史 key 是否仍被 Redis Replay 记录引用。Nacos 配置刷新后也不会再次执行 `@PostConstruct`，因此密钥轮换需通过受控发布/重启执行，不能把运行时热刷新视为已验证的密钥切换。


### 2026-12-10：PR #1603 关闭未合并，条件式启动门禁转入新 PR #1604

再次刷新远端发现 PR #1603 已 CLOSED 且 `merged=false`，本轮未尝试重开。其分支仍保留，提交 `7181c1d3bc069f2a73373b8251dd481bb484a04b`；Run #9730 / `48458469830` 仍 pending、Jobs API 空，不能标记通过。

为避免把关闭 PR 当作已交付，基于当前 `main` 新建分支 `fix/mobile-refresh-replay-v2-startup-guard`，重新提交条件式启动门禁，创建 Draft PR #1604：

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1604`
- base SHA：`6ef2bd518de82695bd8471ea3f045cd0ae78089c`
- 当前 HEAD：`dd14e0102fa5488531ab51b68c5013602e57867d`
- 变更 5 个文件，159 additions / 1 deletion。
- 新增 `rotation-replay-enabled=false` 默认关闭；启用后 `@PostConstruct` 校验活动 keyId、活动密钥存在、keyId 格式及全部 keyring 密钥 Base64/32 字节。
- Cipher 在 v2 未启用时拒绝 encrypt/decrypt。
- application.yml 补充环境变量和 Nacos/安全配置中心 map 配置说明。
- 增加配置校验测试；Cipher 测试明确启用 v2 并验证 disabled 时拒绝。
- PR #1604 Run #9732 / ID `48459238752` queued；Unit、Alert security smoke、PostgreSQL integration 三个 jobs 均 queued。当前 SHA 尚未执行任何测试，不能标记 PASS。
- PR 状态 OPEN / Draft / mergeable=true；本地 Maven 未执行。

验收注意：PR #1603 的旧 SHA 和 Run #9730 不能替代 PR #1604 当前 SHA 的验收。PR #1603 已关闭未合并，PR #1604 是本轮唯一有效审查入口。Controller 仍未接入 RotationStore/Cipher，Refresh 旧 GET→DEL 流程未改，移动端 P0 仍未完成。

### 2026-12-10：继续强化 PR #1604 密钥环全量校验，并确认 Controller 迁移边界

本轮再次刷新 PR #1604：OPEN / Draft / mergeable=true；最新 HEAD 为 `1ec70048778ab2c010d61c9dfb2e47b655770176`。在原 6 个配置校验测试基础上新增 3 项：
- 非法 keyId（含斜杠）启动失败；
- 活动密钥正确但历史密钥 Base64 损坏时启动失败；
- keyring 为空时启动失败。
当前 `MobileAuthPropertiesTest` 共 9 个 `@Test`。本轮只确认源码测试方法数量，未执行 Maven，不能声称测试通过。

本轮从 main 精确读取 `MobileRefreshTokenRotationStore.java`（blob `0a5f31e28c203807d77dd36353ba34e73924f7b7`）和 `MobileLoginController.java`，确认 Store 真实 API：
- `reserve(userId, tokenHash, idempotencyKey, owner, leaseMillis)`
- `commit(userId, oldTokenHash, idempotencyKey, reservation, newTokenHash, newTokenStoredValue, tokenTtlSeconds, deviceId, deviceValue, encryptedReplayResponse, replayTtlSeconds)`
- `release(userId, oldTokenHash, reservation, idempotencyKey)`
- `replay(userId, oldTokenHash, idempotencyKey)`
- key helpers `tokenKey(userId, tokenHash)`、`devicesKey(userId)`。

关键兼容性阻断已明确：main 上 Controller 仍以旧 key `auth:mobile:rt:<hash>` 存取 Refresh Token，旧设备索引为 `auth:mobile:devices:<userId>`；新 Store 使用 `auth:mobile:{<userId>}:rt:<hash>` 和 `auth:mobile:{<userId>}:devices`。旧 token value 才包含 userId/tenantId/deviceId/deviceName，Store 的 Reserve 必须先拿到 userId 才能定位新 key。不能直接把 Store 注入后对新 key Reserve，否则现有登录用户的旧凭证会被错误判无效；也不能在未定义原子迁移协议前做不安全 lazy migration。

因此后续实现顺序更新为：
1. 明确 legacy refresh 凭证定位/验证与新 schema 同 slot 的过渡读取协议；在迁移方案中定义旧 token 是否可安全迁移、双读/双写窗口、回滚边界及 checkpoint。
2. Login 新签发写新 schema（与设备索引原子提交）；在旧凭证迁移窗口内保持明确、可观测的 legacy reader，而不是混用两套 writer。
3. Refresh 对新 schema 执行 Replay→Reserve→重新认证/AuthVersion→签发→加密响应→Commit；任何 Reserve 后失败都按 reservation owner/fencing 释放。
4. Logout/Kick 以精确 token hash 做原子条件删除；Devices 同时支持受控迁移读，完成后移除 legacy path。
5. HTTP/Redis IT 覆盖真实旧数据、迁移中断、并发刷新、提交结果未知、响应丢失、logout/kick 与 refresh 竞争。

PR #1604 的最新 CI Run 未从当前 SHA 的 workflow-run 列表中取得可确认记录；不把旧 Run #9732 的 queued 误归属到新 SHA。当前 SHA `1ec70048778ab2c010d61c9dfb2e47b655770176` 测试状态记为 NOT_VERIFIED，等待关联 CI。


验收状态补充更正：当前 PR #1604 HEAD `1ec70048778ab2c010d61c9dfb2e47b655770176` 对应 Run #9733 / ID `48459639538`，状态 pending，Jobs API 当前为空数组，尚无 job/test 结果。此前 Run #9732 属于旧 SHA，不能继承。另刷新确认已合并 PR #1602 HEAD `e8beba001cd0a902429942391993769ecd6ec893` 的 Run #9721 / ID `48456025900` 已 completed/success，Unit tests、Alert adapter security smoke、PostgreSQL integration tests 三个 jobs 均成功，PostgreSQL job 的 Mobile Refresh Token rotation Redis IT step 29 成功。该 PASS 仅属于 #1602 SHA，不证明 #1604 或 Controller 端到端迁移。

### 2026-12-10：Replay 密钥配置边界继续加固（第三轮）

PR #1604 最新 HEAD：`1a7e3d7aa1a2b29fefed2d812b4e546a1adbd5b1`，OPEN / Draft / mergeable。新增 3 个启动配置测试：
- 历史密钥为空白时拒绝启动；
- keyId 超过 64 字符时拒绝启动；
- 活动 keyId 含非法字符时拒绝启动。

`MobileAuthPropertiesTest` 源码现有 12 个 `@Test` 方法；仅静态统计源码，未执行 Maven，不能视为测试 PASS。

当前 SHA 对应 Run #9734 / ID `48460056882`，状态 pending，Jobs API 当前返回 0 个 jobs（无 job 结果可报告）。前一 SHA 的 Run #9733 不继承至本 SHA。

实现边界再次确认：v2 开关保持默认关闭；Controller 尚未调用 RotationStore/Cipher；旧 Refresh key 无 user hash tag，新 Store key 使用 user hash tag，无法用跨 slot Lua 对旧 key 和新 key 做原子迁移。不得在协议、过渡窗口、迁移检查点和回滚策略未完成前启用新路径。

### 2026-12-10：Replay v2 密文解析与完整性测试加固（第四轮）

PR #1604 最新 HEAD：`cb0e932eb713e0dbf3954d1e888d14f76219570b`。在 `MobileRefreshReplayCipherTest` 新增 4 项测试：v2 密文缺少 keyId 分隔符、非法 Base64 载荷、短于 nonce + GCM tag 的载荷、密文有效载荷被篡改后 GCM 完整性校验失败。

Cipher 测试类当前 12 个 `@Test` 方法（源码静态计数，未执行 Maven）。篡改测试修改 payload 中间的有效 Base64 字符，避免只改变末尾 Base64 padding bits 而解码结果不变的伪测试。

当前 SHA 对应 Run #9736 / ID `48460439321`，状态 pending；Jobs API 暂无 jobs，未取得执行结果。之前 SHA 的 Run #9734/#9733 不继承到当前 SHA。PR 保持 OPEN / Draft。

本轮仍未接入 Controller；不代表 Refresh HTTP 全链路或旧 Redis schema 迁移已完成。继续保持 v2 默认关闭，等待迁移协议、Controller 接线、Redis/HTTP 集成验收。

### 2026-12-10：Replay v2 关闭态解密路径补测

PR #1604 最新提交：`4af00a68f436208f52bbfe7531e81d8d46c43f17`（分支 `fix/mobile-refresh-replay-v2-startup-guard`，OPEN / Draft）。

本轮在既有 `refusesToUseKeyringWhenReplayV2IsDisabled` 测试中补充第二条断言：v2 开关关闭时，Cipher 的 decrypt 同样必须抛出明确的未启用异常；之前仅覆盖 encrypt，关闭态解密分支缺少直接测试。

源码静态统计：`MobileAuthPropertiesTest` 12 个 `@Test`，`MobileRefreshReplayCipherTest` 现有测试方法数量以最新分支文件为准。未执行 Maven/JUnit。对精确 SHA `4af00a68f436208f52bbfe7531e81d8d46c43f17` 的 workflow-run 查询尚未返回可确认记录，验收状态 NOT_VERIFIED；不得沿用前一 SHA `cb0e932eb713e0dbf3954d1e888d14f76219570b` 的 Run #9736（pending），也不得把 Run #9735（cancelled）视作本 SHA 的结果。

PR #1604 仍保持 Draft。此项仅补配置关闭态行为测试，不改变 Controller、Redis schema 或客户端协议；v2 仍默认关闭，Controller 全链路仍未完成。

### 2026-12-10：最新分支 HEAD 与 CI 状态刷新（第五轮）

再次读取 PR #1604 远端后，发现分支在第四轮记录后又新增提交，当前真实 HEAD 已变为 `4af00a68f436208f52bbfe7531e81d8d46c43f17`（提交说明：关闭 v2 时同时拒绝 Cipher encrypt/decrypt）。本轮未覆盖或回退该提交；回读源码确认 disabled 测试仍为一个测试方法，当前 Cipher 测试类共 12 个 `@Test` 方法。

最新 SHA 对应 Run #9737 / ID `48460535233`，状态 pending，Jobs API 当前为空。Run #9736 / ID `48460439321` 已 completed/cancelled，不能作为测试结果；该 run 关联此前 SHA `cb0e932eb713e0dbf3954d1e888d14f76219570b`。PR #1604 仍 OPEN / Draft。此状态刷新优先于前一段对 #9736 pending 的记录。

### 2026-12-10：本轮跨模块验收复核与后续实施门禁

#### 移动端 Refresh Replay
- Backend main 当前可见最新提交：`6ef2bd518de82695bd8471ea3f045cd0ae78089c`；Controller 静态文件 blob：`0d073341477c88fad22ecb43ad30c40198c6ef22`。
- PR #1604 当前 HEAD：`4af00a68f436208f52bbfe7531e81d8d46c43f17`，OPEN / Draft / mergeable；Run #9737 / ID `48460535233` 为 pending，Jobs API 返回空数组。Maven 未运行，当前 SHA 验收 NOT_VERIFIED。
- Cipher 源码已有未知 keyId、AAD 变化、v1 迁移读取、密文篡改、短载荷、Base64 错误等测试；本轮不重复添加同类覆盖。关闭态 encrypt/decrypt 均有拒绝断言。
- 当前 PR 只负责密钥门禁，不是 Controller 集成。旧 key schema 无 hash tag，新 schema 使用 userId hash tag，旧凭证迁移仍需先解决身份定位和跨 slot 事务边界。

#### RBAC / Admin 依赖
- Backend #1556（Phase 0）仍 OPEN；本轮核对其已有评论：DDL 文件清单与关键 migration 已静态盘点，但目标 PostgreSQL 的 `flyway_schema_history` / checksum 仍 NOT_VERIFIED；真实 DB、Maven、API、E2E 均未执行。
- Backend #1464 与 Admin #386 是同一资源树契约的后端/前端配对任务。Admin #386 明确依赖 Backend #1464；Backend 已有统一资源树读取 GET 的既有能力，不能重复造读取 API。主要剩余差距包括 MenuPage 重复请求、分离的菜单/权限管理视图，以及角色授权写入多命令的一致性。
- Admin 当前无开放 PR；Ops 当前无开放 PR。Admin #386 仍为 OPEN，未开始前端绕过后端契约的实现。

#### 验收去重决策
- 不重复执行已存在且未受影响的 Cipher AAD/篡改/未知 keyId 单元覆盖。
- 当前 SHA 的 GitHub Actions pending 不代表测试通过；旧 SHA 的 CI 结果不得继承。
- Phase 0 只允许继续静态盘点和契约设计；未取得目标 DB schema history 前，不宣称 Flyway 现状完成。

### 2026-12-10 03:05 UTC：PR #1604 合并状态纠偏与主线回归复核

#### PR / CI 精确状态
- PR #1604 已由 GitHub 标记 CLOSED / merged=true，merged_at=`2026-12-10T03:05:21Z`；merge_commit_sha=`4af00a68f436208f52bbfe7531e81d8d46c43f17`。本轮没有执行合并操作。
- PR #1604 对应 Run #9737 / ID `48460535233`：pending，Jobs API 返回空数组。
- 合并后 main 最新提交为 `608899c194e80187daccdfd7dbf3546e803937c5`，提交信息 `fix(auth): conditional startup guard for refresh replay v2 (#1604)`。
- main push Run #9738 / ID `48461631244`：pending；combined status 暂无状态检查。不能把合并或源码存在视为 CI PASS。

#### 当前 main 的 Controller 复核
- `MobileLoginController.java` blob SHA：`0d073341477c88fad22ecb43ad30c40198c6ef22`。
- 仍然是 legacy Refresh 流程：Refresh 通过 `auth:mobile:rt:<tokenHash>` GET，随后 DEL，再 authenticateExternal/issue；未注入 `MobileRefreshTokenRotationStore` 或 `MobileRefreshReplayCipher`。
- Login 仍旧分步写 Refresh Token 与设备索引；Logout 仍先 GET 后 DEL 并 HDEL；Kick 仍从旧设备索引读取 token key 后 DEL/HDEL。
- 新 RotationStore 使用 `auth:mobile:{userId}:...` hash-tag schema，尚未接入 Controller。旧 token value 才携带 userId，不能直接对旧 key 进行新 Store Reserve；尚无安全迁移协议实现。
- 因此 PR #1604 只完成条件式 Replay v2 密钥启动门禁；Mobile Refresh 原子轮换 P0 仍 OPEN。不能启用 v2，也不能声称端到端已完成。

#### 撤权与 RBAC 当前差距
- Backend main `AdminServiceImpl.java` blob SHA：`29a64b6fa72987fd4ca611b3b08226b681b1476b`。
- `assignRoles` 与 `saveUserDataPermissions` 已在真实变更路径调用 `authVersionOutboxProducer.recordUserChanges`；源码已接线，运行未验收。
- `assignRolePermissions` 当前仍为 `roleService.assignPermissions` 后逐用户 `concatMap(sessionRevoker::revokeAll)`；尚未证明权限关系与可靠 authVersion Outbox 在同一事务，也未证明旧 JWT 经 Gateway 被拒绝。
- 现有 Outbox Repository/Worker 单层测试按验收历史复用；新增重点只放在真实 PostgreSQL 业务授权 + auth_version + Outbox 原子性，以及真实 Redis Worker 恢复 + Gateway 旧 JWT 拒绝，不重复已有 mock/单层状态机覆盖。

#### 验收边界
- PR #1604 Run #9737 和 main Run #9738 均 pending / 无 jobs。
- 本轮只做 GitHub 元数据与源码静态复核；Maven、PostgreSQL、Redis、Worker、Gateway、HTTP E2E 均未运行。


## 2026-12-10：main@608899c 的迁移实施门禁复核

本节覆盖本文较早基线，后续实现以本节的精确源码复核为准。

- Backend main：`608899c194e80187daccdfd7dbf3546e803937c5`。
- `MobileLoginController.java` blob：`0d073341477c88fad22ecb43ad30c40198c6ef22`。
- `MobileRefreshTokenRotationStore.java` blob：`0a5f31e28c203807d77dd36353ba34e73924f7b7`。
- Controller 仍以旧 key `auth:mobile:rt:<hash>` 和旧设备 Hash `auth:mobile:devices:<userId>` 工作；登录分步写 token/设备索引，刷新仍 GET→DEL→重新认证→签发，注销与踢设备仍分步删除。
- 新 Store 使用 `auth:mobile:{<userId>}:...` hash-tag schema；旧 token value 含 userId，但旧 token key 与新 key 不保证同 slot。新 Store Reserve 需要 userId，不能直接对旧 key 执行。
- **禁止在线懒迁移和双 writer**：旧 key 读取后、写入新 key 前可能已被旧请求消费或撤销；跨 slot 的新旧 token/设备索引不能由一个 Lua 脚本提供原子事务。NX 写入与 compare-delete 不能单独消除这个跨 slot 时序窗口。
- 可接受的迁移候选是维护窗口冻结所有旧 refresh writer、排空在途请求、分批迁移并逐项核验，再启用新 writer；若无法证明旧 writer 已收敛、凭证状态可信，则 fail-closed 并要求用户重新登录，不得复活凭证。维护窗口、强制重新登录的产品影响和回滚截止点仍需产品/运维决策。
- 在 Controller 接线前，必须统一 Login、Refresh、Logout、Devices、Kick 的新 schema 与原子语义；不能只切换 Refresh。移动端 idempotencyKey 生成/复用契约也需先完成客户端调用链定位。
- CI：main Run #9738 / ID `48461631244`，状态 pending，Jobs API 空数组；PR #1604 Run #9737 / ID `48460535233` 仍 pending，三个 Job queued。旧 Run #9732 对应不同 SHA，不可继承。
- 本轮未运行 Maven/JUnit、真实 Redis Cluster、HTTP/E2E；均 NOT_RUN。本文是静态源码审计与实施门禁，不代表 Controller 迁移完成或验收 PASS。

### 下一实现批次的停止条件

1. 先确认所有 legacy refresh writer、客户端真实 refresh 调用方和设备索引消费者。
2. 决定维护窗口迁移还是强制重新登录；没有明确决策前，不增加会自动迁移旧凭证的代码。
3. 完成全入口 schema 迁移设计、幂等键客户端兼容、密钥配置与部署/回滚顺序。
4. 由真实 Redis Cluster 故障注入证明迁移/提交中断恢复，再接入 Controller。


## 2026-12-10：移动端客户端调用方静态定位补充

检查 `jake1012wj/uniapp-master` main：
- `src/common/http.interceptor.ts` blob `8a3e35606076ccdcb0b67edeb0d27fda53631305`：Bearer token 是空字符串演示常量；401 refresh 代码仍为注释示例，没有真实 refresh 请求。
- `src/common/request.ts` blob `3bf69b95e655061938c968f29c91961b27d134e6`：仅为通用 uni.request 封装及请求跟踪/取消，没有 Refresh Token 持久化、刷新 single-flight、幂等键生成/复用或响应丢失恢复。
- 本轮没有找到真实移动端 refresh API 调用方。当前仓库证据不足以将它视为已接入的协议消费者。

因此不能贸然把服务端 idempotencyKey 改为必填并宣称客户端兼容。正式客户端接入前，必须设计安全 Token 存储、single-flight 刷新、同一次逻辑刷新重试复用同一个幂等键、超时/响应丢失恢复及登出清理；不得记录明文 Refresh Token。

本轮只做静态源码定位，未运行 uni-app build、模拟器或真机测试，也未修改客户端代码。