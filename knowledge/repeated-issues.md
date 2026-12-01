# 重复问题知识库

每条包含：现象、根因、固定修复、验证、首次/再次出现。

## 1. E2E spec 语法错误导致 No tests found

- 现象：Playwright 报 `SyntaxError` / `No tests found`。
- 根因：对象工厂结尾多写 `)`（`}))` 而非 `})`），或正则 `/#\\/.../` 双重转义。
- 固定修复：`npx playwright test --list <spec>` 必须先通过；正则用 `/#\/route$/`。
- 验证：`--list` exit 0，test count > 0。
- 出现：Frontend #290/#291/#292/#297 多次。

## 2. strict mode violation：同一文本命中多个元素

- 现象：`getByText('收藏')`、`工作流编排`、`创作版本管理`、执行 ID 命中 2–40 个元素。
- 根因：AntD 固定列克隆、tab 关闭按钮、表格执行 ID 与根节点 ID 重复、截断文本。
- 固定修复：row 范围定位 + `.first()`；按钮用 `/收\s*藏/`；tab 用 role；不要全局 `getByText`。
- 验证：单测单独跑 + 全 spec。
- 出现：Frontend #290–#298 多次。

## 3. AntD 两字按钮渲染空格

- 现象：按钮数量为 0，DOM 文本是 `收 藏`、`刷 新`。
- 根因：AntD 自动在 two-CN-char 按钮中插入空格。
- 固定修复：`getByRole('button', { name: /收\s*藏/ })` 或匹配完整 accessible name。
- 出现：Frontend #297、#295。

## 4. 表格 ID 截断导致 exact 文本失败

- 现象：`getByText('54000000', { exact: true })` 找不到；DOM 是 `54000000…`。
- 根因：页面用 `slice(0,8) + '…'`。
- 固定修复：非 exact + `.first()`，或断言 row 可见。
- 出现：Frontend #297。

## 5. 快照 checksum 使用原始 JSON 而非 canonical JSON

- 现象：恢复被 `SHA-256 校验失败` 阻断，预期节点错误不出现。
- 根因：product 先 canonicalize 再 hash，测试直接 hash 原始字符串。
- 固定修复：测试复用 `canonicalizeAiStudioSnapshotJson`，与 product 完全一致。
- 出现：Frontend #297 多处。

## 6. HTTP LAN 下 crypto.subtle 不可用

- 现象：restore 一直 loading，或报“不支持 SHA-256”。
- 根因：非安全上下文（LAN HTTP）没有 `crypto.subtle`。
- 固定修复：新增纯 JS SHA-256 fallback（`src/utils/sha256Hex.ts`），仅在 `crypto.subtle` 缺失时使用。
- 出现：Frontend #297。

## 7. 本地 Runner manifest 使用短 SHA / 错误 base / 错误分支名

- 现象：`NOT_RUN`，`preflight_error=current branch does not match manifest` 或 base 不是祖先。
- 根因：manifest 用 8 位 SHA、base 取错 main、本地分支名与 manifest 不一致。
- 固定修复：40 位 HEAD；base 用当前分支实际父 main；`git branch --show-current` 必须等于 manifest branch；必要时 `git checkout -B <branch> <sha>`。
- 出现：Frontend #296、#297。

## 8. 前端容器重建后 API 代理失效

- 现象：登录页“租户列表加载失败”，E2E 登录超时。
- 根因：`onevue-react` 容器丢失 `onevue-net` 和 `VITE_PROXY_TARGET=http://gateway:8080`。
- 固定修复：`docker run --network onevue-net -e VITE_PROXY_TARGET=http://gateway:8080 -p 3001:3001 onevue-react:dev`。
- 出现：2026-12-01 前端验收。

## 9. 扫描器把单分支错误当成仓库不完整

- 现象：Runner 证据存在但 `enqueued=false`，外部看不到任务。
- 根因：`ahead/behind`、`change_classification` 失败调用 `record_branch_scan_failure`，置 `scan_complete=false`。
- 固定修复：单分支失败只记 warning 并跳过；只有 fetch 失败阻塞。Ops commit `fbf5bf1`。
- 出现：Frontend #292/#293 首次扫描。

## 10. 证据 result.json 字段不完整

- 现象：扫描器/外部不识别 PASS/FAIL。
- 根因：手工写 result.json 缺少 runner/head/identity/checks 字段。
- 固定修复：只用本地 Runner 生成；手工证据必须含 `schema_version/runner.kind/head_sha/identity_stable/remote_ci_used/checks_*`。
- 出现：早期 ops 证据。

## 11. restore 在 HTTP LAN 下卡 loading

- 现象：点击恢复后按钮一直 loading，无 toast；E2E 超时。
- 根因：`crypto.subtle` 在非安全上下文不存在，旧代码只抛错/等待；测试环境为 LAN HTTP。
- 固定修复：`src/utils/sha256Hex.ts` 纯 JS fallback；`crypto.subtle` 缺失时同步计算。
- 验证：21 项 version-race E2E PASS，frontend main merge PASS。
