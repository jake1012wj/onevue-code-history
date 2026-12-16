# 2026-12-17 权限审计继续推进（本地 E2E 配置 CI 派发）

## PR #551 最新验收状态

- PR：https://github.com/jake1012wj/onevue-admin/pull/551
- HEAD：3dc8b7cb1fe33d6ed9cc1fcd159d601667627135
- Workflow：49912413841（frontend-ci #3459）
- 当前已创建的三个 Job 均 QUEUED，尚无 Runner steps/logs/exit code：
  - Admin page standard unit tests：153828917928
  - Typecheck and build：153828917940
  - Changed admin page standard：153828917959
- 认证 E2E job 依赖 build；需待 build 完成后继续确认下游 job 是否派生并检查配置加载步骤。
- PR 评论：7786763609（实现说明）、7786779196（新 SHA 队列状态）。
- PR 保持 Draft / 未合并。

## 实现摘要

本地 E2E 参数现在支持 Runner 服务导出的环境变量，或 ONEVUE_E2E_ENV_FILE 指向工作区外的私有配置文件。GitHub 注入变量使用独立 ONEVUE_GITHUB_E2E_* 名称；非空 GitHub 值优先，否则回退本机配置。工作流不打印或上传凭据，保留非管理员账号隔离校验。

## 当前边界

用户确认本地已有配置，但尚未获得 Runner 实际加载证据。CI 队列状态不等于配置成功，当前仍 NOT_VERIFIED；不能宣称认证 E2E 已开始或通过。
