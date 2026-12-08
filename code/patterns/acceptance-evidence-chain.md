# AI Dev 验收证据链模式

- status: PARTIAL

可信验收应沿以下链路逐层建立，不允许跳级推断：

1. Requirements：需求和验收标准稳定标识。
2. TEST_DESIGN：测试用例明确映射 requirement keys。
3. Human Review：审核者确认设计及 execution selectors。
4. Runner：受控环境执行实际测试，输出结构化 unittest ID 和 PASS/FAIL/SKIPPED。
5. Signature Verification：验证 HMAC、任务/项目/工作区绑定、时间窗、防重放和精确 SHA。
6. Criterion Evaluation：每个验收标准按映射用例的完整结果确定状态。
7. Receipt：持久化不可变验收收据和原始证据引用。

任何缺失 selector、未执行、SKIPPED、重复/未知测试 ID、签名错误、SHA 漂移或映射不完整，都不能产生 criterion PASS。

Task-level Runner PASS 不等于每条用例 PASS，更不等于每个验收标准 PASS。模型生成的总结不是可信执行证据。
