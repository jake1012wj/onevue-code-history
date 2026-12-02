# AI Dev：TEST_EXECUTION 可信执行证据

- feature_key: `ai-dev.test-execution.signed-testcase-results-v2`
- module: `ai-dev`
- status: IMPLEMENTED_WITH_ACCEPTANCE_GATES (trusted protocol and verifier exist; current verifier repair is pending exact-head verification)
- menu_key / route / component: UNKNOWN; verify whether exposed as a menu, task tab, or workflow step
- canonical history: `knowledge/ai-dev-acceptance-lifecycle.md`

## 目标
将受控 Runner 的逐测试用例结果作为可信证据保存，供 ACCEPTANCE_ANALYSIS 按需求验收标准计算结果。

## 核心契约
- 报告绑定 task/project/workspace/target SHA/profile/runner/grant/runtime snapshot。
- 使用协议 V2 和 HMAC 域分离签名；服务端使用可信 Runner 注册与服务端任务上下文校验。
- testCase ID 唯一且有界；状态为 PASS/FAIL/SKIPPED；testsRun 必须与明细数量一致。
- outputTruncated=true 时禁止 overall PASS；SKIPPED 不得当成 PASS。
- Runner stdout 中的“Ran N tests”或文本输出不能作为可信测试结果来源；只接受结构化 TestResult。
- 可信证据必须 append-only；不能通过客户端传入的 task/tenant/target 信息覆盖服务端绑定。

## 当前修复状态
- Backend PR #1114 旧 HEAD `73bb25722b7882c3320154b433338d1cd7cd1e1f` 的 workflow `46797210334` 在编译阶段失败，原因是 Java PASS guard 中存在字面 `\\n`。
- 已修复并提交 HEAD `f15093372b1429eb3a9d81f4b4f08d232a0f0985`；workflow `46799811775` 当前 QUEUED。
- 本地 focused JUnit/full Maven 尚 NOT_RUN。不能将该功能标记为当前 HEAD 验收 PASS。

## 验收
协议解析、HMAC canonical JSON、错误签名、篡改字段、重复 testId、空结果、SKIPPED、混合 FAIL、截断输出、目标 SHA 不匹配、grant 绑定、租户隔离、持久化不可变和真实 Runner sandbox。


## 2026-12-02 signed result verifier repair
- Backend PR #1114 merged at merge commit `d41e9b9f6969b7b848151b3d5d6d7b8c396df554`; PR source HEAD `ae98d6f82a25f7a6004336a4bc8ec3de87e986a3`.
- Repair aligns canonical JSON ordering with the signing contract and rejects overall PASS when `outputTruncated=true`, even if individual statuses claim success.
- The PR body records exact-head CI pending and local focused JUnit/full Maven NOT_RUN at merge time. Merge status is not acceptance evidence; preserve this as an outstanding verification item until local Runner evidence is attached.
