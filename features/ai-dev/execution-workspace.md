# AI Dev：执行与验收

- feature_key: `ai-dev.execution-and-acceptance`
- menu: 执行与验收
- path: `/ai-dev/execution`
- component: `ai-dev/AiDevExecutionsPage`
- permission: `ai:dev:execution:read`
- status: IMPLEMENTED (menu and route registered; trusted Runner and criterion-level gates remain)
- related contracts: `test-execution-evidence.md`, `acceptance-analysis.md`

## 目标
查看开发任务执行尝试、代码评审证据、测试运行记录和需求级验收回执。

## 边界
- TEST_EXECUTION 是 Runner 产生可信逐用例证据。
- ACCEPTANCE_ANALYSIS 按需求标准聚合证据并产生不可变 receipt。
- CODE_REVIEW 是 advisory evidence，不替代测试执行。
- AI Studio 的媒体执行历史不进入此菜单。

## 验收
target SHA、runtime snapshot、grant、runner、task、project、tenant 绑定；HMAC/签名验证；逐测试用例 ID/状态；PASS/FAIL/NOT_RUN 语义；receipt 幂等与不可变；失败/过期/撤销状态和分页查询。

## 待核实
执行列表当前覆盖的 stage、详情页、证据链接、API/权限和当前 local acceptance。
