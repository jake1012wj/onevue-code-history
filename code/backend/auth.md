# onevue-auth：认证、会话与身份服务

- Maven 模块：onevue-auth
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：AuthController.java blob c3a42ba94fba0e1d8fc70f2ac9edb20092b38fc3；BffSessionService.java blob a669afecee2fc980ea529a6ca14ab2b331c4cc79
- 状态：SOURCE_RECONCILED（主要功能包与入口已核对；逐端点权限矩阵仍需补齐）

## 功能范围

- 用户名/密码认证、租户选择、Token/JWT 签发与 JWKS 公钥发布。
- BFF 登录会话、Cookie、CSRF token、会话续期/撤销、内部会话校验和 WebSocket ticket。
- MFA：TOTP 注册/验证、恢复码、挑战、策略引擎、管理员重置和审计。
- 密码重置、登录失败限流、客户端 IP 解析、认证事件审计和 Auth Version 撤销。
- 第三方登录：WeChat、Alipay、CAS；移动端登录入口。
- AI Studio 资产 Grant 的认证侧授权入口。
- 内部 metrics/session endpoints。

## 安全边界

- 旧 POST /auth/login 是过渡 Bearer 登录入口；MFA 开启时 fail closed，正式前端走 BFF /auth/session/login，不得回退 legacy 登录。
- BFF 会话 Cookie、CSRF、SameSite、Origin、Token rotation 和 revoke 必须作为整体验收；只测 Token 签发不够。
- 登录限流、MFA 策略、租户选择、认证版本与审计要在失败/异常路径同样验证。
- 第三方 OAuth state/redirect URI/nonce 必须绑定并校验；Secret 不进入响应和日志。

## 关键源码包

audit、bff、cas、alipay、mfa、mobile、controller、login、service、ratelimit、oauth、token。

## 验收

BFF 登录/登出/刷新/CSRF、MFA challenge/recovery、JWT/JWKS、租户隔离、Auth Version 撤销、登录限流、OAuth state、第三方回调、审计和 WebSocket ticket。当前本地 Maven/安全集成 NOT_RUN。
