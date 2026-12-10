# BFF 关闭时管理服务仍无条件调用 Session 撤销端点

日期：2026-12-10

## 风险定位

Auth 服务的 `InternalSessionController` 通过 `@ConditionalOnProperty(name = "onevue.auth.bff.enabled", havingValue = "true")` 注册；Auth 的 `application.yml` 默认 `ONEVUE_AUTH_BFF_ENABLED=false`。

但 system 服务的 `AuthSessionRevoker` 原先是无条件 `@Component`，角色权限变更、用户安全操作调用 SessionRevoker 时仍会 DELETE `/internal/session/user/{userId}`。BFF 关闭时 Auth 端点不存在，远程调用会 404 并转换成 `ADMIN-SESSION-REVOKE-FAILED`，使不使用 Cookie Session 的环境也可能因为撤销端点缺失而失败。

这属于静态配置与装配链路推导，未在实际部署环境复现。当前 Nacos/环境变量覆盖状态仍需部署侧核实。

## 修复

分支：`fix/system-bff-session-revoker-conditional`

HEAD：`d36f9a64969b6610c779e032739394bf26d14833`

- `AuthSessionRevoker` 仅在 `onevue.auth.bff.enabled=true` 时注册。
- 新增 `DisabledBffSessionRevoker`，在 BFF=false 或开关缺失时提供无操作实现；此时 Auth 不会创建 Cookie Session，也不会注册内部撤销端点。
- system `application.yml` 显式读取与 Auth 相同的 `ONEVUE_AUTH_BFF_ENABLED`，默认 false，确保两服务使用同一开关。
- 新增 `DisabledBffSessionRevokerTest`，通过真实 `AnnotationConfigApplicationContext` 验证 false、true、missing 三种配置下始终只有一个 SessionRevoker Bean，且类型正确。

## 验收

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- Compare：ahead 5 / behind 0。
- exact-head Push workflow：0。
- Maven/单测：NOT_RUN。
- 本地/Nacos 实际 BFF 开关：NOT_VERIFIED。
- 未创建 PR、未合并、未部署。

## 后续

1. 运行 `DisabledBffSessionRevokerTest` 和 `AuthSessionRevokerTest`。
2. 检查所有部署环境中 Auth 与 system 的 `ONEVUE_AUTH_BFF_ENABLED` 是否一致。
3. BFF=true 时执行 system -> auth 内部 DELETE 的真实联调；BFF=false 时验证权限变更不调用内部端点。
4. 持续推进 Cookie Session 持久化撤销补偿队列，解决进程崩溃/远程超时后的最终一致性。
