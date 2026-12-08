# Ops 认证脚本注释中文化与验收日志缺失

## 变更信息

- 仓库：`jake1012wj/onevue-ops`
- PR：[#123](https://github.com/jake1012wj/onevue-ops/pull/123)
- 分支：`docs/comment-localization-ops-auth-smoke-20261207`
- 基线 main：`a229c32fd8f1c0a03870f9cc4e0e7815b70e5802`
- 代码 HEAD：`8d496afdf55dbca4222f0ae70d62bcf59865d8eb`
- 合并提交：`1253c39525292d837fe67be80dc524be1537511d`
- 最终文件差异：`scripts/restart-auth.sh`，3 行英文自然语言注释替换为中文；执行语句、环境变量和日志输出不变。
- PR 状态：CLOSED / MERGED。

## 中文化范围

- 将本地认证服务 MFA 关闭与健康检查说明翻译为中文。
- 将优先重启容器、避免误杀 Docker 端口转发进程的说明翻译为中文。
- `scripts/security-smoke.sh` 在该 PR 基线中已是中文注释，与 main 一致，不计入本次最终差异。
- 保留 shebang、环境变量、命令、服务名、协议字段、日志文本和执行语句原样。

## 精确验收证据

- Hosted Run #1450 / ID `47800601723`：`failure`。
- 以下四个 Job 均 `completed / failure`：
  - Python unit tests：`146565378608`
  - Compile Python sources：`146565379016`
  - Validate JSON schemas：`146565379058`
  - Bash deployment script regression：`146565379106`
- Jobs API 可读取 Job 状态，但 `steps=[]`；四个 Job 的日志下载均返回 HTTP 404 / `BlobNotFound`。
- 失败命令、退出码、测试数量、堆栈和根因均为 `NOT_VERIFIED`。
- 不得将 CI failure 归因于本次注释文本变更。
- Shell 语法、Python 编译、单元测试、JSON Schema、部署脚本回归、认证服务重启、Local Runner：`NOT_RUN`。

## 工程结论与后续

1. 注释中文化与行为修改分离；本 PR 只改注释。
2. Ops Hosted CI 日志不可读是独立的验收基础设施问题，需要修复 Job 日志保留/下载链路。
3. 重新执行失败检查时必须保留原始步骤输出、命令、退出码、测试统计和日志路径。
4. 不因当前 CI failure 直接回滚注释变更，也不在根因未核实时宣称脚本本身失败。
5. PR 已合并，但行为验收仍未执行；不能把合并状态标记为验收通过。

## 2026-12-07 合并状态更新

GitHub 确认 PR #123 于 2026-12-07T10:48:47Z 合并，合并提交为 `1253c39525292d837fe67be80dc524be1537511d`。PR 的代码 HEAD 是 `8d496afdf55dbca4222f0ae70d62bcf59865d8eb`。CI 失败根因仍未验证，本地检查与 Local Runner 仍未执行。
