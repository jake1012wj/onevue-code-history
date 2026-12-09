# Gateway 认证版本过滤器单次下游执行修复记录（2026-12-09）

## 1. 本轮基线与发现

最新 Backend main：`f585369b9bd9fbbc5445d4b313637aadabbc8b3d`。

main 当前 `onevue-gateway/src/main/java/com/onevue/gateway/filter/AuthVersionFilter.java` 仍然在下游链后使用：

```java
.flatMap(valid -> {
    if (Boolean.TRUE.equals(valid)) {
        return chain.filter(exchange);
    }
    return Mono.error(...);
})
.switchIfEmpty(Mono.defer(() -> chain.filter(exchange)));
```

问题：`WebFilterChain.filter` 返回 `Mono<Void>`，正常完成即 empty。将 `switchIfEmpty` 放在包含下游链的 `Mono<Void>` 后面，会把下游正常完成误判为空认证上下文，导致 fallback 再次调用下游链。现有仅检查 AtomicBoolean=true 的测试无法识别调用两次。

## 2. 修复

新分支：`fix/gateway-auth-version-single-chain-20261209`

新 PR：[#1566](https://github.com/jake1012wj/onevue-webflux/pull/1566)

HEAD：`1234b65f28b5b2e3b5cb8cefbac0e6327d6f2beb`

提交：
- `ec138047074f05b69454ad7d9a975562293a2f7e`：认证版本判定与下游链执行分离。
- `1234b65f28b5b2e3b5cb8cefbac0e6327d6f2beb`：增加精确调用次数回归测试。

核心结构：
1. 将 SecurityContext/普通 API Token/Redis 比对收敛为 `Mono<Boolean> authValid`。
2. 无受管认证上下文使用 `defaultIfEmpty(true)`，不改变原有下游认证链。
3. 在 authValid 完成后统一执行 `chain.filter(exchange)`，不再对 `Mono<Void>` 使用 `switchIfEmpty`。
4. 缺少 userId/authVersion 或 Redis miss 返回 401；Redis 错误返回 503；无效认证路径不执行下游链。

## 3. 测试增强

`AuthVersionFilterTest` 使用 `AtomicInteger` 精确验证：
- 无受管认证上下文：下游调用次数恰好 1。
- Redis 版本匹配：下游调用次数恰好 1。
- 缺少 userId：下游调用次数 0。
- 缺少 authVersion：下游调用次数 0。
- Redis miss：下游调用次数 0。
- Redis 异常：返回 503，下游调用次数 0。

旧测试仅使用 AtomicBoolean，无法区分一次与多次调用；本次改为计数断言。

## 4. PR 与验收状态

- PR #1566：Open / Draft；HEAD `1234b65f28b5b2e3b5cb8cefbac0e6327d6f2beb`；base `f585369b9bd9fbbc5445d4b313637aadabbc8b3d)；Ahead 2 / Behind 0。
- PR #1566 workflow run `48121170217`：QUEUED；Jobs 尚未确认。
- Backend main push workflow run `48120500436`：PENDING；Jobs API 返回空。
- Maven、Gateway 单测、本地可信 Runner：NOT_RUN。
- PR #1564 已关闭且未合并；其 fail-closed 代码已在 main 的提交 `f585369b9bd9fbbc5445d4b313637aadabbc8b3d` 中出现，但重复执行缺陷仍存在，因此另建 PR #1566。
- PR #1565 仍 Open / Draft；只包含 V290 测试名称与注释的两处修正。main 相对原分支已有新提交，必须以最新 main 比较后决定是否重基线；不能把旧分支 mergeable 状态视为验收。

## 5. 安全边界

本 PR 只修复 Gateway 过滤器单次执行：
- 不更改普通 API JWT audience。
- 不放宽 File delegated Token 校验。
- 不引入数据库回源。
- 不实现 V290 Outbox Worker 或 Redis CAS。
- 不改变 V290 user-global auth_version 语义。
- 不代表授权写入端 auth_version + Outbox 同事务闭环完成。

## 6. 后续门禁

1. 运行 Gateway 模块 Maven 测试和相关安全测试。
2. 本地可信 Runner 记录完整 SHA、命令、exit code、测试数、失败详情和日志路径。
3. 检查公开路径、普通 API JWT、File delegated Token 的 Gateway 路由边界。
4. 只有真实测试 PASS 且安全评审通过后，才考虑退出 Draft。
