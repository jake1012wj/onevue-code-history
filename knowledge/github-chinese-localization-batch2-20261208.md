# GitHub 中文化第二批盘点与执行记录（2026-12-08）

## 1. 本轮范围与证据边界

本轮通过 GitHub API 读取四个仓库的默认分支、开放分支、开放 Issue、标签和开放 PR；随后对选定的活跃 Issue 标题进行中文化，并追加规范评论。

- Backend：jake1012wj/onevue-webflux
- Admin：jake1012wj/onevue-admin
- Ops：jake1012wj/onevue-ops
- Code History：jake1012wj/onevue-code-history

本轮只对返回结果中实际读取到的第一页进行快照；Backend 分支数量较多，尚未完成所有分页。不能将本轮快照宣称为全量清单。

## 2. 已完成的 Issue 标题中文化

### Backend
- #1466：feat(authz): 增加角色菜单、按钮权限与数据范围聚合接口 → [AUTHZ] 增加角色菜单、按钮权限与数据范围聚合接口
- #1411：test(ai-dev): audit and schedule remaining PostgreSQL IT suites → [测试] 盘点并安排剩余 PostgreSQL 集成测试套件
- #1377：AI Dev: complete trusted Worker v2 promotion-apply execution boundary → [AI Dev] 完成可信 Worker v2 晋级应用执行边界
- #1361：feat(ai-config): persist local environment targets and add safe scan API → [AI配置] 持久化本地环境目标并增加安全扫描 API
- #1303：refactor(ai): isolate LLM, AI Configuration, Chat, Studio and Dev data domains → [架构] 隔离 LLM、AI 配置、对话、Studio 与 Dev 数据域
- #1089：test(ai-dev): prove planning pause/cancel races with HTTP and provider barriers → [测试] 使用 HTTP 与 Provider 屏障验证规划暂停/取消竞态
- #1023：test(ai-dev): reconcile PR #1022 state and accept TEST_EXECUTION dispatch → [测试] 核对 PR #1022 状态并接受 TEST_EXECUTION 派发

### Admin
- #409：test(e2e): isolate browser sessions and reuse authentication state → [P1][E2E] 隔离浏览器会话并复用认证状态
- #378：CI: investigate jobs failing before runner assignment (runner_id=0, no steps) → [CI] 排查执行器分配前失败（runner_id=0、无执行步骤）
- #373：feat(ai-config): add configurable local environment addresses and explicit scanning → [AI配置] 支持配置本地环境地址并显式触发扫描

上述 Issue 的原有正文未做大规模机械翻译；技术内容、命令、API、代码标识和历史讨论保持原样。本轮对 Backend #1559、Admin #409、Ops #129 追加了中文规范执行评论。

## 3. 已发现的存量治理问题

1. Backend 有大量任务/验收/备份/历史分支，分支命名中英文混合且数量超过一次查询可可靠核对的范围；需要分页、按最近提交与关联 PR/Issue 分类。
2. Admin 同样存在大量 feat/、fix/、docs/、ci/ 分支；不能仅凭分支名推断其仍活跃。
3. Ops 已存在部分中文化注释/文档治理分支，但其他分支仍有英文短标识。分支名不强制翻译，以免破坏脚本引用。
4. 四仓库 GitHub 默认标签含英文名称和说明，例如 bug、enhancement、documentation、good first issue、help wanted、wontfix。标签重命名前必须检查 workflow、Runner、脚本和 Issue 查询引用。
5. 仓库简介、分支备注、里程碑、Wiki、发布说明和项目看板说明尚未全量核查。
6. 本轮查询未返回开放 PR；这只表示所用 API 查询当时没有返回记录，不代表没有草稿 PR、关闭 PR 或分页外项目。

## 4. 分支备注统一登记格式

GitHub Git ref 本身没有通用可写备注字段。所有活跃任务分支应在关联 Issue/PR 或本仓库中文分支登记文档中维护以下信息：

| 字段 | 要求 |
| --- | --- |
| 仓库 | owner/repo |
| 分支 | 保留可脚本解析的英文短标识 |
| 关联任务 | Issue/PR 编号和链接 |
| 目标 | 中文说明本分支要解决的问题 |
| 基准 | 基准分支及完整 40 位 SHA |
| 当前 HEAD | 完整 40 位 SHA |
| 状态 | 待开发/开发中/待验收/阻塞/已合并/已归档 |
| 风险 | API、数据库、授权、租户、兼容性及回滚风险 |
| 验收 | 命令、退出码、测试数、日志路径；未执行 NOT_RUN |
| 最后更新 | 日期与更新人/角色 |

不应为每个历史备份分支强制补写活跃备注；先按是否有开放 PR、开放 Issue、近期提交和部署引用进行分类。

## 5. 标签中文化安全策略

不直接重命名 GitHub 默认标签。执行顺序：
1. 搜索仓库内 .github/workflows、脚本、Ops Runner、查询表达式和文档中的标签引用。
2. 设计中文标签映射表，区分系统保留语义与项目自定义标签。
3. 先创建中文标签并迁移活跃 Issue/PR。
4. 观察工作流、自动化和报表引用无回归后，才评估删除旧标签。
5. 每一步保留旧标签映射和回滚方案。

## 6. 下一批执行顺序

- [ ] 分页获取四仓库完整分支清单，记录完整 HEAD SHA 和最近提交时间。
- [ ] 关联开放 Issue/PR，生成活跃分支中文备注登记表。
- [ ] 检查并翻译四仓库 Issue 模板、提交模板、CONTRIBUTING、Release 模板。
- [ ] 扫描并安全迁移项目自定义标签；默认标签暂不动。
- [ ] 盘点仓库简介、里程碑、Wiki、发布说明和项目看板。
- [ ] 按模块批量翻译活跃维护文档和代码注释，保留技术标识。
- [ ] 同步回写 Ops #129 的逐批完成记录。

## 7. 验收状态

- GitHub API 读取与写入：本轮目标操作已返回成功。
- 本地构建/单元/集成/API/E2E：NOT_RUN。
- 全部分支分页与活跃性判断：NOT_VERIFIED。
- 全部标签引用扫描：NOT_VERIFIED。
- 仓库简介、Wiki、里程碑和项目看板全量中文化：NOT_VERIFIED。

## 8. 第二批追加落地：Issue 与提交模板

在四个仓库均新增：
- `.github/ISSUE_TEMPLATE/01-问题反馈.yml`：中文问题反馈模板，要求背景、复现步骤、预期/实际结果、环境版本和验收证据。
- `.github/ISSUE_TEMPLATE/02-功能需求.yml`：中文功能需求模板，要求业务背景、目标、范围、不做事项、验收标准、风险和关联任务。
- 根目录 `.gitmessage`：中文 Conventional Commit 提交说明模板。

Backend、Admin、Ops、Code History 的文件均已通过 GitHub 文件读取接口复核存在。此项只证明文件可读取，不等于 YAML 解析、Git 本地提交钩子或 GitHub 新建 Issue 表单已实际运行验证。

各仓库中文协作规范已补充本地启用命令：
`git config commit.template .gitmessage`

注意：该命令需要开发者在本地仓库执行；远程提交历史不会被自动改写。Code History 当前无 docs/development 目录，因此其规范入口仍以根目录 README、全仓权威规范和模板文件为准。

本次模板写入 SHA：
- Backend .gitmessage：c0f3db6e499cf28cdb96490b2cf7574e85a51537
- Admin .gitmessage：a5ab36dac0dd197a63ffd3bbfe44ebd1ac9f5a4e
- Ops .gitmessage：e811d31f4a718ab00fad4fbb265735fdcbbf99cb
- Code History .gitmessage：736a421b9304b03ea53d69b6f951ce495646ae67

本地 YAML 解析、Git 提交模板启用验证和浏览器端 Issue 表单验证仍为 NOT_RUN。
