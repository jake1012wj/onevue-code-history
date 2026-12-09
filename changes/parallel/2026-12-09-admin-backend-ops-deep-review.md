# 2026-12-09 并行推进复核：Admin 模型选择、Backend 认证验收与 Ops Runner

## 本轮核对基线

- Admin main：`acd38e9ee7ffc7919cca549dc2d265f8c39784c2`
- Backend main：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- Ops main：`b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`
- Admin PR #422：closed、未合并；HEAD `880e3e01afc65c664a32d8b24f32baa6612b094e`
- 当前开放 PR 搜索未返回结果；不要继续沿用已关闭 PR 的状态。

## Admin AI Chat：主干代码审查

核对文件：`src/pages/admin/AiAssistantPage.tsx`，blob SHA `b9af6d84dabf623d82b036941e21d82f57ec92d9`。

已确认：
1. 模型选项由动态 Provider 目录和本地 legacy inventory 合并。
2. 选择 legacy 模型时清空 selectedProviderKey / selectedModelId，并在已有会话中保存 `clearProviderSelection: true`。
3. `send()` 优先读取 active session 的 provider/modelId，并读取 active session 的 clearProviderSelection。
4. Provider 目录默认选项异步初始化；会话选择恢复请求有 requestId fencing。

仍需验证/修复：
- 新建会话 `newChat()` 显式写 `clearProviderSelection: false`，而无 activeId 的首次发送路径没有显式写该字段；需统一新会话创建函数，避免两条创建路径字段语义不同。
- 首次发送时创建 session 的模型选择与发送参数必须原子一致，避免状态更新尚未提交时读取旧 active/selected 状态。
- 选择 legacy 后立即发送的测试需断言实际 HTTP/SSE 请求体包含 legacy model/modelType 和 `clearProviderSelection: true`，且不包含 providerKey/modelId。
- 动态模型切换后再切回 legacy、切换会话、刷新恢复，均需覆盖。
- 测试必须等待真实 Provider catalog response 和选项可见，不允许用固定 sleep 替代条件等待。
- 需要验证迟到的 `fetchAiSessionModelSelection` 不能覆盖用户刚选定的模型；现有 requestId 保护仅覆盖会话恢复请求，尚需 E2E 验证。

PR #422 的失败说明 legacy option 在动态 picker 中不可选择；该 PR 已关闭且未合并。不要把其分支修复当作 main 已交付。

## Backend：合并后验收

- main SHA：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- push Run #9638：`48301381578`
- 最新查询状态：queued。Unit、PostgreSQL integration、Alert adapter security smoke 均未获得此 SHA 的完成结论。
- 已合并的 MFA 顺序修复不是完整持久化恢复状态机。

下一批必须补：
1. MFA reset operation 独立持久化状态机，不复用 WebSocket revocation status。
2. operation/idempotency key、状态迁移、lease fencing、每一步幂等。
3. 进程在 auth-version 记录后、session revoke 前、MFA reset 前崩溃的恢复测试。
4. Redis projection 成功而 PostgreSQL ACK 失败时的真实重投集成测试：CAS 幂等、最终 DELIVERED、旧 claim token 禁止 ACK。
5. 精确 SHA 的 Maven / PostgreSQL / Redis / Gateway E2E 证据。

## Ops：CI Runner 基础设施

- main SHA：`b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`
- Run #1524：`48290493115`，FAILURE。
- 前次观察到四个 Job 的 runner_id=0、runner_name 为空、steps 为空，日志返回 BlobNotFound。
- workflow 定义使用 `runs-on: ubuntu-latest`，因此现有证据不足以归因到仓库自托管 Runner 配置；优先向 GitHub Actions job allocation / logs 服务侧排查。
- Run 失败不代表 Python、Bash 或 JSON schema 检查实际执行失败。
- 只有新 attempt 的真实 job/step 证据才能改变状态。

## 本轮状态纪律

- PASS 仅表示指定 SHA 上实际完成的指定 Job。
- QUEUED 不算 PASS 或 FAIL。
- runner_id=0、steps=[]、BlobNotFound 记为 CI_INFRA_FAILURE / NOT_EXECUTED，不归因产品代码。
- PR closed/unmerged 不得当作交付。
- 不进行未经授权的合并、部署或强推。
