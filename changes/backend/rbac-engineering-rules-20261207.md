# 统一工程规则首版建立与 RBAC 规则沉淀（2026-12-07）

## 背景
事务边界、响应式链路、日志脱敏、租户隔离、授权预校验、Session 失效等约束不能只停留在一次审计或 PR 讨论中。本次将其提升为跨仓库统一工程规则。

## 本次变更
- 新增 knowledge/engineering-rules.md，作为 OneVue 跨仓库统一工程规则源。
- 覆盖模块边界、WebFlux/R2DBC 事务、日志与审计、数据库迁移、API/权限/多租户、前端、测试验收、中文注释和 PR checklist。
- 使用 MUST/MUST NOT/SHOULD/MAY 分级，要求每条规则可检查并明确例外审批。
- 将 RBAC 源码审计发现登记为规则编号和待实现项，不把审计发现误写为已修复。
- 明确菜单、按钮、数据范围、组织范围、字段范围统一资源树加载/管理契约；运行时强制执行仍由后端承担。

## 来源与关联
- Backend PR #1467：RBAC 统一授权资源树实施契约。
- Backend PR #1468：统一授权写入链路源码审计，已进入 main；基线 39d5f017d7debc1ad918bf349d6a9622f5989f00。
- Backend PR #1469：控制器、事务与 Session 失效链路审计，Draft，HEAD c22f22d0d6b6bc1cdca957d187d4b61515bf77dd。
- Backend Issue #1464、Admin Issue #386：统一授权资源树。

## 验证状态
- 规则文档：已编写，待 PR review。
- 后端/前端是否符合全部规则：NOT VERIFIED。
- 本地 Runner、Maven、PostgreSQL 集成、前端测试：NOT_RUN（本次仅新增知识库文档）。
- 未修改生产代码、Flyway、认证/租户/RBAC evaluator；未触发部署或生产操作。

## 后续执行
1. 每个开发任务开始先加载本规则和模块专项规则。
2. 优先修复 RBAC 授权写入的事务原子性与全量预校验，保留旧 API 和权限目录。
3. 加入 PostgreSQL 失败注入、revision 并发、Session post-commit 测试。
4. 审计日志/MDC、缓存失效、运行时 dataScope/fieldPermissions 并补专项规则。
5. 逐步将规则转为静态检查、测试模板和 PR checklist；发现新约束即在同一变更中沉淀。