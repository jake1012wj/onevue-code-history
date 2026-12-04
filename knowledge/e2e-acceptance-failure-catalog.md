
# E.5 CI Runner / workflow 复核补充（2026-12-04）

- Frontend #361 workflow 定义 `.github/workflows/frontend-ci.yml`：Typecheck/build 使用 GitHub-hosted `ubuntu-latest`；两个认证 E2E job 使用 `[self-hosted, macOS, ARM64, onevue-mac]`，并且都依赖 build 成功。
- Frontend CI #2604 (`47268110335`) 的 Typecheck/build job `144823696981` 已结束 failure，但 GitHub Jobs API 返回 `steps=null`、`logs_url=null`；run artifacts 为空；两个依赖 build 的认证 E2E job 均 skipped。由于失败 job 是 `ubuntu-latest` 而不是私有 macOS Runner，当前证据不足以把根因归到 onevue-mac Runner、Playwright、TypeScript 或代码；更接近 GitHub-hosted job 初始化/日志采集层故障，但仍需 GitHub run/job 事件或支持日志才能定因。
- Backend #1282 workflow 定义 `.github/workflows/backend-ci.yml`：Unit、PostgreSQL integration、Alert smoke 三个 job 均使用同一组 `[self-hosted, macOS, ARM64, onevue-mac]` labels；workflow concurrency group 为 `backend-ci-${{ github.ref }}` 且 `cancel-in-progress: false`。
- Backend CI #7990 (`47267009343`) 当前 jobs API 已返回三个 job，但三者均 queued，`steps=null`。这表示 run 已创建且 job 已入队，不能误报为“没有 job”；可能受同一 ref 的 concurrency 队列或 self-hosted Runner 可用性影响，现有信息尚不能区分。继续检查 Runner 在线状态/前序同 ref run 释放情况，不重复创建无效 rerun。
- Frontend #2604 无 artifacts；Backend #7990 尚未产生 artifacts（job queued）。上述状态均不构成任何代码测试 PASS 或 FAIL。
- 当前处理：保持 Frontend #361 / Backend #1282 Draft；本执行环境没有项目本地 checkout，TypeScript、ESLint、Vite、Playwright、Maven 与数据库角色菜单验收均 `NOT_RUN`。只在精确 SHA 对应的命令/报告可见后更新 PASS。
