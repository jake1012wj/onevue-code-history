# OneVue AI Studio / AI Dev 并行推进记录（2026-12-05 17:10 +0800）

## 本轮新增复核

复查了三个精确 HEAD 对应的 Actions run、Jobs、Artifacts、workflow YAML、PR patch 与关键源码。

### Admin / AI Studio

- PR #377 当前 HEAD `256965b54e3b8e8bd475b56031c4f64a08fc5c0b`，仍 Draft/open。
- Run #2718 / ID `47499769697` 仍 FAILURE：`Typecheck and build` 失败，两个依赖 build 的认证 E2E 均 SKIPPED。Job steps/logs 不可见，Artifacts 0；尝试读取 Job log 返回 404。重新运行失败 Job 的 API 请求成功，但随后查询未出现新的 run/attempt，不能当作重跑通过。
- workflow YAML 显示 build job 在 ubuntu-latest，含 Runner diagnostics、npm ci、tsc、ESLint、Vite build，并配置 always 上传诊断日志 artifact；认证 E2E 在 self-hosted macOS ARM64 onevue-mac，且 needs: build。故当前 E2E SKIPPED 与 build failure 的依赖关系明确，但 build 具体失败步骤仍无证据。
- 静态检查扫描竞态路径：保存/刷新通过 updateTargets 同步 targetsRef；扫描响应同时比较最新 URL/version 与响应 targetVersion；旧结果只把当前目标置为 STALE，不覆盖新目标。
- E2E 测试的双版本状态使用 state.stored，模拟 version 1 扫描挂起、保存 version 2、再释放旧响应，并断言最新地址和版本不变。
- 本地 tsc/ESLint/Vite/Playwright 仍 NOT_RUN。PR 不合并。

### Ops / AI Dev Worker

- PR #104 HEAD `5c2aebadf51b66d82e5c4f79904156404b8b810f`，仍 Draft/open。
- Run #1214 四项仍 FAILURE，Job steps/logs 不可见，Artifacts 0；尝试读取 Job log 返回 404。重跑失败 Job 请求成功，但未出现新 run/attempt 记录。
- 静态检查 SQLite journal：`reserve_promotion_attempt` 在 `BEGIN IMMEDIATE` 事务中先查询身份；只有无历史行时才判断 expires_at 并拒绝过期新 reservation；已有相同 digest 的终态行可返回持久化响应，不同 digest 拒绝。
- `finish_promotion_attempt` 对回执签名后持久化；已终态回执不允许改写，UNKNOWN 仅允许后续以不同、独立验证结果完成 reconciliation。
- 真实 Python compile/unittest、JSON schema、Bash、temporary-Git CAS acceptance 仍 NOT_RUN。CI workflow 将其定义为 advisory，权威验收按仓库说明应本地执行；当前无 checkout/runtime，因此不得伪造本地 PASS。

### Backend / AI Dev Apply Intent

- PR #1382 HEAD `c9d2c766fc9a1731415261af54cf76be2c6ca5d2`，仍 Draft/open。
- Run #8491 / ID `47500018828` 查询仍 PENDING，Jobs API 空数组，Artifacts 尚无结果。
- 静态复核 V274：仅替换已由 V256/V273 附着的 trigger functions；迁移测试检查 V273 schema ownership、V274 不重复 DDL、既有 trigger 绑定关系，以及不关闭 trigger/不直接修改 parent APPLIED 状态。
- PostgreSQL/Flyway/Maven/JUnit 真实迁移链仍 NOT_RUN。

## 本轮动作与下一步

- 对 Admin #2718 与 Ops #1214 请求重新运行失败 Jobs，API 返回 success；截至复核时无新 run/attempt，因此仅记录重跑请求，不标记验收完成。
- 没有仓库 checkout，不能在此环境执行本地构建/单测。
- 下一步应由有权访问 Runner 的环境查看 Actions Job 初始化/Runner diagnostics，修复日志与 Artifact 可观测性；Backend 等待 #8491 具体 Job。
- AI Studio 媒体功能和 AI Dev 开发工作台保持并行隔离，不因另一条线的 CI 问题停摆。
