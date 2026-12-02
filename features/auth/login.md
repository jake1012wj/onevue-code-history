# 登录与会话入口

- feature_key: `auth.login`
- module: `auth`
- status: IMPLEMENTED (README-documented; route and API variants require source reconciliation)
- menu_key: NONE (public entry, not authenticated sidebar menu)
- route/component: UNKNOWN
- source: `jake1012wj/onevue-admin/README.md`
- source commit SHA: NOT_VERIFIED

## 目标与边界
提供登录和会话建立入口；登录页中的手机/二维码演示能力不得误写为已完成真实认证能力。

## 页面能力（已知）
- 账号登录：先选择租户再登录
- 手机登录：演示页，明确未开放
- 二维码登录：演示环境支持刷新二维码，不完成真实扫码登录
- 中英文切换、浅色/深色背景切换
- BFF 模式下支持 HttpOnly 会话 Cookie、CSRF、会话恢复、MFA 验证、恢复码登录及绑定流程；是否为当前部署启用需读取环境配置

## API（README 已记录）
- `GET /auth/tenants`：公开租户列表
- `POST /auth/login`：legacy 登录，输入 username/password/tenantId，返回 token 与租户/成员角色
- BFF：`/auth/session/login`、`/auth/session/me`、`/auth/session/refresh`；精确 DTO/CSRF 契约待核实

## 安全边界
- legacy Bearer 与 BFF HttpOnly Cookie 是不同会话模式；不得混用 CSRF 假设
- BFF 写请求发送 `X-CSRF-Token`
- MFA 未完成的会话必须进入验证流程
- 管理员 MFA 重置需 step-up TOTP、权限与审计，且撤销目标会话

## 验收
租户列表、账号登录、租户选择、登录失败提示、会话恢复、CSRF、MFA 绑定/验证/恢复码、退出/过期、跨租户拒绝。手机/二维码真实认证仍按未开放处理。

## 待核实
当前启用模式、具体前端 route/component、登录接口完整错误契约、Cookie 属性、MFA 开关和租户切换行为。
