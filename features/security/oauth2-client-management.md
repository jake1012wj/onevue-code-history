# OAuth2 客户端管理

- feature_key: `security.oauth2-client-management`
- route key: `oauth2Clients`
- component: `OAuth2ClientsPage`
- menu path / label / permission: UNKNOWN (route is registered; menu seed must be reconciled)
- status: ROUTE_REGISTERED_MENU_UNVERIFIED

## 目标
管理 OAuth2 client、redirect URI、grant types、scopes、PKCE 和客户端状态。

## 安全约束
优先 PKCE；redirect URI 精确匹配；secret 哈希/加密存储；授权码一次性且短时有效；不能将 client 管理权限等同于用户登录权限。

## 验收
client CRUD、grant type 白名单、scope 校验、PKCE、redirect URI 拒绝、secret 轮换、禁用、审计和租户隔离。
## 待核实
当前 grant types、client authentication、secret 生成/轮换、API 和菜单授权。
