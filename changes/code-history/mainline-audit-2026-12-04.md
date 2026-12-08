# code-history 主线与模块索引差异审计（2026-12-04）

## 1. 审计目的

本记录用于区分 code-history 的主线内容、未合并 PR 内容和历史描述，防止将 Draft 分支中的文档误认为已经进入 main。本文只记录本轮可直接核验的 GitHub 事实；未读取的文件、未执行的检查均不得推断为通过。

## 2. 仓库与基线

- 仓库：`jake1012wj/onevue-code-history`
- 目标分支：`main`
- 审计日期：2026-12-04
- 主线 README：`README.md`
- README 当前 Blob SHA：`bdce0e3faf89dd6d1eb2598699fe50371c816d13`
- 功能目录：`knowledge/function-catalog.md`
- 功能目录当前 Blob SHA：`f4a6d927776aa53abe663ba81b640281c4a4ef9d`

## 3. PR #3 的准确状态

- PR：[#3 完善 OneVue AI 模块功能契约与代码历史](https://github.com/jake1012wj/onevue-code-history/pull/3)
- 状态：OPEN
- Draft：是
- Merged：否
- Base：`main`
- PR 创建时记录的 base SHA：`984d963ef32f91286f14edb38a75b6319563763e`
- Head：`docs/complete-ai-module-contracts-20261204`
- Head SHA：`b383dc0ed79196e9e7ec62859f33cd8aa9d3e74e`
- 变更规模：47 个文件，新增 1691 行，89 commits
- PR 描述记录的比较结果：89 ahead / 0 behind；该数据只代表该 PR 当时的比较结果，不代表已合并或当前主线内容。

## 4. 主线与 PR 分支差异

本轮直接从 main 读取到：

- `README.md` 存在，且保留模块功能目录、变更历史、中文记录等规则。
- `knowledge/function-catalog.md` 存在，明确声明菜单盘点仍进行中；没有完成源码和运行时菜单核验的条目不能写成完整。
- `knowledge/unified-acceptance-rules.md` 存在，规定 feature_key + suite_key 去重、当前 SHA 验收边界和 NOT_RUN 等状态。
- `knowledge/module-inventory.md` 在 main 上读取返回 404。不能把 PR #3 声称新增的模块清单当作 main 已有文件。

因此，PR #3 的模块文档扩展仍属于待审核分支内容。当前不得引用其分支内文件作为 main 的已发布知识。

## 5. 后续模块历史的强制记录字段

每个模块功能记录必须至少包含：

1. 模块名与稳定 feature_key；
2. 功能目的、页面/路由/组件；
3. API 方法、路径、DTO 和错误语义；
4. 权限码、租户和数据范围；
5. 数据表、字段、索引、Flyway 版本；
6. 关键源码路径与核验所依据的精确仓库 SHA；
7. 已实现、部分实现、计划中、已废弃等状态；
8. 变更日期、仓库、分支、精确 HEAD、PR；
9. 验收 suite_key、命令、环境和证据；
10. 未执行、跳过、排队、不可观测项目的明确状态。

## 6. 当前已核验与未核验边界

| 项目 | 状态 | 说明 |
|---|---|---|
| main README 读取 | PASS | 已读取文件内容与 Blob SHA |
| main 功能目录读取 | PASS | 已读取文件内容与 Blob SHA |
| 统一验收规则读取 | PASS | 已读取文件内容 |
| main 模块清单 | NOT_FOUND | `knowledge/module-inventory.md` 在 main 当前不可读取 |
| PR #3 状态核验 | PASS | OPEN / Draft / 未合并 |
| PR #3 分支文档内容逐项复核 | NOT_RUN | 尚未逐文件比对代码事实 |
| Markdown lint | NOT_RUN | 未在本地运行 |
| 链接检查 | NOT_RUN | 未在本地运行 |
| 文档构建 | NOT_RUN | 未在本地运行 |
| Backend / Frontend / Ops 当前源码重新盘点 | NOT_RUN | 本记录不将旧 SHA 作为当前源码证据 |

## 7. 后续执行顺序

1. 先审查 PR #3 的 47 个文件与当前 Backend、Frontend、Ops 主线 SHA 的对应关系。
2. 对过时 SHA、文件路径、路由数量、功能实现状态逐项修正；不能确认的条目标记 UNKNOWN / NOT_VERIFIED。
3. 在 PR #3 完成审核前，不将其内容写成已发布主线知识。
4. 以 System、File、BPM、Common、Auth、Gateway、Framework、AI Core、AI Chat、AI Studio、AI Dev、AI Configuration、Ops 为模块边界，持续补齐源码映射和功能验收记录。
5. 所有新记录使用中文；代码标识符和路径保持原样。
6. 每次实际代码变更必须同步写入对应模块功能历史和 changes 记录。

## 8. 结论

本轮完成的是主线状态审计记录，不代表所有模块功能已经完成源码核验或运行验收。PR #3 仍为 Draft；模块索引缺失项和文档分支差异必须在合并前解决。
