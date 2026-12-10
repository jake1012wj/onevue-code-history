# AI Chat Provider Models E2E 诊断附件加固

日期：2026-12-10

## 复核发现

前一版诊断增强虽然收集 Provider / Provider Models 请求、响应、route-hit、浏览器错误和下拉选项，但先执行 `expect.poll(providerModelsRouteHits > 0)`，随后才创建附件。若本次要诊断的故障正是 route-hit 为 0，请求等待会先超时，附件不会生成，诊断数据反而丢失。

## 修改

- 新增 Provider Catalog 请求记录（method + URL）。
- 将 route-hit 等待放入 try/finally。
- 无论等待成功或超时，finally 都会写出诊断附件。
- 附件包含 providers / models route-hit、请求列表、响应状态、pageerror/console/requestfailed、当前下拉选项。
- 不改变产品权限、请求路径、业务断言或 timeout 阈值。

## 代码

- 仓库：`jake1012wj/onevue-admin`
- 分支：`test/admin-ai-chat-provider-catalog-diagnostics-on-timeout`
- HEAD：`0af7f3c8b4d1622f5ff6385a3d9df1ae49386503`
- 基于前置诊断提交：`86760bac0032acdf771684906a08d8276393d690`
- 相对 Admin main `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77)：待 compare 确认。

## 验收状态

- 静态 diff 复核：已完成。
- Playwright exact-head：NOT_RUN。
- 浏览器真实登录和 provider API：NOT_VERIFIED。
- exact-head Push workflow：待查询。
- 未创建 PR、未合并、未部署。