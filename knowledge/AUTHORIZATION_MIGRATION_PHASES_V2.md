# OneVue 统一授权迁移路线图 V2（评审草案）

- 文档状态：DRAFT / REVIEW_REQUIRED
- 版本：AUTHZ-MIGRATION-V2-DRAFT
- 关联总控：onevue-webflux #1555
- 说明：本文件是新方案候选，不覆盖 knowledge/authorization-rbac-to-abac-migration-plan.md。评审批准前，旧计划仍是唯一执行基线。

## 1. 迁移目标调整

旧表述：RBAC → ABAC，ABAC 成为最终授权决策模型。

候选新表述：**从分散的 RBAC/权限码/数据范围逻辑，渐进迁移到统一策略决策架构；RBAC 作为授权来源之一，Permission-Based PBAC 负责权限目录与授予，ABAC 负责上下文约束，Policy-Based PBAC 负责策略治理与统一决策。**

不以删除 RBAC 为目标；角色管理长期保留。旧权限表和范围字段只有在全部消费者迁移、对账、观察期和回滚门禁完成后，才另行评审是否收敛。

## 2. 阶段总览

| 阶段 | 优先级 | 核心交付 | 是否改变生产决策 |
| --- | --- | --- | --- |
| Phase 0 | P0 | 现状、调用链、表/Flyway、属性来源、威胁模型、语义矩阵 | 否 |
| Phase 1 | P0 | Resource/Action/Permission Catalog 与权限契约 | 否 |
| Phase 2 | P0 | Grant 模型与 RBAC Adapter | 否 |
| Phase 3 | P0 | ABAC 属性治理、Policy AST、纯 PDP | 否 |
| Phase 4 | P0 | Policy Binding、PAP、版本、测试、审批、发布 | 否 |
| Phase 5 | P0 | Shadow Decision、差异对账与独立安全评审 | 否 |
| Phase 6 | P1 | 功能授权 PEP 分域灰度 | 是，逐资源域审批 |
| Phase 7 | P1 | 行级数据授权与查询谓词 | 是，逐领域审批 |
| Phase 8 | P2 | 字段级、环境、行为、obligations | 是，逐能力审批 |
| Phase 9 | P2 | 全域覆盖、撤权治理、旧结构收敛评审 | 是，需独立审批 |

## 3. Phase 0 — 现状与安全基线

复用现有盘点，不重复做已完成工作。补齐：
- 全量 Controller/Service/Repository 授权检查点；
- 所有角色/用户/租户权限写入入口和实际消费链；
- GLOBAL/TENANT 角色与用户租户成员关系；
- dataScope、bizScope、fieldPermissions、user_data_scope、MenuDataPolicy 的决策表；
- JWT authVersion、BFF session revoke、Outbox、Redis 投影与 File delegated Token；
- 全部导出/下载/批量/统计/后台任务和异步消费；
- 实际数据库 flyway_schema_history 与迁移文件校验；
- 试点候选的敏感度、复杂度、回滚性和测试可重复性。

退出：证据绑定精确 SHA；未知项 NOT_VERIFIED；无生产行为变化；架构/安全评审通过。

## 4. Phase 1 — 权限资源目录

建立稳定 resource/action/permission key 契约；复用现有菜单、按钮和权限码目录，避免重复 API。区分 UI 菜单资源与真实业务资源；菜单隐藏不是安全授权。为每个权限定义资源所有者、风险级别、适用租户范围和可执行入口。

退出：现有权限码映射覆盖率有报告；重复/冲突 key 已处理；目录不直接承担策略决策。

## 5. Phase 2 — Grant 与 RBAC 兼容

定义 Grant 主体类型、资源范围、有效期、原因、审批、revision 和撤销语义。先实现旧角色权限到 Grant 的只读适配，不改变写入源。评估 USER/GROUP/TENANT/SERVICE/DELEGATION 主体的启用顺序。

退出：RBAC 与 Grant 映射可重放；多角色语义和空值语义有参数化测试；没有权限扩大或无解释收窄。

## 6. Phase 3 — ABAC 属性与纯 PDP

建立属性字典、可信来源矩阵、类型系统、受限 DSL/AST、组合算法和确定性 PDP。禁止任意 Java/SpEL/脚本/SQL。属性缺失或解析异常为 INDETERMINATE，PEP 必须 fail-closed。纯 PDP 不接生产请求链。

退出：非法/伪造属性不放行；租户硬边界独立于普通策略；单测覆盖冲突、缺失、过期、类型混淆和资源耗尽。

## 7. Phase 4 — Policy 管理与发布

建立 PAP：策略编辑、校验、模拟、测试用例、审批、不可变版本、发布、回滚。运行时仅读取已发布快照。策略和 Grant 变更具备 revision、审计和 Outbox 事件；生产策略不允许 AI 自动发布。

退出：发布竞态、回滚、并发修改、缓存失效和审计链路通过独立审查。

## 8. Phase 5 — Shadow Decision

同一请求并行计算旧授权与新 PDP 决策，但新结果不影响真实响应。按租户、角色、资源、动作、数据范围、字段范围分类差异。重点核对：
- dataScope 最宽范围优先级；
- bizScope/fieldPermissions 空值代表不限制；
- user_data_scope 多维 AND；
- MenuDataPolicy 额外 AND；
- GLOBAL/TENANT 身份与租户边界；
- authVersion/session revoke/委托 Token；
- 列表/count/详情/导出/批量/后台任务一致性。

退出：代表性组合覆盖；差异均解释；安全扩大为零；独立模型/人员审查通过。Shadow 日志不得泄露敏感属性。

## 9. Phase 6 — 功能授权 PEP 灰度

选择低风险、覆盖面明确的真实资源域。Controller 注解/权限码通过兼容 PEP 进入统一授权门面；Service 命令必须重复验证关键资源操作，避免仅 Controller 保护。未迁移资源继续旧路径。按租户/资源域灰度，支持快速回滚。

退出：直达 API、伪造 UI、跨租户、撤权、并发、缓存陈旧和故障 fail-closed 测试通过。

## 10. Phase 7 — 行级数据授权

选择一个有完整查询闭环的真实领域；服务端将 DataScopePlan 编译成白名单谓词和绑定参数。统一覆盖 list/count/detail/update/delete/statistics/export/download/batch/background。租户谓词为硬约束，不允许策略覆盖。

退出：真实 PostgreSQL 多租户/多组织测试通过；分页 count 与列表一致；详情、导出和写入无旁路；不存在前端过滤替代后端授权。

## 11. Phase 8 — 字段、环境与行为授权

按领域逐步引入字段读写、脱敏、MFA step-up、设备/网络/时间、审批状态、临时授权、obligations。每项均需定义可信来源、失败语义、缓存 TTL、审计和回滚策略。

## 12. Phase 9 — 全域治理与旧结构收敛

完成所有业务域 PEP 覆盖、Grant/Policy 对账、撤权传播、性能压测、灾备恢复和观察期。旧 API/表/字段弃用必须单独审批，禁止修改历史 Flyway。RBAC 角色生命周期保留；是否删除历史权限映射表另开决策。

## 13. 横切强制门禁

- WebFlux 全响应式；不使用 ThreadLocal；不阻塞 R2DBC/Redis。
- 租户身份和资源租户边界为硬约束。
- 默认拒绝、DENY 优先、INDETERMINATE fail-closed。
- 策略 AST 白名单化；禁止任意脚本和 SQL。
- Grant/Policy/Subject revision 与事务 Outbox、缓存 CAS 和恢复方案一致。
- JWT、BFF session、File delegated Token 各自执行独立安全契约。
- 生产灰度前具备观测、开关、回滚、数据对账和独立审查。
- E2E 使用独立 BrowserContext，不刷新或注销用户当前浏览器。
- 本地可信 Runner 证据绑定精确 40 位 SHA；未执行 NOT_RUN，证据不足 NOT_VERIFIED；Hosted CI 不等于 PASS。
- 同一公共 suite 按 feature_key + suite_key 去重，避免重复验收。

## 14. 当前状态与批准边界

- 本草案：DRAFT / REVIEW_REQUIRED。
- 旧计划：继续有效，未被覆盖。
- 运行时代码：未修改。
- 数据库/Flyway：未修改。
- 生产授权决策：未修改。
- 测试：本轮未执行，NOT_RUN。
- 下一步：架构、安全、业务评审；形成书面决策后再更新 #1555 正式计划。
