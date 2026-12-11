# BFF Generation Fencing 评审问题答复与验收门禁

> 状态：DESIGN_REVIEW_ADDENDUM / NOT_APPROVED。本文补充 PR #56 的评审问题，不代表实现批准，不授权修改认证运行时代码。

## 1. 撤销线性化点与对外成功语义

候选协议必须把“用户 generation 的条件递增成功”定义为全量撤销的线性化点，而不是后台逐条删除 Session 或索引清理完成时。

但只有在所有授予认证能力的读、刷新、续期和内部 JWT 更新入口都同步校验当前 generation 后，generation 推进才可视为旧代会话立即失效。若任何入口仍只按 sessionId 读取并信任记录，则不能提前返回“撤销完成”。

建议区分两个状态：
- REVOKE_FENCED：generation 已原子推进；旧代会话必须在所有认证能力入口 fail-closed；后台清理可继续。
- REVOKE_CLEANED：旧代 Session key 与索引清理完成。

API 是否可在 REVOKE_FENCED 返回成功，必须由完整读路径审计和并发测试证明；否则保持处理中/失败语义，不得虚报全量撤销成功。

## 2. sessionId-only 与 Redis Cluster 键布局

在没有读取并列出全部 Cookie/sessionId 读取调用链前，不选定键布局。实现评审必须给出：
- sessionId 如何映射到 userId；
- session record、user generation、索引和映射各自的 Redis key；
- 同一个 Lua/CAS 原子操作访问的全部 KEYS；
- Redis Cluster hash tag 如何保证同一用户相关 KEYS 同 slot；
- 映射过期、丢失、写入部分失败时如何恢复且不放行旧代会话。

不得用“再查一次 userId”代替原子性证明。若请求只有 sessionId，任何跨 slot 的二阶段读取都必须证明不存在撤销竞态；否则方案不成立。

## 3. Generation 权威源与 Redis 回档

Redis-only 权威方案只有在能证明持久化、复制、备份恢复和灾难回档都不会让 generation 回退时才可保留。若无法证明，应排除该方案，或要求从独立持久化权威源恢复 generation 后再开放会话读取/写入。

Redis key 缺失、损坏、数据集回档、恢复期间不得将 generation 默认为 0 或首次登录值。系统必须保持 fail-closed，直到完成可信恢复。

## 4. Outbox 事件的单调目标值

撤权事件应包含可比较的目标版本（例如目标 BFF generation；JWT authVersion 继续独立），而非依赖消费次数推断状态。

消费规则：
- incoming generation 小于当前值：作为过期事件幂等 ACK，不回退状态；
- incoming generation 等于当前值：幂等重放，继续/恢复清理但不重复推进；
- incoming generation 大于当前值：原子推进到目标值，再执行旧代清理；
- 当前状态无法读取或损坏：失败并保留事件，不得初始化为低值。

需要暴露 REVOKE_FENCED、清理中、重试次数、最后错误类别、REVOKE_CLEANED 等可观测状态，并为租约过期/旧 Worker fencing 定义 ACK 规则。

## 5. 认证能力入口清单

实现前必须从源码调用链盘点所有可能授予认证能力的路径，至少检查：
- Cookie/sessionId 解析与 session store find/get；
- WebFilter/Gateway 身份恢复；
- refresh token 与 access token 续期；
- Pending→Full、MFA 升级、认证等级更新；
- withInternalJwt、withAuthLevel 等会话更新；
- remember-me、设备恢复或其他重新签发凭据路径。

仅用于审计展示、运维诊断且不会返回可用凭据/认证上下文的 metadata 查询可单独分类；必须有调用方和数据流证据，不能仅按方法名判断。

## 6. 必须提交的验收证据

任何实现 PR 必须附：
1. exact 40-char commit SHA、分支、基线 SHA、Ahead/Behind；
2. sessionId-only 完整调用链与每个认证能力入口清单；
3. Redis standalone 与生产同等 Cluster 拓扑测试结果；
4. barrier-controlled create/revoke、refresh/revoke、Pending→Full/revoke 并发结果；
5. Redis key 缺失/回档/索引丢失/部分写失败的 fail-closed 结果；
6. Outbox 重复、乱序、过期事件、Worker 租约过期和响应丢失测试；
7. 多实例、多租户 E2E 结果；
8. 回滚演练证明旧版本不会重新接受旧 generation；
9. 所有命令、退出码、测试数、失败详情及日志路径。

## 7. 当前门禁

- 本补充只回答评审问题并细化验收，不选择最终实现方案。
- 不修改 AuthSession、AuthSessionStore、RedisAuthSessionStore、登录/刷新路径或 Outbox Worker。
- 不启用任何 generation feature flag。
- 待调用链、键布局、权威源和故障恢复协议有证据后，再提交实施设计供用户批准。
