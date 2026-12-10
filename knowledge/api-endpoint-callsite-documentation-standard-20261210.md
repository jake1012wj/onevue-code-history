# API 调用位置注释规范（2026-12-10）

## 新增强制规则

从本规则生效起，OneVue 每个对外 API Endpoint 方法，必须在方法上方的 JavaDoc 注释或 Swagger/OpenAPI @Operation 注解中，明确写明真实调用位置。仅描述接口用途、参数和响应，不满足本规则。

本规则覆盖所有独立运行服务的 Controller / Handler / Router 对外接口，包括 Gateway、Auth、System、File、BPM、AI Chat、AI Dev、AI Studio 及后续新增服务。共享库没有独立 HTTP Endpoint，不得为了满足覆盖率虚构接口。

## 必须写清楚的调用方类别

1. **前端页面调用**：前端 API 文件路径、导出函数、实际调用的页面/组件（尽量写出函数或事件处理器）。
2. **后端内部调用**：调用方服务/类、方法、触发条件；若 Controller 由内部服务调用，也要说明实际客户端或适配层。
3. **定时任务**：Job/Scheduler 类和执行方法、调度触发场景。
4. **消息驱动**：Listener/Consumer 类和消费方法、Topic/Queue/Event。
5. **第三方或外部系统**：系统名称/集成方、回调或调用场景；无法枚举具体部署方时，明确写“外部系统调用”，并说明协议/授权主体，不得虚构内部调用方。
6. **多调用方**：全部列出，不得只写一个代表性调用方。

## 注释位置与格式

### JavaDoc（推荐）

注释放在 Endpoint 方法声明正上方，与方法保持紧邻。示例：

/**
 * 查询当前用户的会话列表。
 *
 * <p>调用位置：</p>
 * <ul>
 *   <li>前端：src/api/auth/session.ts#getSessions；页面：src/pages/security/SessionsPage.tsx#loadSessions。</li>
 * </ul>
 */
@GetMapping("/sessions")
public Mono<SessionList> getSessions() { ... }

以上仅为格式示例，路径不是项目真实调用关系，不得照抄到实际接口。

### Swagger 注解

若项目以 @Operation 为主，可在 description 中增加“调用位置”段落，确保 Swagger UI 和 OpenAPI JSON 均能展示：

@Operation(
    summary = "查询当前用户的会话列表",
    description = "调用位置：前端 src/api/auth/session.ts#getSessions；页面 src/pages/security/SessionsPage.tsx#loadSessions。"
)

允许 JavaDoc 或 Swagger 注解二选一满足要求；推荐 JavaDoc 保存完整调用链，Swagger 注解面向接口使用者展示简明调用方。若两处都写，内容必须一致。

## 准确性与维护要求

- 必须从代码引用、路由绑定、组件调用、任务注册、消息订阅或外部集成配置中核实调用关系。
- 不得根据接口名称、模块名称或业务猜测调用方；不确定时写“调用位置待核实”，并建立补齐任务。
- 记录文件路径和符号名；仅写“前端调用”“系统内部调用”不合格。
- 仅列真实调用入口，不把 Endpoint 自身、Service 被 Controller 调用的常规实现链误写成外部调用方。
- 共享 Service 方法、Repository、DTO 不是 HTTP Endpoint；除非它们本身是实际触发入口，否则不替代 Controller/Router Endpoint 的调用位置。
- Endpoint 路径或调用方发生变化时，同一提交同步更新注释和 Swagger 描述。
- 新增接口的 PR 验收必须逐个检查；历史接口按服务/Controller 分批补齐，并输出未覆盖清单。

## 验收标准

每个 Endpoint 必须满足：
1. 找到路由与 HTTP 方法；
2. 注释/Swagger @Operation 紧邻 Endpoint 方法；
3. 至少列出一个经过源码验证的真实调用入口；确属外部 API 的，明确外部调用主体类型和触发场景；
4. 多调用方已全部列出，未知项显式标记待核实；
5. 路径、符号名可检索，不能只写模糊描述；
6. 修改调用关系时同步维护；
7. Swagger UI 与 OpenAPI JSON 可见的描述与代码注释一致（如两处均有维护）。

验收报告分别统计 Endpoint 总数、已标注数、真实调用位置已核实数、待核实数和未标注数。未完成回填不能报告全量覆盖 PASS。

## 执行顺序

- 新增/修改 API：本次提交必须遵守，不允许新增无调用位置说明的 Endpoint。
- 历史 API：按服务分批回填，优先权限/认证/会话/用户/角色等高风险 API，再扩展到其他业务服务。
- Swagger：继续维护各独立服务 OpenAPI 能力；Swagger UI 可用不代表调用位置注释覆盖合格。
- 验收：本地可信 Runner 为准；每个 PASS 必须记录精确 40 位 SHA、命令、退出码、测试数、失败摘要和日志路径。未执行标记 NOT_RUN，证据不足标 NOT_VERIFIED。

## 当前状态

本次先确立规范并登记验收要求；没有声称已完成所有历史 Endpoint 的调用位置回填。历史接口覆盖率需逐服务扫描并持续更新。

## Ops 验收门禁同步

已将本规范同步到 Ops 权威验收政策第 13 节：`docs/acceptance/ACCEPTANCE_EVIDENCE_POLICY.md`，提交 `90a1def0c9f8311a8431a104282fc3dff03c2dbf`。该门禁要求新增/修改 API 同步维护调用位置，历史接口按服务分批扫描，并将调用位置统计和未标注清单纳入本地 Runner 证据；没有实际扫描和证据时不得标记全量 PASS。
