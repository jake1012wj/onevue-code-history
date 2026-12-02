# SSO 应用管理

- feature_key: `security.sso-applications`
- route key: `ssoApps`
- component: `SsoAppsPage`
- menu path / label / permission: UNKNOWN (route is registered; menu seed must be reconciled)
- status: ROUTE_REGISTERED_MENU_UNVERIFIED

## 目标
管理单点登录应用的客户端标识、回调地址、协议和授权范围。

## 安全约束
回调地址严格 allowlist；client secret 仅创建时展示一次并安全存储；不得允许开放重定向或未授权跨租户客户端。

## 验收
应用 CRUD、redirect URI 校验、协议/作用域、密钥轮换、禁用、审计和租户隔离。
## 待核实
菜单路径、权限码、SAML/OIDC 能力、密钥存储、API 和当前页面行为。
