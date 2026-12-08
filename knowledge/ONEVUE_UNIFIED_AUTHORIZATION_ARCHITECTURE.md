# OneVue 统一授权架构评审草案

- 文档状态：DRAFT / REVIEW_REQUIRED
- 架构方向：RBAC + Permission-Based PBAC + ABAC + Policy-Based 决策
- 关联总控：onevue-webflux #1555
- 关联设计：AUTHORIZATION_MODEL_COMPARISON.md
- 限制：仅为设计评审材料，不代表代码、数据库或运行时行为已改变。

## 1. 目标

建立统一、可审计、可解释、可渐进迁移的授权平台：权限目录回答“允许请求什么操作”，Grant 回答“授权授予给谁”，ABAC 回答“在当前上下文是否满足条件”，Policy Engine 负责统一决策，PEP 确保每个实际执行入口落实决策。

## 2. 逻辑架构

```text
管理面
  PAP（权限目录 / Grant 管理 / 属性字典 / 策略编辑 / 测试 / 审批 / 发布 / 回滚）
       |
       v
  Policy & Grant Store ---- Version / Audit / Outbox
       |
运行面 v
  PEP（Gateway / Controller / Service / Repository / Export / Job）
       |
  Authorization Facade
       |
  PDP（身份校验 -> Tenant Guard -> Permission Grant -> Policy/ABAC -> Data Scope）
       |                 |
       |                 +--> PIP（可信属性解析）
       +--> Policy Provider / Grant Provider
       |
  Decision + Obligations + Audit
```

该图为逻辑职责，不预设最终 Maven 模块。模块归属必须先完成依赖图和响应式边界评估。

## 3. 决策输入与输出

### AuthorizationRequest

- subject：主体类型、主体 ID、tenant/member 身份、角色、组、服务身份。
- resource：资源类型、资源 ID、所属租户、owner、组织、状态、数据分类。
- action：受控动作枚举，如 READ、CREATE、UPDATE、DELETE、APPROVE、EXPORT、DOWNLOAD、ASSIGN。
- environment：服务端时间、认证强度、设备/网络信任、请求来源、requestId、traceId。
- context：业务域提供的最小必要上下文；必须声明可信来源和类型。

### Decision

不能只返回 boolean。至少包含：
- effect：ALLOW / DENY / INDETERMINATE；
- reasonCode：稳定原因码；
- matchedGrants / matchedPolicies；
- policyRevision / grantRevision；
- obligations：字段脱敏、行级谓词引用、MFA step-up、审批要求等；
- evaluationStatus 与属性解析状态；
- auditCorrelationId。

敏感属性值不应无差别写入审计日志；记录来源、版本和必要摘要即可。

## 4. 统一决策顺序

1. **身份与主体有效性**：确认用户/服务身份、会话、租户成员关系有效。
2. **Tenant Guard**：验证请求租户与资源租户一致；平台跨租户操作必须显式授权并审计。
3. **Permission Grant**：匹配资源/动作所需权限，计算角色、用户、组、租户、临时委托和服务身份的有效授予。
4. **Policy / ABAC**：应用主体、资源、环境及业务属性约束；显式 DENY 优先。
5. **Data Scope**：生成行级谓词、字段读写/脱敏等 obligations。
6. **PEP 执行**：在真实 API、Service、SQL、导出、下载、后台任务处落实。
7. **Audit**：记录决策、策略/Grant 版本、执行结果和 trace 关联。

这是推荐顺序，最终组合算法需要在 Phase 1 固化并通过安全测试。权限 Grant 不得绕过租户硬约束；ABAC ALLOW 不得凭空授予未授权权限。

## 5. 决策组合与失败语义

- 身份无效、租户硬边界不满足：DENY。
- 缺少必要 Permission Grant：DENY。
- 明确 DENY 策略：DENY。
- 属性缺失、属性来源不可信、PIP 超时、PDP 不可用、策略损坏或版本不可判定：INDETERMINATE，PEP fail-closed。
- 所有必需条件满足且无拒绝：ALLOW。
- 普通角色权限、策略允许不能覆盖租户隔离、资源归属等硬约束。
- 旧系统宽松空值语义仅由兼容 Adapter 在影子期复现；不能将其直接复制为新策略的默认语义。

## 6. Permission Catalog 与 Grant 模型

权限目录建议稳定表达：
- resource_key：稳定资源标识；
- action_key：受控动作；
- permission_key：兼容现有 system:user:list 等权限码；
- risk_level / description / owner；
- tenant_scope 与适用主体类型。

Grant 至少支持：
- ROLE、USER、GROUP、TENANT、SERVICE、DELEGATION；
- permission_key、scope/resource selector；
- 有效起止时间、状态、原因、审批人、创建人；
- revision、撤销信息和审计关联。

首期可只实现 ROLE Grant Adapter，用户/组/服务/临时授权先完成契约和数据模型评审，避免一次性扩张运行面。

## 7. ABAC 属性治理

每个属性定义必须登记：
- key、类型、适用 Subject/Resource/Environment；
- 数据来源、可信等级、解析器；
- tenant boundary；
- 是否可缺失、过期时间、缓存策略；
- 可用运算符、敏感级别、审计规则。

客户端输入只能作为非可信业务参数，不能覆盖认证主体和服务端资源属性。所有属性解析必须响应式，遵循 Reactor Context，不使用 ThreadLocal、不阻塞 R2DBC/Redis。

## 8. 数据范围与字段权限

- 统一返回受限的 DataScopePlan，而非任意 SQL。
- 每个领域通过白名单列、白名单操作符、参数绑定把计划编译成查询条件。
- 租户谓词始终独立、不可被业务策略删除。
- 列表、count、详情、更新、删除、统计、导出、下载、批量和后台任务必须使用同一授权语义。
- 字段级读/写/脱敏需在服务端投影或序列化边界执行，不能依赖前端隐藏。
- 对现有 dataScope、bizScope、fieldPermissions、user_data_scope 和 MenuDataPolicy 建立兼容决策表，覆盖空值、多角色、并集/交集及优先级。

## 9. 缓存、版本和撤权

- 策略、Grant、主体授权版本均需有明确 revision。
- 授权变更与 DB revision bump、Outbox 事件必须在同一数据库事务。
- Redis 是可重建投影，按单调版本/CAS 更新，禁止旧事件覆盖新版本。
- 缓存 miss 必须有受控 DB 回源或 fail-closed 行为，不可把缺失版本视为有效。
- JWT authVersion、BFF session revoke、File delegated Token 是不同安全域，不能以一个机制替代另一个。
- File delegated Token 应按已验证 audience、purpose allowlist、scope、资源绑定、短 TTL 和一次性 jti 规则单独验证；不能作为普通 JWT 缺少 authVersion 的通用例外。
- 用户全局 authVersion 与租户维度授权变更粒度需单独评审，明确租户内撤权与跨租户会话影响。

## 10. 管理面与运行面隔离

管理面提供权限目录、Grant 管理、属性字典、策略编辑/校验、测试用例、模拟决策、审批、版本发布、回滚和审计检索。运行面只读取已发布、已校验的不可变策略快照；不允许管理端直接修改运行时内存对象。

AI 可以生成策略草稿、测试用例和差异分析，但发布必须经过静态校验、测试、审批和审计。

## 11. 观测与审计

统一记录：request/trace、主体类型与 ID、租户、资源/动作、匹配 Grant、策略 ID/revision、决策/原因码、obligations 执行状态、耗时、异常类别。避免记录完整令牌、密码、敏感属性明文和不必要个人信息。

指标建议包括决策量、DENY/INDETERMINATE 比率、PDP/PIP 延迟、缓存命中、版本落后、撤权传播延迟、策略编译失败、PEP 覆盖率和跨租户拒绝数。

## 12. 评审退出条件

- 模型语义、组合算法、租户硬边界获得架构与安全评审通过。
- 现有权限码、角色、多角色范围、空值和用户级范围有决策表。
- 模块依赖无循环、全响应式，不丢失 Reactor Context。
- Grant/Policy revision、事务 Outbox、缓存恢复和撤权语义确定。
- File delegated Token 与普通 JWT 的边界明确。
- 真实数据入口 PEP 覆盖策略和首个试点候选有证据。
- 未通过前不接入生产运行时，不新增授权 Flyway，不改变现有访问行为。
