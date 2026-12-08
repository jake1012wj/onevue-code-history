# OneVue Backend 职责包命名规则与迁移验收记录（2026-12-08）

## 一、统一包命名规则

Java 包按职责分层组织，例如 `controller`、`service`、`repository`、`config`、`dto`、`domain`、`mapper`。

领域子包是否建立，必须按**每一个职责层单独统计**，不能按业务领域整体决定：

- 同一领域在某职责层有多个生产类时，建立领域子包，例如 `controller.cms`、`service.cms`。
- 同一领域在某职责层只有一个生产类时，直接放在职责根包，并使用领域前缀命名，例如 `controller.CmsController`、`dto.CmsDtos`、`config.FileStorageProperties`。
- 不要求不同职责层目录对称。例如 CMS 的 Service 层多个类，保留 `service.cms`；Controller 和 DTO 各一个类，分别放在职责根包。
- 不为单个类建立空洞子包；测试包不决定生产包结构，测试可按测试对象和包级访问需求独立组织。

## 二、迁移约束

1. 必须移动真实 Java 源文件，不能只添加 `package-info.java` 或只创建目录。
2. 同步更新 package 声明、跨包 import、测试 package/import、配置引用和相关文档。
3. 检查 Spring ComponentScan、配置属性绑定、Bean 注入和反射/扫描路径。
4. 仅做职责迁移时，不顺带改变 API 路由、权限注解、租户边界、SQL、事务、Quartz 调度或业务语义。
5. 登录、Session、TenantContext、RBAC evaluator 和授权写路径属于核心边界；需要修改时必须先给出完整方案和专项验收范围。
6. 所有代码注释、Javadoc、Swagger/OpenAPI 描述统一使用中文；后续改动可逐步翻译遗留英文注释。
7. CI pending、Maven 未执行或日志不可读取时，必须如实记录为待验证，不得标记 PASS。
8. 未经明确授权，不合并 Draft PR。

## 三、2026-12-08 主线核验

Backend 主线：`be97129f0aaf15d1bce622358536dafc68f41925`。

主线 `onevue-system/src/main/java/com/onevue/system` 共核验 162 个 Java 文件。第一层统计：`admin` 53、`controller` 33、`service` 24、`dto` 19、`jobs` 13、`config` 9，其余为小型领域/基础目录。该统计仅反映当前主线，不把开放 PR 的变更计入主线。

已合入主线的历史分层批次包括 Audit、BizCategory/ChangeLog、DataSource/DBMeta/IO、Modules/Monitor、CMS、Codegen，以及 Files 的初始职责分层。Codegen PR #1511 已进入主线。Files 初始分层仍存在单例子包，后续由 #1512 独立收敛。

## 四、当前待验收 Draft PR

以下分支均以最新主线 `be97129f0aaf15d1bce622358536dafc68f41925` 为基线，并经 compare 核验为 1 ahead / 0 behind：

| PR | 迁移范围 | 最新 Head | 验收状态 |
|---|---|---|---|
| #1512 Files | Config、Controller、DTO、Service 各一个类，全部取消单例领域子包 | `f13f569cfacd096a84a94cb886b7b0324c30ed7e` | CI pending；Maven NOT_RUN |
| #1513 Jobs | Controller 2、DTO 2、Service 8 保留领域子包；Config 单类回到根包 | `5a7a6fce364f70fa6653049930a7590e8194ae79` | CI pending；Maven NOT_RUN |
| #1514 CMS | Controller、DTO 单例回根包；Service 多类保留领域子包 | `89744605e6d3bf6366f0d7a64d1af5854ac90701` | CI pending；Maven NOT_RUN |
| #1515 SSO | Controller 2、Service 2 保留领域子包；DTO 单例回根包 | `e67523a9aef16e218115ed73f71aa5e5b02e1e42` | CI pending；Maven NOT_RUN |

四个 PR 均为 Draft、未合并。CI 创建不代表通过；需按精确 Head SHA 获取完整 jobs、steps、logs，并执行本地 Maven 验证后再更新验收结论。

## 五、后续执行顺序

1. 等待并读取 #1512—#1515 对应精确 SHA 的 CI 结果，补齐本地 Maven 编译与相关测试证据。
2. 对所有新迁移批次先统计每个职责层的生产类数量，再决定是否建立领域子包。
3. 继续扫描剩余 feature-first 目录，优先选择边界清晰、非核心的业务域；避免为了目录整齐扰动登录、租户和授权主链路。
4. 每批迁移同步更新测试、中文注释、Swagger 描述和本知识库记录。
