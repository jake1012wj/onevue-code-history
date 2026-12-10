## 2026-12-10：Session generation fencing 设计前置复核

重新读取当前 Backend main（`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`）：

- `AuthSession` 是 Java record，当前有 `version`，没有 user-level `generation` 字段。
- `touch()`、`withInternalJwt()`、`withAuthLevel()` 都保留旧 `version`；`withVersion()` 才显式修改。
- `AuthSessionStore` 仍只有 `save/find/delete/deleteAllByUserId/findAll`，没有 CREATE-if-absent、CAS UPDATE、generation fencing 的 API。
- 因此不能把当前 `version` 误当作用户级撤权 generation；它只能作为 session 版本候选。
- 在引入 generation 时必须处理 Redis 旧 JSON Session 的反序列化兼容：旧记录没有 generation 字段时的缺省策略、用户 generation key 首次初始化、撤权时 generation 先行推进，以及旧会话读取时 fail-closed。
- 五个 `sessionStore.save()` 写入点必须一起迁移；不能只修 refresh。
- 生产 Redis mode（standalone/sentinel/cluster）尚未通过 Nacos/env 证实。Cluster 下跨 slot Lua 不可直接用；在 key slot 方案和部署拓扑确认前，不提交 Redis 多 key 原子脚本。

建议 API 设计方向（尚未实施）：
1. `createIfGenerationMatches(session, expectedGeneration)`
2. `compareAndSet(session, expectedGeneration, expectedSessionVersion)`
3. `advanceGenerationAndRevoke(userId)`
4. `find` 对比 Session generation 与当前用户 generation，不一致即拒绝。
5. MFA rotate 的新 session 创建与旧 session 删除按 generation fence 设计，不允许旧 session 删除失败造成授权复活。

当前状态：静态审查；未修改 Session 产品代码；未运行 Redis 并发复现；生产拓扑 NOT_VERIFIED。
