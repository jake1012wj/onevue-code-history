# OneVue AI Studio / AI Dev 并行推进记录（2026-12-05 18:15 +0800）

## 本轮 PR 状态复查

- Admin #377 OPEN / Draft，HEAD `256965b54e3b8e8bd475b56031c4f64a08fc5c0b`；Run #2718 attempt 2 FAILURE，Build job `runner_id=0`、`steps=[]`；认证 E2E SKIPPED。
- Backend #1382 OPEN / Draft，HEAD `c9d2c766fc9a1731415261af54cf76be2c6ca5d2`；Run #8491 PENDING，Jobs API `total_count=0`。
- Ops #104 OPEN / Draft，HEAD `5c2aebadf51b66d82e5c4f79904156404b8b810f`；Run #1214 attempt 2 的四个 jobs 均未分配 runner、无 steps。
- Code History PR #11 OPEN / Draft。

## 本轮实质推进

### Admin / AI Studio：Actions 基础设施问题单

创建 [Admin issue #378](https://github.com/jake1012wj/onevue-admin/issues/378)，记录 Build job 两秒内失败、runner_id=0、无 steps、无诊断 artifact 的原始证据，要求检查 hosted runner provisioning/job initialization，并在 runner 正常后重新执行 build 与认证 E2E。

PR #377 仅修改本地环境扫描竞态保护，文件范围保持单一。尚未执行 TypeScript/ESLint/Vite/Playwright，不合并。

### Ops / AI Dev：发现 Apply receipt 签名边界缺口

静态复核 PR #104 的 `promotion_apply_receipt_from_cas` 与 `sign_promotion_apply_response` 后发现：

- receipt builder 检查 CAS 状态 `REF_PROMOTED_READBACK_VERIFIED`，并校验 observedCommit/tree 与 candidateCommit/tree 相等。
- 但最终 HMAC signer 只检查 APPLIED 字段存在、readbackVerified=true、OID 格式、targetRef 安全；没有独立检查 `targetCommit == candidateCommit` 和 `targetTree == candidateTree`。
- 因此直接调用 signer 可为语义不一致但结构合法的 APPLIED receipt 签名。正常 handler 目前先经过严格 builder，但签名函数本身应当守住最后信任边界。

已创建 [Ops issue #105](https://github.com/jake1012wj/onevue-ops/issues/105)，要求 signer 增加 commit/tree 相等断言、补充两个负向单测，并在 Backend verifier 增加对应拒绝测试。该项是静态发现，尚未修改 PR #104；等待独立修复并验收。

### Backend / AI Dev：V274 迁移边界

继续确认 V274 当前仅替换 V256/V273 已绑定 trigger 的函数体，没有重复创建 trigger、表、列或约束。测试也增加了 V273 schema ownership 与 V274 no-duplicate-DDL 检查。

但 Run #8491 仍 PENDING、Jobs=0，Flyway/PostgreSQL/Maven 全链路仍 NOT_RUN；不扩展 dispatcher 或 APPLIED 持久化，不合并。

## 验收与合并纪律

- Admin #377：CI FAILURE（job 未启动），E2E SKIPPED；本地前端测试 NOT_RUN。
- Ops #104：Actions 不是权威验收；本地 compile/schema/unittest/bash/temporary-Git CAS NOT_RUN。新增 signer 缺口 issue #105。
- Backend #1382：PENDING、Jobs=0；Maven/Flyway/PostgreSQL NOT_RUN。
- 所有 PR 保持 OPEN / Draft，未合并。
