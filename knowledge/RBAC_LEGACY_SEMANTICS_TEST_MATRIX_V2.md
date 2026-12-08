# RBAC 历史语义与统一授权兼容测试矩阵 V2

- 状态：DRAFT / REVIEW_REQUIRED
- 关联：Backend #1555、#1556、#1557、#1558、#1559
- 目标：为 Permission-Based Grant、ABAC 和 Policy PDP 建立旧行为兼容基线。
- 范围：测试设计与可重放数据契约；不是已经执行的测试结果。

## 1. 基线与证据状态

已有源码审计记录确认下列行为，但相关审计曾以 Backend main `3af2824802e463019daa0d32779a6b497f6859a9` 为基线。实施前必须刷新当前 main SHA、重新定位代码行并绑定证据；旧 SHA 不可冒充当前代码基线。

| 证据项 | 已知观察 | 当前证据状态 |
| --- | --- | --- |
| dataScope 多角色优先级 | ALL > COMPANY > DEPT > CUSTOM > SELF | 已有源码审计，待刷新定位 |
| CUSTOM 机构集合 | 多角色机构集合组合规则需进一步确认 | NOT_VERIFIED |
| bizScope | 角色公司范围并集；任一空/空白值会变成 unrestricted | 已有源码审计，待刷新定位 |
| fieldPermissions | 字段 token 并集；任一空值会变成通配 unrestricted | 已有源码审计，待刷新定位 |
| user_data_scope | OFFICE、COMPANY、USER、ROLE 四维 AND；未配置维度不限制该维 | 已有源码审计，待刷新定位 |
| MenuDataPolicy | 仅在资源绑定与执行开关满足时追加 AND 谓词 | 已有调用链审计，需按资源域刷新覆盖面 |
| 租户边界 | 必须先于普通授权组合且不可被普通策略扩大 | 目标安全约束；逐入口覆盖待验 |
| platformAdmin | 必须基于服务端可信身份/能力 | 全域 bypass 清单 NOT_VERIFIED |

## 2. 语义组合总表

| 维度 | 当前已知组合 | 兼容 Adapter 要求 | 新策略目标 |
| --- | --- | --- | --- |
| 身份有效性 | JWT/会话/用户状态分散校验 | 逐服务复现当前可观察行为并标记缺口 | 无效主体 DENY |
| 租户 | 多服务过滤器处理存在差异 | 记录缺失、0、非法、切租户的实际结果 | Tenant Guard 硬约束，异常 fail-closed |
| dataScope | 多角色按最宽范围优先级 | 不改变既有优先级；CUSTOM 集合先证实 | 输出受限 DataScopePlan |
| bizScope | 多角色公司范围并集，空值可无限制 | 明确 null、空串、空白、空集合、缺记录分别测试 | 空值语义显式版本化，不隐式放宽 |
| fieldPermissions | token 并集，空值可通配 | 明确 null、空串、空白、空集合差异 | 字段级 obligation 明确 read/write/mask |
| user_data_scope | 四维 AND，未配置维不限制 | 同维集合与跨维 AND 分开测试 | 形成结构化谓词 |
| MenuDataPolicy | 满足开关/绑定时追加 AND | 仅对真实接入资源域生效 | 与基础权限、租户谓词组合 |
| 多角色 | 各维度算法不同 | 不允许用统一 OR 或 AND 代替 | 每种策略显式声明组合算子 |
| 撤权 | 部分入口未 bump/revoke | 建立事件到旧 Token/session 的影响矩阵 | 授权版本与撤权传播可审计 |

## 3. 参数化测试维度

### 3.1 角色集合

- 单角色、多角色、角色顺序随机排列、重复角色。
- 已禁用角色、软删除角色、已过期角色、角色权限已撤销。
- GLOBAL 角色、TENANT 角色、混合角色。
- 用户与目标租户成员关系有效、停用、退出、缺失。
- 角色变更并发、重复提交、部分失败与事务回滚。

### 3.2 空值与集合边界

对每个范围字段分别覆盖：
- 数据库 NULL；
- 空字符串 `""`；
- 纯空白字符串；
- 空 JSON/空数组（若字段类型允许）；
- 无关联记录；
- 单个合法值；
- 多个合法值；
- 非法编码、重复值、未知值。

不得假设以上值语义相同。bizScope 与 fieldPermissions 的“任一空值导致 unrestricted”需分别建立独立用例，不可抽象成通用规则。

### 3.3 dataScope

- 五级优先级两两组合与多角色排列；
- ALL 与任何其他范围组合；
- COMPANY/DEPT/CUSTOM/SELF 的组合；
- CUSTOM 多角色机构集合交叠、包含、互斥、重复；
- 当前用户所属机构变化、机构停用；
- Tenant predicate 与 dataScope 同时存在时，租户谓词始终不可被扩大。

### 3.4 user_data_scope

- OFFICE、COMPANY、USER、ROLE 四维全部未配置；
- 每一维单独配置；
- 两维、三维、四维组合；
- 每维一个值、多个值、空集合、无记录；
- 同维 OR/集合包含与跨维 AND 分别验证；
- 用户级范围收紧后，列表、count、详情、导出和批量操作一致收紧。

### 3.5 fieldPermissions 与 MenuDataPolicy

- 字段 token 并集、冲突、通配符、未知字段；
- READ/WRITE/EXPORT 的差异；
- 脱敏与完全禁止访问的差异；
- MenuDataPolicy 未配置、关闭、开启但无资源绑定、绑定成功、执行计划失败；
- 列表与 count、详情、导出、下载、批量、后台任务的执行一致性。

## 4. 组合算法的强制断言

1. Tenant Guard 是不可覆盖的硬谓词。
2. 必要 Permission Grant 缺失时，不因 ABAC allow 而放行。
3. 显式 DENY 优先于 allow。
4. PDP/PIP 属性缺失、解析失败、超时或版本不一致返回 INDETERMINATE，PEP fail-closed。
5. dataScope、bizScope、fieldPermissions、user_data_scope、MenuDataPolicy 不得共用一个默认组合算子。
6. 旧 unrestricted 空值行为只能由带版本的 Legacy Adapter 精确复现；新策略必须显式声明 unrestricted 授权来源、范围、审批与有效期。
7. 列表/分页 count/详情/更新/删除/统计/导出/下载/批量/异步任务不得只在 UI 层过滤。
8. 资源属性由服务端解析；客户端传入的 tenant、owner、role、org、MFA 等字段不能成为可信事实。

## 5. Shadow Decision 差异分类

每条请求保存旧决策与新决策的安全摘要：
- LEGACY_ALLOW / NEW_DENY：可能造成兼容性收紧，需解释业务影响。
- LEGACY_DENY / NEW_ALLOW：安全扩大，默认阻断灰度，必须逐项安全审查。
- 同为 ALLOW 但数据范围不同：按行集/字段集比较，不能仅比较布尔值。
- 同为 DENY 但原因不同：记录 reason code，检查策略覆盖或属性缺失。
- 任一侧 INDETERMINATE：不可当作一致通过。
- 不记录令牌、敏感属性明文或真实用户数据；使用合成 fixture。

## 6. 可重放 Fixture 契约

建议 JSON fixture 只包含合成主体与资源：

```json
{
  "caseId": "AUTHZ-LEGACY-0001",
  "subject": {
    "type": "USER",
    "id": "user-fixture-01",
    "tenantId": "tenant-a",
    "roleIds": ["role-a", "role-b"]
  },
  "resource": {
    "type": "USER",
    "id": "resource-fixture-01",
    "tenantId": "tenant-a",
    "ownerId": "user-fixture-02"
  },
  "action": "READ",
  "legacyInputs": {
    "dataScopes": ["DEPT", "CUSTOM"],
    "bizScopes": ["COMPANY-A", " "],
    "fieldPermissions": ["name", null],
    "userDataScope": {
      "office": ["office-a"],
      "company": ["company-a"],
      "user": [],
      "role": ["role-a"]
    }
  },
  "expected": {
    "legacy": "REQUIRES_SOURCE_REPLAY",
    "shadow": "NOT_RUN"
  }
}
```

Fixture 中的 expected 在真实实现回放前必须保持 `REQUIRES_SOURCE_REPLAY`，不得由设计者凭直觉填写 PASS/ALLOW。每个 fixture 绑定代码 SHA、测试名、执行命令、退出码和产物路径。

## 7. 验收矩阵

| 验收项 | 必须证据 | 当前状态 |
| --- | --- | --- |
| 语义源码定位 | 当前 main SHA、路径、行号/符号 | NOT_VERIFIED |
| 参数化用例实现 | 测试类/测试名/fixture | NOT_RUN |
| 本地执行 | 命令、退出码、通过/失败数量 | NOT_RUN |
| PostgreSQL 集成 | schema、迁移版本、租户数据集 | NOT_RUN |
| 端到端入口覆盖 | API/Service/SQL/导出/任务入口清单 | NOT_VERIFIED |
| Shadow 差异报告 | 合成 fixture、旧新决策、数据集差异 | NOT_RUN |
| 安全扩大检查 | 所有 LEGACY_DENY → NEW_ALLOW 的解释与批准 | NOT_RUN |

## 8. 禁止事项

- 不把当前宽松语义直接当作新架构的长期默认策略。
- 不未经业务确认直接把历史空值全部改为 DENY。
- 不用单一角色组合逻辑覆盖所有数据范围维度。
- 不以菜单隐藏或前端按钮显隐替代 PEP。
- 不把静态文档审查或 Hosted CI 结果标记为本地 PASS。
- 本文档本身不改变任何生产授权行为。
