# 2026-12-17 权限审计继续推进（本地 E2E 配置接入）

## 1. 用户反馈与问题修正

用户明确指出认证 E2E 缺失参数已存在于本地配置。此前工作流在 Job 级别把 GitHub Actions Secrets / Variables 直接映射到同名 E2E_* 环境变量；当 GitHub 注入值为空时，会遮蔽 self-hosted Runner 进程原本继承的本地值。因此，“本机已有配置”与“GitHub Actions job 能读取配置”之间存在接入缺口，不能再简单要求用户重复配置相同凭据。

## 2. 前端 PR #551

- PR：https://github.com/jake1012wj/onevue-admin/pull/551
- 分支：fix/e2e-runner-local-config-fallback-20261217
- Base：main，SHA 929f625b52cb5a656e4eae3c303fa3619e555e7e
- 最新 HEAD：3dc8b7cb1fe33d6ed9cc1fcd159d601667627135
- PR 状态：Open / Draft / 未合并
- 比较结果：ahead 2 / behind 0
- 仅修改 .github/workflows/frontend-ci.yml：94 additions / 16 deletions。

## 3. 工作流改造

- GitHub 注入变量改名为 ONEVUE_GITHUB_E2E_*，不再直接覆盖 Runner 继承的 E2E_*。
- GitHub Secrets / Variables 有值时优先使用；为空时回退本机配置。
- 支持 Runner 服务进程已导出的 E2E_USERNAME、E2E_PASSWORD、E2E_PROXY_ORIGIN、E2E_NON_ADMIN_USERNAME、E2E_NON_ADMIN_PASSWORD。
- 支持 ONEVUE_E2E_ENV_FILE 指向工作区外的本机私有 env 文件；工作流在 runner 本机加载，且不输出、不上传文件或参数值。
- 主认证 E2E 和 AI Dev isolation E2E 均加入解析步骤。
- 非管理员账号隔离参数校验保留，不以 ADMIN 账号替代。
- 不修改认证/OAuth业务代码，不写死代理地址。

## 4. Runner 接入边界

本机文件存在不自动意味着 GitHub Actions Runner 服务能读取。文件方式要求 onevue-mac Runner 服务进程环境中设置 ONEVUE_E2E_ENV_FILE 指向现有私有配置文件，且文件位于 GITHUB_WORKSPACE 之外；如果 E2E_* 已由 Runner 服务进程导出，则无需文件指针。不得将凭据写入仓库、PR 评论、日志或聊天。

## 5. 验收

- 新 HEAD 3dc8b7cb1fe33d6ed9cc1fcd159d601667627135。
- 当前检查尚未发现该 SHA 对应的可核验 workflow run；CI/YAML 实际执行验收为 NOT_VERIFIED。
- PR 评论记录：7786763609。
- 未声称本地配置已被 Runner 成功读取；需以实际 job 中参数存在性预检通过及后续认证 E2E 真实执行为证据。
- PR 保持 Draft，不合并。

## 6. 后续推进

1. 跟踪 PR #551 workflow，先确认配置解析步骤无泄露、无路径错误。
2. 在 onevue-mac Runner 实际执行，验证本机私有配置可读取；只记录变量是否存在，不输出值。
3. 认证参数预检通过后，继续执行管理员和非管理员权限隔离 E2E。
4. 业务用例执行结果必须按真实测试汇总记录；跳过/未执行不计 PASS。
5. 与权限菜单审计主线并行，继续后端 PostgreSQL 双租户隔离、HTTP 授权和真实 MENU/BUTTON 快照对账。

## 总体结论

已将用户反馈转化为工作流改造 PR #551：GitHub 注入值不再遮蔽本地 E2E 配置，支持 Runner 环境变量和私有配置文件两种本地来源。当前尚未取得该 SHA 的 CI 与 Runner 实测证据，保持 NOT_VERIFIED，PR Draft。
