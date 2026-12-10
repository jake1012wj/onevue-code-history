# GitHub Actions Runner 队列与诊断工件分级保留

## 1. 调查范围

日期：2026-12-10（+0800）

目标：
- 记录 Backend Actions job 在 runner 分配前排队的证据；
- 盘点 Backend 仓库 Actions artifacts 数量与体积；
- 不删除仍可能用于未关闭验收问题的证据；
- 通过未来保留策略降低常规成功 Job 的持续存储占用。

## 2. Runner 队列证据

### Backend Gateway 验收 Run #9749

- Run ID：`48488690873`
- SHA：`be6f695a230951d8e70a7d944dbec8ac386239ed`
- PR #1607 已由仓库账号 `jake1012wj` 主动关闭，CLOSED / NOT MERGED。
- Run 为 QUEUED；Unit、Alert smoke、PostgreSQL integration 三个 Job 均 QUEUED，无 runner_id/runner_name 和可见 steps。
- 该 PR 关闭状态必须尊重；不 reopen、不创建替代 PR、不合并、不部署。
- 本 Run 只作为 runner 调度观测样本，不作为源码测试结果。

### Backend Artifact policy PR #1608

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1608
- Branch：`ops/ci-artifact-retention-tiered`
- 最新 head SHA：`f31fd23011c8d47870169ec5faf674dc7a6ed79d`
- Base/main SHA：`1e88afce2bf2a07de9635efe1ac30df1092af968`
- Run #9752 / ID `48489777741` 对应最新 SHA，当前 QUEUED。
- Job IDs：PostgreSQL integration `148957542605`、Alert smoke `148957542765`、Unit tests `148957542800`，均 QUEUED，无 runner_id/runner_name/steps。
- 较早提交 Run #9751 / ID `48489698215` FAILURE 且没有 Job 记录；其对应版本的 unit artifact YAML 存在重复 retention-days key，已在最新 head 中修正。因无 Job/steps/log，不能把该 run 记为源码测试失败。
- PR #1608 当前 Draft、未合并，mergeable=true。

## 3. Backend Artifact 完整分页盘点

使用 Actions artifacts API 分页读取全部 1,071 项：

| 类别 | 数量 | 总字节 |
|---|---:|---:|
| unit-test-diagnostics | 356 | 673,372,432 |
| postgres-integration-diagnostics | 358 | 105,022,285 |
| alert-adapter-diagnostics | 357 | 537,134 |
| 合计 | 1,071 | 778,931,851 |

- 总体积约 742.85 MiB。
- 时间范围：最早 `2026-12-03T06:44:10Z`，最新 `2026-12-05T17:48:56Z`。
- 盘点时全部 1,071 项均未过期。
- Admin 仓库 artifact 列表当前为 0。
- GitHub 当前连接未返回账户/组织实际 Actions storage quota 数值，因此 742.85 MiB 是已观测占用，不应伪称为已确认 quota limit 或唯一根因。

## 4. PR #1608 的未来保留策略

三类诊断工件统一设置：
- Job 成功：保留 2 天；
- Job 失败/取消：保留 7 天；
- 保留失败日志、测试报告、dump 和诊断路径；
- 上传继续使用 `continue-on-error`，工件上传失败不得覆盖测试 Job 的真实结果；
- 不删除历史 artifact，不缩减当前证据。

PR #1608 尚未验收，等待精确 head SHA `f31fd23011c8d47870169ec5faf674dc7a6ed79d` 的真实 Runner 结果。

## 5. 尚未验证事项

- onevue-mac Runner online/busy 状态；
- Runner group/repository access 与 label 选择；
- GitHub Actions 服务端调度等待的真实原因；
- GitHub 账户/组织实际 artifact storage quota 数值；
- PR #1608 最新 SHA 的 YAML、单测、Alert smoke、PostgreSQL integration 执行结果。

在获得 Runner 管理权限或本机运维日志前，不得宣称 Runner 离线，也不得擅自修改 Runner group/并发或删除历史验收工件。

## 6. 关联 Issue

- Ops Issue #132：Runner 队列与 Artifact 配额调查。
- Backend Issue #1559：Gateway 认证版本验收；PR #1607 已关闭且未合并。

## 7. 队列状态二次刷新（2026-12-10 14:47 +0800）
- Backend main Run #9750 / ID `48488693608`：Unit Job `148953915301` 已完成，16 steps；PostgreSQL integration Job `148953915648` 曾观测为 IN_PROGRESS，53 steps；Alert smoke Job `148953915818` QUEUED。
- Backend PR #1607 Run #9749 / ID `48488690873`：Unit Job `148955025004` 已完成，16 steps；Alert Job `148955025393` 已完成，9 steps；PostgreSQL Job `148955025395` QUEUED。PR #1607 仍 CLOSED / NOT MERGED。
- Artifact policy PR #1608 Run #9752 / ID `48489777741`：三个 Job 仍 QUEUED、无 steps，最新 SHA 验收 NOT_VERIFIED。
- 因已有 Job 确实获得步骤并完成/执行，不能把此前短暂的无 steps 状态外推为 Runner 离线。多个后续/PG Job 仍排队，有限并发槽位或调度等待是可能原因，但无 runner_id/runner_name 和管理员 Runner 状态，具体原因仍 NOT_VERIFIED。
- Run #9750 PG Job 的日志下载接口返回 BlobNotFound；该情况不能否定已有 53 steps，也不能当作源码测试失败。
- Ops Issue #132 更新评论 ID `7577793246`。
## 8. Run #9749 的 Job 实际执行结果
- PR #1607 已 CLOSED / NOT MERGED，head SHA `be6f695a230951d8e70a7d944dbec8ac386239ed`。
- Unit Job `148955025004` 实际启动；420 项上游模块测试 0 failures/0 errors/0 skipped，但 `onevue-gateway:testCompile` 因新增 IT 的 3 个编译错误失败：MockServerHttpRequest.cookie 参数类型错误 1 项；AssertJ `getClaim(...)` 泛型断言歧义 2 项。Maven exit code 1。
- Alert Job `148955025393` SUCCESS。
- PostgreSQL integration Job `148955025395` 仍 QUEUED，新增 Redis IT 未执行。
- 同期 main Run #9750 的 PostgreSQL integration Job `148953915648` 有 53 steps，执行至 AI Dev snapshot lease/parent admission IT；这更符合有限 PG integration 并发/调度队列，而非 Runner 整体离线。但真实 Runner online/busy 管理状态仍未验证。
- Ops Issue #132 更新评论 ID `7577851944`；Backend Issue #1559 更新评论 ID `7577847375`。