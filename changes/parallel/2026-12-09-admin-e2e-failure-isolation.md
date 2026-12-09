# 2026-12-09 Admin 主干 E2E 失败定位与并行验收状态更新

## 精确基线

- Admin main：`acd38e9ee7ffc7919cca549dc2d265f8c39784c2`
- Admin main push Run：`48280197524`
- Backend main：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- Backend main push Run：`48301381578`
- Ops main：`b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`
- Ops main push Run：`48290493115`

## Admin Run #48280197524：拆分 Job 结果

PASS：
- Changed admin page standard
- Admin page standard unit tests
- Typecheck and build（包含 Full repository lint audit、Build Vite application）

FAIL：
- Authenticated AI Studio and video E2E
- Authenticated AI Development Workbench isolation E2E

### AI Chat E2E 的可复现失败点

Job：`148233075491`，Runner：`onevue-mac`，机器：`Daveys-Mac-mini`。

失败用例：
`e2e/ai-chat-per-conversation-model-picker.spec.ts:16`

失败位置：
`e2e/ai-chat-per-conversation-model-picker.spec.ts:120`

实际错误：
- Playwright Test timeout 120000ms。
- 等待 `.ant-select-item-option-content` 中包含 `Local Ollama · qwen3.5:latest` 的选项。
- 页面本身已成功打开 AI Assistant，picker 可见；失败发生在动态 Provider 模型选项未被选择器渲染/匹配到的阶段。
- 后续测试因该步骤失败被跳过；视频 segment retry 独立步骤随后 PASS（不能抵消本 Job 的失败）。

已核对的源文件：
- `src/pages/admin/AiAssistantPage.tsx` blob `b9af6d84dabf623d82b036941e21d82f57ec92d9`
- `src/api/ai.ts` blob `d94784c6d0ef6975963a1539462797e21329f456`
- `e2e/ai-chat-per-conversation-model-picker.spec.ts` blob `87e25a3455ebf27c427c64ad15269393e5e103f3`

生产代码目录拼装逻辑：Provider list -> 并发请求各 Provider models -> `setProviderModelOptions(catalogs.flat())`；选项 label 使用 `displayName · modelId`。

### 下一步定位要求（不要先加等待）

1. 在 E2E 中记录每个 mock route 的命中次数、请求 URL、响应体结构和状态码；Provider list 与 model catalog 两条请求都必须断言被调用。
2. 对模型目录使用明确的 Promise gate：先打开 picker，等待 provider list 与 catalog 请求均结束，再断言实际 option value/label。
3. 测试失败时输出 picker 当前 value、options DOM 文本、React 页面错误、console error 和相关网络请求；不要仅延长 timeout。
4. 区分以下情况：
   - route 未命中（请求路径/代理前缀/页面请求未触发）
   - provider list envelope 解析失败
   - catalog response envelope 解析失败
   - catalog 请求异常后只回退 defaultModel，导致 qwen 选项缺失
   - 选项已存在但 locator 文案不匹配
5. 生产代码继续保持 Provider catalog 异常时 defaultModel fallback，但 UI 应明确告知目录不可用；不要静默吞掉错误让用户误以为完整目录已加载。
6. 修复后 E2E 必须断言动态 qwen -> legacy model -> send 的请求体；随后切换会话和 reload 验证选择隔离与持久化。

### AI Dev E2E 失败分类

Job：`148233075548`。

- 授权管理按钮多次 120 秒超时未出现。
- 多个 proposal/task 用例无法在页面中找到创建的 task title。
- 15 failed、1 skipped。
- 当前日志表明不是简单的单个 locator 误差；需先确认 E2E fixture 创建 API 是否成功、响应是否落入测试用户/租户、导航后列表查询是否返回对应 task，再修复权限或 UI。
- 不得将所有失败简单归类为“等待不够”；保留各测试原始失败和 trace。

## Ops Run #48290493115

四个 Job FAILURE。前次读取显示 runner_id=0、runner_name 空、steps 空；本轮下载日志仍返回 BlobNotFound。标记为 CI job/log infrastructure 未执行证据，不能归因为 Python/Bash/JSON 代码失败。

## Backend Run #48301381578

本轮刷新时：
- Unit tests：IN_PROGRESS（仅 setup job step 进行中）
- PostgreSQL integration tests：QUEUED
- Alert adapter security smoke：QUEUED

这些都不是 PASS。等待该 SHA 的全部 Job 实际结束后再形成合并后验收结论。

## 本轮验收纪律

- Admin build/Typecheck/lint/页面标准单测 PASS 不等于 E2E PASS。
- AI Chat E2E 与 AI Dev E2E 的失败必须分开追踪。
- Backend QUEUED/IN_PROGRESS 不得记 PASS。
- Ops BlobNotFound 不得记成代码失败。
- 不进行未经授权的合并、部署或强推。
