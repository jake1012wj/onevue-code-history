# 统一工程规则首版建立与 RBAC 规则沉淀（2026-12-07）

## 背景
事务边界、响应式链路、日志脱敏、租户隔离、授权预校验、Session 失效以及多角色权限合并等约束不能只停留在一次审计或 PR 讨论中。本次将其提升为跨仓库统一工程规则和 RBAC 专项规则。

## 本次变更
- 新增 knowledge/engineering-rules.md，作为 OneVue 跨仓库统一工程规则源。
- 新增 knowledge/rules/rbac-authorization.md，明确角色级/租户级/用户级作用域、多角色范围优先级、并集与空值兼容语义。
- 覆盖模块边界、WebFlux/R2DBC 事务、日志与审计、数据库迁移、API/权限/多租户、前端、测试验收、中文注释和 PR checklist。
- 使用 MUST/MUST NOT/SHOULD/MAY 分级，要求每条规则可检查并明确例外审批。
- 将 RBAC 源码审计发现登记为规则编号和待实现项，不把审计发现误写为已修复。
- 明确管理端菜单、按钮权限、角色/组织/字段配置可统一单次加载，但必须保留其真实数据作用域；当前没有 menuId -> dataScope 绑定，不得伪造菜单级授权。
- 明确多角色 dataScope 取最宽范围、bizScope/fieldPermissions 取并集及空值不限制是当前兼容语义；改变这些语义必须独立评估和迁移。

## 来源与关联
- Backend PR #1467：RBAC 统一授权资源树实施契约。
- Backend PR #1468：统一授权写入链路源码审计，已进入 main；基线 39d5f017d7debc1ad918bf349d6a9622f5989f00。
- Backend PR #1470：控制器、事务、Session 失效和多角色数据范围审计补充，Draft，HEAD 7f356aed803e724a1ff1478ab1e311edf0c59207。
- Backend Issue #1464、Admin Issue #386：统一授权资源树。
- Code History PR #14：统一工程规则草案。

## 验证状态
- 规则文档：已提交到 Draft 分支，待 PR review。
- 后端/前端是否符合全部规则：NOT VERIFIED。
- 本地 Runner、Maven、PostgreSQL 集成、前端测试：NOT_RUN（本次仅新增规则文档）。
- 未修改生产代码、Flyway、认证/租户/RBAC evaluator；未触发部署或生产操作。

## 后续执行
1. 每个开发任务开始先加载通用规则和模块专项规则。
2. 优先修复 RBAC 授权写入的事务原子性与全量预校验，保留旧 API 和权限目录。
3. 加入 PostgreSQL 失败注入、revision 并发、Session post-commit 测试。
4. 按业务域审计多角色 dataScope、字段脱敏和缓存失效，禁止把局部用户列表行为扩大解释为全系统 enforcement。
5. 将规则逐步转为静态检查、测试模板和 PR checklist；发现新约束即在同一变更中沉淀。
