# Backend / PR #1108 / 8cac8bce

- 时间：2026-12-02
- 仓库：`jake1012wj/onevue-webflux`
- 分支：`feat/ai-dev-explicit-acceptance-requirement-mapping`
- 精确 HEAD：`8cac8bce15be98352e8bceff6f745560432a981f`
- Base：`a5272bdcec97b0b06b99f55d2aac22375197e2f6`
- PR：#1108（OPEN / DRAFT）
- 修改文件：`TaskTestDesignService.java`、`AcceptanceDesignCoverageResolver.java`、两个对应测试类。
- 问题：旧覆盖解析器把任意关联同一 planStep 的测试用例视为覆盖该步骤下全部验收标准，过度宣称覆盖，不能支撑标准级验收。
- 修复：TEST_DESIGN prompt 提供稳定 requirement catalog；每个 testCase 必须声明 requirementKeys；服务端严格验证 key、步骤归属、唯一性和全量覆盖；resolver 返回每个 requirement 对应的 testCaseIds。旧的 step-only 设计返回 LEGACY_MAPPING_UNAVAILABLE，不会被升级为标准级覆盖。
- 验证命令：本地未执行；建议 `./mvnw -pl onevue-ai-dev -Dtest=TaskTestDesignServiceTest,AcceptanceDesignCoverageResolverTest test`，再执行 `./mvnw -pl onevue-ai-dev -am test`。
- 验证结果：exact-head workflow run `46778438761` pending；之前 run `46777961952` 对应已被替换的 SHA。Local focused JUnit/full Maven NOT_RUN。Draft 保留。
- 边界：此变更只增加设计追踪，不等于执行证据。Runner 现有签名报告只有 task-level status/testsRun，没有 testCase-level outcomes；不能从 task-level PASS 推导 criterion PASS。
- 证据：https://github.com/jake1012wj/onevue-webflux/pull/1108；feature history `knowledge/ai-dev-acceptance-lifecycle.md`。
- 是否重复问题：是；汇总到 `ai-dev.acceptance.requirement-testcase-mapping`。
