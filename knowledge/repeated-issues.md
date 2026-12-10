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


## 12. 同一功能重复验收必须复用历史结论，不得从零重复跑

- 现象：同一业务契约在不同 PR、分支、模型会话或多个修复轮次中反复执行完整验收；每轮重复跑已稳定通过且未受代码影响的相同套件，报告散落且无法区分新增覆盖。
- 根因：验收按 PR/会话组织，而不是按“功能契约 + 验收维度”建立长期索引；没有把历史 PASS、FAIL、NOT_RUN 与当前 HEAD 的适用边界关联起来。
- 固定修复：
  1. 以 feature_key（稳定业务能力标识）和 suite_key（验收维度/测试集）归档，不以 PR 号作为知识主键。
  2. 每次运行仍必须记录 repository、branch、full HEAD、base SHA、suite/command、runner、时间、exit code、结果和原始证据位置。
  3. 同一 feature_key + suite_key 的多次运行汇总为一条历史链：保留首次基线、每次失败、根因确认、修复提交、最后一次 PASS；失败不能被后续 PASS 覆盖删除。
  4. 当前 HEAD 与历史 PASS 不同，先比较该 suite 的代码依赖路径、契约/API、数据库迁移、配置、测试 fixture 和运行环境是否变化。只有能证明影响面不变时，历史 PASS 才可标记为“可复用的历史证据”；它不能伪装成当前 HEAD 的精确验收 PASS。
  5. 复验范围分三级：REUSE（无相关变更且依赖/环境稳定，引用历史证据）；TARGETED（相关实现/契约有变化，只跑受影响的回归集）；FULL（接口/数据模型/权限/并发/迁移/跨层链路变化，或曾有未解决 FAIL，执行完整必需集）。
  6. 新失败只重跑失败用例和共享根因组；修复后先跑窄复现，再跑受影响回归集。不得重复运行已 PASS 且无受影响的套件来制造“进度”。
  7. 历史证据若 SHA 不同必须标 STALE_FOR_CURRENT_HEAD，可作为知识但不可作为当前版本验收；缺少精确 SHA、原始日志或必需用例计数则标 NOT_VERIFIED/NOT_RUN。
  8. 同一失败两次后必须升级根因分析；禁止无条件重复同一命令。记录“本次为何需要复验”与“为何未复验其他 suite”。
- 验证：每个功能历史页必须能回答：上次 PASS 的精确 SHA、之后影响该 suite 的代码变更、当前选择 REUSE/TARGETED/FULL 的理由、实际运行命令/证据、仍未覆盖项。
- 出现：OneVue 多轮 Frontend #290–#300、Backend #1077–#1088、AI Dev #1106/#1107 验收和分支基线刷新过程中暴露；本条自 2026-12-02 起作为统一规则。


## 13. Java 源码中误写字面转义换行导致编译失败

- 现象：Maven 在 Java 源码表达式处报告 `illegal character: '\\'`、`not a statement`、`';' expected`；单测与 PostgreSQL IT 均在编译阶段失败。
- 根因：把用于表达换行的两个字符 `\\n` 写入 Java 源码，而不是实际换行；代码生成/文本替换可能把预期的源码换行再次转义。
- 固定修复：先读取精确分支 SHA 的原始源码；把字面 `\\n` 替换为真实换行；提交后重新读取新 SHA 的源文件确认，再运行目标类编译/测试。不要把编译失败归类为测试断言失败。
- 验证：必须在修复后精确 HEAD 上确认源码行已分开，先跑 focused compile + verifier test，再跑受影响的 Maven unit/IT。
- 出现：Backend PR #1114，旧 SHA `73bb25722b7882c3320154b433338d1cd7cd1e1f`；修复提交 `f15093372b1429eb3a9d81f4b4f08d232a0f0985`，新 SHA 的验收尚待执行。


## 14. React route consolidation leaves stale component/path/static-nav references

- 现象：删除/合并某个 `AdminRoute` key 后，TypeScript build 仍报该 key 不属于 `AdminRoute`；或旧页面仍通过静态侧边栏显示。
- 根因：React 菜单/路由并非单一映射。必须同步检查 `routes.ts` 的 union + canonical ROUTES + LEGACY_ROUTE_ALIASES、`AdminLayout.tsx` 的组件映射、路径映射、静态 fallback nav entries、ROUTE_LOADERS/lazy imports，以及动态数据库菜单。
- 固定修复：先保留旧 hash 作为 alias 指向新 canonical route；把旧 component/path 映射到新 route；移除旧静态 nav entry 和 route loader；数据库迁移隐藏旧菜单但保留授权审计；E2E 同时覆盖旧 hash 兼容和用户菜单不可见。
- 验收：TypeScript + Vite build、ESLint、菜单布局/权限 E2E、数据库 Flyway migration IT。
- 出现：AI Studio Ollama 菜单合并，Frontend PR #310 initial HEAD `24d3a85...`；修复 commit `eb90e1f225d41b2a1874b0a7e51857b8e63e7a00`。


## 15. AI Dev 详情表遗漏分页

- 现象：主列表均有分页，但某个详情弹窗/嵌套表使用 `pagination={false}`，数据量增长后无法翻页。
- 固定修复：全仓扫描所有 AI Dev `<Table>`；统一使用 `AI_DEV_TABLE_PAGINATION`（10/20/50/100 + 总数），保留必要的 `scroll.x/y`；不要因“通常只有少量记录”关闭分页。
- 验收：源码无未解释的 `pagination={false}`；TEST_DESIGN 用例详情 E2E 验证分页控件；八个 canonical route E2E 验证内容区垂直滚动。
- 出现：Frontend PR #311，`AiDevWorkbenchPage.tsx` TEST_DESIGN selected test-case table。


## 16. Scroll E2E 选中隐藏的 Ant Design tab pane

- 现象：页面上存在 `.p-6` 容器，但 Playwright `locator('.p-6').first()` 命中隐藏的 TabPane，`toBeVisible()` 超时。
- 固定修复：多 Tab 页面使用可见性限定选择器（如 `.p-6:visible`），并在断言消息中附 route key；不要假设 DOM 第一个匹配项就是当前可见页。
- 验收：逐个 canonical route 导航后，验证当前可见滚动容器高度大于 0 且 `overflow-y` 为 auto/scroll。
- 出现：Frontend PR #311 scroll E2E，修复 commit `f7a5c055c9aa64fed2c2e0693792306f9d36e77a`。


## 17. HMAC test fixture must match verifier domain separator bytes exactly

- 现象：服务级签名报告看似字段和密钥均匹配，但 verifier 返回 empty，或测试源码无法编译。
- 根因：测试 helper 自行复制 HMAC 规范时可能遗漏 `java.util.Map` import，或把 domain separator 的换行误写成两个字面字符 `\\n`。Verifier V2 使用 UTF-8 字节 `ONEVUE_AI_DEV_TEST_EXECUTION_RESULT_V2` 后接单个 LF (`0x0A`)，不是反斜杠和字母 n。
- 固定修复：优先复用 verifier 暴露的 canonicalization/signing test helper；若 helper 不可见，逐字节对照 `DOMAIN`、排序后的 unsigned JSON、HmacSHA256 输入；测试 fixture 要编译并检查最终源码字节，避免二次转义。
- 验收：focused compile + verifier unit + 服务级签名 PASS/FAIL PostgreSQL IT；仅 CI PASS 不替代本地 PostgreSQL 验收。
- 出现：Backend PR #1119，错误 fixture HEAD `0473d83bd29da6c3f9697e9121e0b117481b727a`，修复提交 `d87c7e3f4ea3776c3466715d8415e569674bbb2f`，等待验收。


## 18. ComfyUI workflow must bind exactly one uploaded input placeholder

- 现象：API workflow graph 中有多个 `__ONEVUE_INPUT_FILENAME__`，或除了 `LoadImage.inputs.image` 外其他节点字段也引用该 placeholder。
- 风险：上传输入文件可能被注入到多个节点/字段，workflow 意图不明确，mock 结果也无法证明目标输入节点唯一。
- 固定修复：在提交 `POST /prompt` 前，要求 placeholder 总出现次数恰好为 1，且恰好对应一个 `LoadImage.inputs.image`。否则 fail closed。
- 验收：重复 LoadImage placeholder、合法 LoadImage + 非法 SaveImage 字段、无 placeholder、正确单节点绑定；再独立执行 live ComfyUI workflow。
- 出现：Ops PR #78，head `859b853304415776b26c901dae1ace1d2c73567f`，CI `46813672511` 运行中；本地/Live NOT_RUN。


## 19. AI Studio E2E shared login hook timed out before feature assertion

- 现象：AI Studio Wan precision E2E 在 `beforeEach` 等待 `POST /auth/session/login` 响应 120 秒超时；测试体没有执行到精度行为断言。
- 已知事实：同一 job 的其他 AI Studio suites（quick T2I/I2I、image editor round-trip、Wan scheduler 其余用例、video retry）有 16 项通过、5 项 skip；AI Dev isolation E2E 通过。失败点是登录响应等待，不是明确的精度断言失败。
- 暂定分类：集成环境认证请求/后端可用性超时；尚未证明为产品缺陷。先重跑失败 job；若可复现，再抓取 Playwright trace / proxy/backend 日志并定位登录 API 请求。禁止直接延长超时或在测试中吞掉登录失败。
- 验收：相同 exact SHA 重跑结果；若复现，检查 request 是否发出、HTTP 状态/响应、代理链路及认证服务日志；修复后只重跑受影响 AI Studio E2E suite。
- 出现：Frontend main `d689ffa9e9715030f80ac878710caa039997a121`, Actions run `46811756506`, failed job `143224079770`; 单 job rerun 已请求，待结果。


## 20. AI Studio missing input asset E2E expects an obsolete generic error code

- 现象：Frontend main `d689ffa9e9715030f80ac878710caa039997a121` 的 AI Studio image editor E2E 收到 HTTP 400，`msgCode=AI_STUDIO_INPUT_ASSET_UNAVAILABLE`，但断言仍要求 `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`。
- 测试目标是验证缺失输入资产被拒绝、提示用户且不创建 execution。当前响应码更具体地描述输入资产不可用；历史本地验收中的泛化 model dependency code 属于旧接口行为。
- 修复：将断言更新为专用 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`，不删除 HTTP 400、toast 和 no-execution 断言。不要通过放宽为任意错误码掩盖行为变化。
- 出现：Frontend workflow `46811756506` attempt 2，AI Studio batch 9 passed / 1 skipped / 1 failed；Frontend PR #312 exact HEAD `00937e7164b7fba4351555230e833460f3b95ab8`，CI `46814690570` pending/in progress。


## 21. ComfyUI single-input placeholder guard must validate original graph location

- The previous post-substitution check could accept an invalid graph if LoadImage.inputs.image already equalled the generated filename and the only placeholder occurred in SaveImage.filename_prefix or LoadImage.mask.
- Fix by counting placeholder occurrences in the original graph and requiring exactly one occurrence at exactly one LoadImage.inputs.image before replacement.
- Regression cases: literal LoadImage filename + placeholder in SaveImage; literal LoadImage filename + placeholder in LoadImage.mask.
- Ops PR #79 exact HEAD `6458331b6db86c46f837821be4b887416bed622a`; CI `46814973342` Python tests/compile/JSON Schema PASS; local/live ComfyUI NOT_RUN.


## 22. Missing-asset E2E is masked by model dependency preflight in shared environment

- Attempting to expect `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` failed on exact PR CI: HTTP 400 returned `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`.
- The existing main assertion and exact-head observed response agree. The shared E2E model/provider is not ready, so preflight returns before dedicated asset validation.
- Corrected PR #312 to assert the exact preflight code, preserving no-execution and user-visible error assertions.
- Dedicated missing-asset validation remains NOT_VERIFIED until tested with a ready provider/model fixture.


## 2026-12-02 — AI Studio missing-asset issue #20 correction

- 更早条目 #20 中“将断言更新为 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`”的结论已被精确 CI 结果推翻，不再作为当前修复指引。
- Frontend PR #312 exact HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50` 的共享 fixture 实际先触发 `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`；因此该 fixture 只能验收依赖 preflight 的错误提示和 no-execution，不证明缺失资产专用分支。
- 固定策略：分开维护两类测试：provider/model 未就绪时断言依赖 preflight；provider/model ready 时再独立构造缺失输入资产，断言 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`。禁止混用两种前置条件或放宽成任意错误码。


## 23. PR merge does not imply mainline acceptance completed

- 现象：PR 已合并，但 PR workflow 尚未结束或 merge push workflow 被取消，文档/汇报容易将“merged”误写成“验收 PASS”。
- 固定规则：分别记录 PR state、merge commit、PR exact-head workflow、main push workflow、本地验收和真实端到端验收；任一项缺失独立标记 NOT_RUN / PENDING / CANCELLED。PR exact-head PASS 不自动覆盖 merge commit SHA。
- 本轮实例：Frontend #312 PR exact-head workflow 全 PASS；main push run `46816504830` QUEUED。Backend #1120 已合并，但 run `46816321792` CANCELLED，main run `46816529810` PENDING。


## 24. Playwright auth response timeout inside long authenticated E2E suites

- Observation (Frontend main push run `46816504830`, job `143239959774`, HEAD `25f149102f499036f5c44096c3239f5298bfa1b3`): AI Dev navigation suite completed 21 passed / 2 skipped. Proposal/request race suite reported 14 passed / 1 skipped / 1 failed; the failed case `closing the proposal dialog invalidates a pending revocation transition` timed out waiting for `POST /auth/session/login` at test setup before reaching its business assertions. The immediately following test cases proceeded, so this is currently an intermittent login/preflight failure, not yet a reproduced proposal-state regression.
- Rule: inspect response/request/console/network evidence before changing product code; rerun only the failed job after the containing workflow completes. Do not classify the suite as PASS based on the other 14 tests. If the retry reproduces, isolate shared auth setup, session/rate limiting and fixture teardown; prefer one shared authenticated context or explicit per-test diagnostics only if compatible with test isolation.

## 23. AntD 下拉项在视口外导致 click 超时

- 现象：locator 已解析到选项，仍报 `element is outside of the viewport`。
- 根因：720p 验收视口中 AntD Select 下拉超出可点击区域。
- 固定修复：选项用 `evaluate((el) => (el as HTMLElement).click())`；必要时提前滚动/键盘选择。详见 `knowledge/e2e-acceptance-failure-catalog.md#a3`。
- 出现：Frontend #330/#331/#333/#335。

## 24. describe 提前闭合导致 beforeEach 未执行

- 现象：页面 `about:blank#/...`、body 为空、登录未发生。
- 根因：新增 test 落在 describe 外（文件中间多一个 `})`）。
- 固定修复：`npx playwright test --list <spec>` 校验数量/层级；确保文件末尾只关闭一次 describe。详见 catalog B1。
- 出现：Frontend #328。

## 25. page.route 嵌套括号不平衡导致 No tests found

- 现象：`SyntaxError: Unexpected token` / `'}' expected` / `No tests found`。
- 根因：`route.fulfill({...})`、三元表达式、箭头函数闭合数量错误。
- 固定修复：先用 TypeScript parser 检查 `parseDiagnostics`，再 `--list`；不要直接跑 E2E。详见 catalog B2。
- 出现：Frontend #335。

## 26. 表格 ID 截断与隐藏 modal 的 strict violation

- 现象：`getByText(fullId)` 不可见；`ant-modal-close` 命中 2–3 个。
- 根因：列省略号、AntD 关闭后 DOM 保留、固定列克隆。
- 固定修复：用 row/workflowId 定位；关闭按钮用 `.ant-modal-close:visible`；状态标签用 `.first()`。详见 catalog A5/A6。
- 出现：Frontend #332/#335/#337。

## 27. AI Dev 要求分析 provider 不可达

- 现象：analyze 返回 409→503；日志为 `No enabled model provider` 或 `provider endpoint is unavailable`。
- 根因：租户未配置 provider；Ollama 仅监听 IPv6，容器 HTTP 路径不可达。
- 固定修复：配置 OLLAMA provider 并重启；验收前做容器内 HTTP 探测，不能只看宿主 curl。详见 catalog C1/C2。
- 出现：Frontend #331。


## 28. AI Dev model request inherits 15-second generic Axios timeout

- 现象：需求分析/计划生成等本地模型请求在 Playwright 等待 180 秒前，浏览器端请求可能已被 Axios 主动终止，用户界面表现为模型请求卡住或提前失败。
- 根因：`src/api/http.ts` 全局 Axios timeout 为 15,000ms；模型推理 API 未设置单独 timeout。Playwright 的 `waitForResponse` 时限不会覆盖 Axios 客户端超时。
- 固定修复：只给模型推理端点设置独立 timeout（当前 180,000ms），普通 CRUD 保留 15,000ms；E2E 等待略长于客户端 timeout（当前 185,000ms），并记录 request 发出与 requestfailed。
- 验收：typecheck、lint、build、Playwright --list；AI Dev 容器内部 Provider HTTP 探测；完整真实模型推理 E2E。仅代码修复不能标记 PASS。
- 首次发现：Frontend #354 遗留缺陷，2026-12-04 在继任 PR #357 修复。


## 29. AI 配置菜单/API 已统一但服务代码与数据所有权仍跨模块

- 现象：前端已出现 AI 配置独立目录和六个子菜单，共享 API 也使用 /ai/v1/config/*；但 MCP Server、Plugin、Vector 等 Controller/Service/表仍位于 onevue-ai-dev，ComfyUI 运行时仍属于 onevue-ai-studio。文档若只看菜单或 API 容易误报“AI Configuration 已完全解耦”。
- 根因：导航拆分、API alias、应用服务迁移、数据库所有权迁移是不同阶段；前两项完成不能证明后两项完成。
- 固定修复：每个 feature contract 必须分别记录 menu/route、controller/service 所在 Maven module、数据表/schema 所属域、稳定 Port/API、物理数据库部署状态和真实验收证据。只有源码与部署证据均满足时才更新为 COMPLETE。
- 禁止项：不得以共享路径、页面菜单或接口权限迁移代替服务/数据库迁移；不得让 Core/Chat/Studio/Dev 直接依赖 Config 实现包；不得跨域 FK/JOIN/Repository/Entity。
- 验收：逐个迁移 Provider/MCP/Plugin/Vector 服务与存储，验证独立 schema/Flyway/DB roles、跨域访问边界、租户隔离和回滚；ComfyUI 继续归 Studio 运行时，仅配置入口归 AI Configuration。
- 出现：Backend main 964229da7c01119952fe0f4b7b44790997cbb01d、Frontend main 35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312；V269 菜单拆分和 onevue-ai-config Provider adapter 已存在，MCP/Plugin/Vector 服务仍位于 onevue-ai-dev。


## 23. 授权撤权验收重复执行：按层次复用，不重复跑已覆盖状态机

- 现象：每轮授权重构都重新跑 Outbox claim/retry/fencing、Producer 参数边界、Mock 事务代理测试，却没有覆盖真正新增的授权关系 + auth_version + Outbox 原子性。
- 根因：将同一领域的不同验收层混为一个“Outbox 验收”，没有按 suite_key 区分状态机、Producer 单测、事务代理、真实业务事务、Redis Worker 和 Gateway JWT。
- 固定复用策略：
  1. authz.outbox.postgres-state-machine：只在 Outbox Repository/SQL 状态机、租约、token fencing、claim/retry/terminal transition、migration 或 PostgreSQL fixture 变化时重跑。当前已有 PostgreSQL IT 源码覆盖 claim/fencing/retry/reclaim/delivery/terminal immutability；本轮未运行，不将其升级为 PASS。
  2. authz.outbox.producer-unit：只在 Producer 参数校验、事件类型、用户版本 bump/insert 编排变化时重跑。当前参数边界单测已存在；本轮未运行。
  3. authz.authorization.transaction-proxy：只在 RoleService/AdminService 事务注解、事务管理器、传播边界或代理调用方式变化时重跑。Mock rollback 测试不能替代 PostgreSQL。
  4. authz.authorization.postgres-atomicity：独立新 suite，覆盖真实授权关系 + user.auth_version + Outbox 同事务成功/失败回滚、批量回滚、外层事务 join、并发。当前为 NOT_RUN/NOT_VERIFIED；不能用前 3 个 suite 的结果替代。
  5. authz.outbox.redis-worker-recovery：复用 Worker Mockito ACK failure 单测与 PostgreSQL Repository 状态机 IT；仅新增真实 PostgreSQL + Redis + Worker 组合、崩溃/不确定 ACK 提交/租约重领场景。
  6. authz.gateway.jwt-revocation：只在 Gateway AuthVersionFilter/JWT claims/Redis 投影/fail-closed 变化时执行；必须真实证明旧 JWT 被拒绝，不能由 Outbox 单测替代。
  7. authz.session.core-isolation：与 AI lease/Auth BFF session 独立 suite；复用现有 Controller mock 测试历史，不重复跑未变化的 Controller 编排；只有 Auth session store、AI lease、Bean/TransactionManager/Reactor Context、Redis namespace 或 cleanup 变化时才做真实 Redis+PG+Gateway E2E。
- 2026-12-10 当前判断：本轮只做源码静态复核，未运行以上任何测试。历史测试源码存在不等于历史 PASS；精确 SHA/命令/日志缺失的状态保持 NOT_RUN/NOT_VERIFIED。
- 出现：2026-12-10 Backend #1559、#1586、#1587 和 Code History AuthVersion acceptance review。


## 30. BFF 续期不能给旧权限快照盖上新 authVersion

- 现象：BFF 登录成功，但用户授权版本升高后，me 自动续期、refresh 或 MFA step-up 重签的内部 JWT 被 Gateway 拒绝；仅补 authVersion 字段后又可能产生旧权限快照配新版本的风险。
- 根因：AuthSession 只有 session.version，没有 DB authVersion；BffSessionService.toAuthContext 由会话缓存重建用户上下文，遗漏 authVersion；TokenServiceImpl 对 null 默认签发 1。会话 roles/permissions 也可能已过期。
- 固定修复：每次 BFF 内部 JWT 重签都通过 AuthService.authenticateExternal(userId, tenantId) 重新加载当前用户状态、成员关系、roles、permissions、DB authVersion；以该新鲜上下文签发并同步更新会话授权快照，同时保留 MFA 状态/会话生命周期。不得把最新 authVersion 与旧 roles/permissions 拼接。
- Mobile 签发还必须确保 Redis authVersion 投影已单调推进到认证上下文版本；缺 key 时不能靠默认值或 fail-open 绕过 Gateway。
- Mobile Refresh Token 轮换需处理先删旧 token 后认证/签发失败的恢复与并发双重兑换，不能只调整删除顺序。
- 验收按 suite 分层：authz.session.bff-authversion-refresh、authz.mobile.authversion-projection、authz.mobile.refresh-rotation-recovery；复用未变化的普通 BFF/Mobile 单元测试，不重复全套登录验收。真实 Redis+Gateway 测试未运行时保持 NOT_RUN。
- 首次确认：Backend main `b67023b6f4038da808b0b6a917c2dd6d5f4262c1`，2026-12-10。


## 31. Admin 多角色字段权限矩阵部分成功被误报为整体失败

- 现象：多个角色同时保存字段权限时，一个请求失败，界面显示整体失败，但其他角色的请求可能已成功提交；用户重试可能重复提交已成功项。
- 根因：`RolePage.handleSaveMatrix` 使用 `Promise.all`，首次 reject 即进入统一 catch，丢失其他请求的独立结果。
- 当前修复：Admin PR #434 将其改为 `Promise.allSettled`，逐角色反馈结果，只失效成功角色缓存，刷新角色列表并保留失败项重试；增加中英文提示。
- 一致性边界：每个角色仍是独立 API 事务；前端 allSettled 不提供跨角色原子性。真正全有全无需要服务端 expectedRevision、幂等键、批量事务和明确冲突协议。
- 验收：`admin.role-field-matrix.source-review` 已完成源码审查；typecheck/build、unit、Playwright partial-success E2E、server atomicity 均 NOT_RUN/NOT_VERIFIED。精确 SHA 与结果写入 `changes/frontend/2026-12-10-role-field-matrix-partial-save.md`。
- 首次修复分支：`fix/role-field-matrix-partial-save-feedback`，HEAD `5408791d12836a9c7fb8daf71e2f78494c9a9146`，Draft PR #434。

- 2026-12-10 PR #434 后续复核：`loadRoles()` 内部已捕获列表加载异常，因此去除外层不可达 catch，避免重复错误提示。最终 HEAD `aad8a067fbecd35dd0437789e43a4eadca8456e6`，ahead 6 / behind 0，Draft/Open。三个 exact-head checks 仍 QUEUED，runner_id=0/steps=0；本地 build/lint/Playwright NOT_RUN。


## 32. BFF 重签不能使用 Session 缓存的旧授权快照

- 根因：BFF refresh 与 MFA step-up/rotate 从 AuthSession 重建 AuthContext；该会话缓存可能包含过期 roles/permissions，且没有数据库 authVersion。
- 当前修复分支 PR #1598：每次内部 JWT 重签前调用 `AuthService.authenticateExternal(userId, tenantId)`，重新加载当前用户/租户成员/角色/权限/authVersion，再同步刷新 Session 授权快照后签发；身份或租户不匹配时 fail-closed。覆盖普通 refresh、MFA verify/upgrade/rotate。
- 不允许只给旧 roles/permissions 拼接新 authVersion。保留 MFA 状态、sessionId/绝对 TTL 和设备元数据。
- Exact HEAD：`31f099acf1afa86f057dc64ef1c9ae4d5a5bfaf8`，base `b67023b6f4038da808b0b6a917c2dd6d5f4262c1`，Draft PR #1598。
- 验收：BFF 定向单测源码已更新但运行状态待确认；PR Run #9687 的 Unit tests queued，PostgreSQL job 刚开始，真实 Redis+Gateway E2E NOT_RUN。未取得测试计数/日志时不能记 PASS。

- 增量补充：PR #1598 增加 fail-closed 单测，断言 authenticateExternal 失败时不调用 TokenService、旧 Session JWT 保持不变。最终 HEAD 更新为 `90310ae2040e8fc43ea4e5fd60cd806c332788fc`（ahead 5 / behind 0）。该 HEAD workflow run `48375067525` 当前 PENDING、尚无 jobs；旧 HEAD 的 CI 结果不可移植。当前 suite 仍 NOT_RUN。

- 关键实现补充：不能把 fresh AuthContext 降格为 AuthSession 后再重建，因为 AuthSession 当前不存 DB authVersion。PR #1598 已改为返回 `FreshAuthorizationSnapshot(AuthSession, AuthContext)`，TokenService 直接使用 fresh context；新增断言 signer 收到 authVersion=7。最终 HEAD `097cb00f640940cc37206d51dcbfc8cc520a535f`，Run ID `48375384074` PENDING/无 jobs，suite 仍 NOT_RUN。


## 33. Mobile Access Token 签发前必须推进 AuthVersion Redis 投影

- 现象：Mobile login/refresh 拿到 AuthService 返回的 DB authVersion 后签发 Access Token，但 Gateway Redis 当前版本 key 可能缺失，导致刚签发的 Token 被 fail-closed 拒绝。
- 固定修复：在统一 issue() 签发路径中校验 userId/authVersion 有效，先等待 `AuthVersionStore.set`（底层单调 `AuthVersionProjectionStore.advance`）完成，再调用 TokenService。禁止普通 SET 回退更高版本，禁止缺版本时默认签发。
- 当前实现：Backend PR #1599，HEAD `189c0022c9c7d687e273badc5b7d5b1c22281df1`，Draft/Open。Login/Refresh 共用 issue()，所以共用投影门禁。
- 验收：source review 已完成；精确 SHA CI queued，Maven/JUnit、真实 Redis+Gateway miss/behind/ahead/failure 均 NOT_RUN。Refresh Token 先删除后认证/签发失败的恢复与并发兑换仍是独立问题。

- BFF PR #1598 验收补充：SHA `097cb00f640940cc37206d51dcbfc8cc520a535f` 的 Unit Job 因测试源码缺少 Mockito `argThat` 静态导入，在 `BffSessionServiceTest.java:332` testCompile 失败；不是业务断言失败。已修复导入，最新 HEAD `8d063a43ef3b12b5730da1965c8316909b33c7b3`，Run #9689 / ID `48376062116` pending，无 jobs；必须在新 SHA 重新验收。该 run artifact storage quota 也已耗尽，测试执行与 artifact upload 必须分别判定。

- BFF PR #1598 最新补充：fresh AuthContext 必须同时校验 authVersion 非空且 >=1；缺版本拒绝签发，不能让 TokenService 默认版本兜底。测试 fixture 默认 authVersion=1，并增加缺失版本 fail-closed 测试。最终 HEAD `797937125df9c143721cba811b32b7334fbb6dc0`；Run #9691 / `48376333444` pending、无 jobs；此前 SHA 的 testCompile 失败已补静态导入，仍需新 SHA 重验。

- 2026-12-10 Mobile PR #1599 精确 HEAD `189c0022c9c7d687e273badc5b7d5b1c22281df1`：PR backend-ci Run #9687 / ID `48375815449`，Unit tests Job `148560095508` 在 `onevue-mac-webflux-2` 执行 `./mvnw -B -ntp test`，summary 2504 tests / 0 failures / 0 errors / 5 skipped，Job success；Alert adapter smoke Job success。PostgreSQL Job 仍 in_progress（Flyway empty/upgrade IT），Redis+Gateway E2E 未运行。Artifact quota hit 仅影响 artifact 上传，不改变 Maven test step 的成功结论。


## 34. Mobile Refresh Token 必须采用两阶段原子轮换与响应幂等恢复

- 当前旧流程先 DEL 旧 Refresh Token，再 authenticate/sign/写新 token 与设备 Hash；认证、authVersion 投影、签名或 Redis 写入失败会消耗旧凭证，设备索引也可能部分提交。
- 规范：Lua Reserve(owner + fencing + TTL) 不删除旧 token；Reserve 后重新认证、authVersion 单调投影、签名；任一失败 owner-only Release，旧 token 保持 ACTIVE。Lua Commit 单次原子验证 owner/旧 token/幂等键，写新 token hash、device index、加密 replay response，再删除旧 token。
- 响应丢失：RefreshRequest 必须有 idempotencyKey；相同旧 token+同 key 返回相同响应，不同 key 只能有一个成功。Replay response 必须使用独立配置 AES-GCM 密钥加密，严禁明文存 Refresh Token。
- Login/Logout/Kick 的 token hash 与设备索引也必须保持原子一致，不能误删同设备新 token。
- 追踪 Backend Issue #1600；协议详见 `changes/backend/2026-12-10-mobile-refresh-token-rotation-protocol.md`。目前是设计约束，未声称已实现。
- Mobile AuthVersion PR #1599 CI：Run #9688 / `48375815449` 精确 HEAD `189c0022c9c7d687e273badc5b7d5b1c22281df1` SUCCESS；Unit 2504/0/0/5，PostgreSQL 553/0/0/1。该结果不覆盖 Refresh Token 新协议。


### 2026-12-10 实施增量：Mobile Refresh Token Phase 1

- Backend PR #1601，branch `feat/mobile-refresh-atomic-rotation-phase1`，base PR #1599 branch SHA `189c0022c9c7d687e273badc5b7d5b1c22281df1`，exact HEAD `094a56fea6480ab691a1cfe68c373b4e669fca3e`（9 ahead / 0 behind）。
- 已增加 Lua Reserve/Release/Commit、owner+fencing、幂等 replay key、AES-256-GCM 密文组件和真实 Redis IT 源码。
- 本地 Maven/JUnit 和 Redis IT 未执行；新 SHA 没有 CI 证据，均 NOT_RUN。PR 保持 Draft。
- 仍未接入 MobileLoginController，旧 GET+DEL 路径仍生效；Redis key schema 迁移、login/logout/kick、客户端幂等键、密钥轮换和 Gateway E2E 仍待完成。详见 `changes/backend/2026-12-10-mobile-refresh-token-rotation-phase1.md`。

- Phase 1 后续补强：Lua Commit 对新 token key 冲突 fail-closed，不覆盖已有凭证、不消费旧 token；成功提交清理 fencing key，失败释放保留 fencing 计数；Reserve/Commit 参数增加 token hash/idempotency/owner 校验。新增 collision IT。最终 SHA `094a56fea6480ab691a1cfe68c373b4e669fca3e`；前一 SHA 的 Run #9694 pending 不适用于最终 HEAD，当前本地和 CI 验收仍 NOT_RUN。

- BFF PR #1598 最新精确 HEAD `797937125df9c143721cba811b32b7334fbb6dc0` 的 backend-ci Run #9691 / `48376333444` 已 workflow SUCCESS：Unit `./mvnw -B -ntp test` 2506/0/0/5；PostgreSQL 553/0/0/1；AI Dev 子集 123/0/0/1；Alert adapter smoke SUCCESS。此为 CI_SUPPLEMENTAL PASS，不是 LOCAL_ACCEPTANCE；真实 Redis+Gateway BFF/Mobile 撤权仍 NOT_RUN。

- 2026-12-10 mainline 变化：BFF PR #1598 merge SHA `e793900ce0f106f43f6562072d5c0ad58ac6742b`；Mobile AuthVersion PR #1599 merge SHA `7359985b5d2d56bf6f7fde34616582385937a346`。当前 Backend main `089909201d761bbf919d099198adee1112a2114c` 已包含两项。BFF 精确 SHA CI #9691 SUCCESS（Unit 2506/0/0/5、PostgreSQL 553/0/0/1、AI Dev 123/0/0/1、Alert smoke SUCCESS），为 CI_SUPPLEMENTAL，非 LOCAL_ACCEPTANCE。
- Mobile Refresh PR #1601 已切换 base 到最新 main；HEAD `094a56fea6480ab691a1cfe68c373b4e669fca3e`，base `089909201d761bbf919d099198adee1112a2114c`，compare 9 ahead / 15 behind，diff 仍 5 个文件且 GitHub mergeability clean。精确 HEAD Run #9696 / `48380036320` pending、无 jobs；本地/Redis 验收 NOT_RUN。

- Refresh Rotation 第二轮：PR #1601 HEAD `669e5527e8b79f761c847b0e95e4df9dd1e82624`。Reserve 拒绝无 TTL/已过期 Refresh Token；reservation TTL=min(请求租约, token 剩余 TTL)；fencing counter TTL 绑定 token 剩余 TTL，避免永久键泄漏。新增真实 Redis IT 源码。最终 SHA 无匹配 CI；前一 SHA Run #9698 PENDING 不可沿用；本地 Maven/Redis NOT_RUN。Controller 尚未接入，旧 GET+DEL 仍生效。

- Admin PR #434 最终状态刷新：已合并，merge SHA `c25184964625851e4fa1bc157b0e2149bee8a32f`；frontend-ci Run #2980 / `48373662737` 仍 QUEUED，无终态/日志/测试计数，不得记 CI PASS。跨角色后端原子事务和 Playwright 部分成功 E2E 仍未验证。
- Backend Refresh Rotation PR #1601 最新 HEAD `669e5527e8b79f761c847b0e95e4df9dd1e82624` 已触发 Run #9699 / `48382066393`，当前 PENDING 且 jobs=[]；最终 SHA CI_SUPPLEMENTAL NOT_RUN。Controller 旧 GET+DEL 仍生效，PR 保持 Draft。


### 2026-12-10 精确 HEAD 状态刷新（继续推进）

- Backend PR #1601：仓库 `jake1012wj/onevue-webflux`，分支 `feat/mobile-refresh-atomic-rotation-phase1`，精确 HEAD `669e5527e8b79f761c847b0e95e4df9dd1e82624`，base `089909201d761bbf919d099198adee1112a2114c`。Run #9699 / ID `48382066393` 为 `pending`，Jobs API 返回空数组；该精确 SHA 的 CI 测试尚无执行证据。Maven/JUnit、真实 Redis IT、Redis+Gateway E2E 均 `NOT_RUN`。
- PR #1601 当前仍 Draft；Controller 仍走旧 GET+DEL。Phase 1 的 Lua 状态机和 AES-GCM 组件尚未接入生产 refresh 流程；不得将其描述为已修复移动端刷新故障。
- Admin PR #434：已合并，merge SHA `c25184964625851e4fa1bc157b0e2149bee8a32f`。精确分支 HEAD `aad8a067fbecd35dd0437789e43a4eadca8456e6` 的 Run #2980 / ID `48373662737` 仍 `queued`；Jobs API 显示 Typecheck/build、Changed admin page standard、Admin page standard unit tests 三项均 `queued`，没有测试计数或终态。不得记为 CI PASS。Playwright 部分成功 E2E 与服务端跨角色原子事务仍 `NOT_RUN/NOT_VERIFIED`。
- 文档治理：全流程开发手册补充了浏览器请求/授权、菜单到数据权限映射、AuthVersion 撤权、需求到发布状态机和 Refresh Token 目标协议图；这些图属于架构导航，不代替源码或运行验收。


### 2026-12-10 Backend main 精确 SHA 验收刷新与源码审计

- Backend main 当前审计 SHA：`280221b5028750d5d10e6114b2bf4f68e3eb4130`。
- 该 SHA 的 push workflow Run ID `48384316283`（backend-ci）状态 `pending`；Jobs API 返回 3 项且均 `queued`：Alert adapter security smoke、Unit tests、PostgreSQL integration tests。当前没有 job 终态、退出码、测试计数或日志，不能记 PASS。
- 本轮完成 Mobile Refresh Token 主线静态源码审计：旧 key/value/设备 Hash 格式及 Login/Refresh/Logout/Devices/Kick 调用点已逐项登记到 `features/auth/mobile-refresh-token-legacy-key-migration.md`。
- 重要纠正：main 中已有 RotationStore、ReplayCipher 和 Redis IT 源码；但 `MobileLoginController` 仍旧 GET+DEL，且 login/logout/kick 设备索引非原子。不能把基础组件存在等同于功能接入完成。
- 本轮未执行本地 Maven/JUnit、真实 Redis IT、Redis Cluster 故障注入；均 NOT_RUN。
- 下一阶段：先迁移 dry-run/批次账本/断点恢复，再接入 Controller 与 Login/Logout/Kick；在真实 Redis Cluster 与 Gateway 多实例验证前不关闭 P0 Issue #1600。


### 2026-12-10 PR #1602：Refresh RotationStore Redis key 类型前置校验

- 仓库：`jake1012wj/onevue-webflux`
- PR：[#1602](https://github.com/jake1012wj/onevue-webflux/pull/1602)，Draft，未合并
- Branch：`fix/mobile-refresh-commit-preflight`
- Base：`main@280221b5028750d5d10e6114b2bf4f68e3eb4130`
- 精确 HEAD：`12c0c0b9329e89d1f2204f877c63fce7428452a4`
- CI Run #9702 / ID `48386039603`：当前查询仍 queued；三个 jobs（PostgreSQL integration、Alert adapter security smoke、Unit tests）均无终态和测试计数。
- 代码变化：Reserve/Commit Lua 在读写前校验相关 Redis key 类型，新增 `KEY_TYPE_INVALID`；真实 Redis IT 源码覆盖设备索引 key 错误为 String 时 Commit 不得产生任何 token/replay 部分写入。
- 本地 Maven/JUnit、真实 Redis IT、Redis Cluster E2E：NOT_RUN。
- 不得把 Draft PR、queued CI 或测试源码存在记为 PASS；Controller 仍未接入 RotationStore。
- 历史重复问题提示：Redis Lua 脚本原子隔离不等于运行时错误回滚。修改 Lua 写入顺序时，必须审查所有后续命令可能出现的 WRONGTYPE 和参数错误，并优先在任何写操作前做 key 类型/状态预检。


### 2026-12-10 最新验收复查（再次刷新）

#### Backend main
- SHA：`280221b5028750d5d10e6114b2bf4f68e3eb4130`
- Run ID：`48384316283`
- Alert adapter security smoke：SUCCESS。
- Unit tests：SUCCESS（本轮只取得 job 终态；未从本次查询读取到测试报告计数，因此不补写数量）。
- PostgreSQL integration tests：仍 QUEUED。
- 整体 workflow 未完成，不能标记 Backend main 全量 PASS。

#### PR #1602
- 当前 HEAD：`cd23ff50e40f0467629a9ffdf7c4edc5e9523550`
- Run ID：`48386714672`，状态 PENDING，Jobs API 暂无 job 项。
- PR 保持 OPEN + DRAFT，merged=false，mergeable=true；base 精确 SHA 与当前 main 一致。
- 新增 fencing counter 与 reservation 一致性校验及对应真实 Redis IT 源码；测试仍 NOT_RUN。
- 任何先前 HEAD 的 CI 状态均不可移作当前 HEAD 的验收结论。

### PR #1602 再次加固：Reserve key 类型预检回归

- HEAD：`1f80d2656ea099688df6045ded89e24f4487fc49`
- 新增真实 Redis IT 验证 reservation key 为 Hash 时，Reserve 在任何状态变更前返回 KEY_TYPE_INVALID。
- 精确 SHA 尚无 PR workflow run；本地/真实 Redis验收 NOT_RUN。
- 测试源码不可记为 PASS；继续等待 CI 并安排本地真实 Redis 验证。

### 2026-12-10：多设备索引 TTL 共享生命周期回归

- PR #1602 HEAD：`06d93d3755b31ee0a24b647a3acf160a34a9645c`
- devices Hash 是用户级共享索引，不能在每次单设备轮换时无条件重设为该设备 token TTL，否则可能缩短其他设备仍有效的索引窗口。
- 新增“不能缩短既有较长 TTL”和“新 token TTL 更长时延长 Hash TTL”两项真实 Redis IT 源码。
- 当前精确 SHA 无 workflow run；测试未运行，状态 NOT_RUN，不计 PASS。

### 2026-12-10：Refresh Release WRONGTYPE 防护

- PR #1602 HEAD：`c266030a317d6b77ae33c7b133104a9eedcdf07f`。
- Release 之前直接 GET reservation key，类型被污染为 Hash 时会触发 Redis WRONGTYPE。现增加 TYPE 预检并拒绝删除异常类型 Key。
- Release 参数校验覆盖 hash、owner、数字 fencing token 与幂等键长度。
- 新增真实 Redis IT 源码 `releaseRejectsWrongReservationKeyTypeWithoutDeletingIt`。
- 当前 SHA 未取得 workflow run；测试 NOT_RUN，不得计 PASS。

### 2026-12-10：Fencing Counter 非整数异常

- PR #1602 HEAD：`5c1355f3f10f86a10c68e5357718f74a2071c05b`。
- Redis TYPE=string 不能保证 fencing counter 可执行 INCR。非数字字符串或整数溢出会导致 Lua 执行异常。
- Reserve 对 INCR 使用 pcall，失败返回 FENCING_INVALID；新增真实 Redis IT 源码验证旧 Token/counter 不变且不创建 reservation。
- 最新 SHA 无 workflow 结果；本地 Maven/JUnit、真实 Redis IT NOT_RUN，不计 PASS。

### 2026-12-10：Replay 读取 WRONGTYPE 防护

- PR #1602 HEAD：`4c9391dfbdc8e298a6684402768b79a9ec375fba`。
- Replay 读取由直接 GET 改为 Lua TYPE 预检后读取，错误类型返回 KEY_TYPE_INVALID；不存在返回 NOT_FOUND。
- 新增真实 Redis IT 源码验证错误类型 key 不被修改且调用返回明确异常。
- 本地/真实 Redis 测试 NOT_RUN；精确 SHA 无 workflow run，不计 PASS。

- 测试清理补充：HEAD `b6f02a88825662df057dbeb3c9402e6b42aa60c4` 已将 Replay 错误类型测试 key 加入 AfterEach 清理；测试仍 NOT_RUN。


## 35. Redis TTL API 类型必须按 Spring Data 实际返回类型断言

- 现象：移动端 Refresh Rotation Redis IT 的 `getExpire(key).block()` 结果被赋值给 `long`，编译失败。
- 根因：当前 Spring Data Redis API 返回 `Duration`，不是秒数 `long`；测试中混用 Duration 与 long 也会导致 AssertJ 比较重载编译失败。
- 规范：TTL 变量统一使用 `java.time.Duration`；时长比较使用 `Duration.minusSeconds(...)`、`Duration.ofSeconds(...)`，不得将 Duration 直接赋值给 long。
- 精确证据：PR #1602 前一 HEAD `b6f02a88825662df057dbeb3c9402e6b42aa60c4`，Run `48389423081`；Unit Job `148609905128` 与 PostgreSQL Job `148609905019` 在 testCompile 报第 195、202 行 `Duration cannot be converted to long`。修复提交 `920beae921f4adec409568778bf86cd56e5578b6`，新 SHA 验收待执行。


- Refresh Rotation 的 Commit 与 Release 必须对 Reservation owner/fencing token 使用同一套边界校验（非空、长度、分隔符、纯数字），不能只在 Reserve/Release 入口验证，因为 Reservation record 也可能由内部错误或未来调用方构造。


## 36. 移动端 Refresh Token 全链路迁移门禁

- Login/Issue、Refresh、Logout、Kick、Devices 共用 Token 与设备索引关系，必须整体迁移，不能只切换 Refresh。
- 旧 Token key 与设备 Hash 不含用户 hash tag，新 RotationStore key 含 `{userId}`；Redis Cluster 下不得假设跨 slot Lua 原子操作。
- Logout/Kick 需要基于 Token 版本或指纹做比较删除，避免先读后无条件删除造成并发 Refresh 后误删新 Token。
- Refresh 应先 Reserve、重新认证并更新 AuthContext/AuthVersion、签发候选 Token、最后 Commit；失败时安全 Release，不能提前消费旧 Token。
- 上线前冻结旧写入方、排空请求、迁移需有批次账本和断点恢复，并明确新 schema 签发后的回滚边界。
- 代码审计基线：PR #1602 SHA `eacf626b933d2ed5bf382423f3197ff23c72f0d6`；仅代码审计，不是端到端验收 PASS。
