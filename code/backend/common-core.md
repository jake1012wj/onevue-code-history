# onevue-common-core：公共基础契约

- Maven 模块：onevue-common/onevue-common-core
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：GlobalResult.java blob fbf5fa54625e8a694d059a6ff6ad6694ef394368
- 状态：SOURCE_RECONCILED（基于当前源码文件树与代表类型核对）

## 功能范围

- 统一 API 响应 GlobalResult：数值状态码、业务 msgCode、国际化 message、data、timestamp、traceId。
- 统一 ResultCode、MessageConstant、GlobalConstant。
- 基础业务异常 BizException、参数错误码 ParamErrorCode、限流异常 RateLimitException。
- 登录身份 LoginUser、请求/语言上下文 GlobalRequest、RequestContext、LanguageContext。
- 签名工具 SignUtil。
- WebSocket 消息、状态、presence、ticket principal、撤销事件和确认协议。
- 通用注解 IgnoreResultWrapper 与基础枚举 BaseEnum。

## 使用约束

- 仅提供跨服务稳定类型，不承载业务表、业务 Repository 或产品策略。
- GlobalResult 的包装规则由 framework 的 GlobalResponseHandler 实现；SSE、文件流和显式 IgnoreResultWrapper 不得被错误包装。
- LoginUser/请求上下文不能被当作可由客户端自由覆盖的授权事实；租户身份必须由认证链可信注入。
- SignUtil 只提供签名基础工具，具体签名范围、时间戳、nonce 和重放保护由安全过滤器/调用协议约束。

## 验收

序列化兼容、ResultCode 映射、国际化、traceId、SSE/文件流排除、签名 canonicalization、WebSocket 撤销事件版本兼容。当前单元测试/Maven NOT_RUN。
