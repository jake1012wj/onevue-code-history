# onevue-bpm：流程模型、定义、实例与业务流程

- Maven 模块：onevue-bpm
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：BpmController.java blob 07bb60538a079a0656ee12e51f91f2516064f54f；BpmModelService.java blob d8559eb45d84b282fa259530d7c444f0b060dca4
- 状态：SOURCE_RECONCILED（主要 Controller/Service、Flowable 集成和 V1–V8 迁移已定位）

## 功能范围

1. 流程模型：模型创建/编辑、BPMN XML 校验、模型分类、模型部署和部署重试。
2. 流程定义：定义列表/详情、最新版本、挂起/激活、定义分类绑定。
3. 流程实例：按租户启动、运行态查询、历史实例、活动轨迹和删除/终止策略。
4. 用户任务：待办/已办、任务详情、办理/完成、意见和审批变量。
5. 业务表单：流程 key 与表单配置关联、创建/更新/删除。
6. 请假业务示例：申请创建、提交、按流程实例查询、任务审批完成和删除。
7. 流程脚本：分页列表、详情、创建/更新/删除和受控测试执行。
8. 流程分类树：租户隔离、父子关系、排序、状态和定义关联。
9. 移动应用配置：由 MobileAppController/MobileAppService 提供。
10. 引擎健康与内部 metrics。

## API 与权限示例

- /bpm/definitions：bpm:definition:list。
- /bpm/definitions/{id}/suspend：bpm:definition:suspend。
- /bpm/definitions/{id}/activate：bpm:definition:activate。
- /bpm/forms：bpm:form:list / bpm:form:edit。
- /bpm/leaves：bpm:leave:list / bpm:leave:edit。
- /bpm/scripts：bpm:script:list / bpm:script:edit / bpm:script:test。
- /bpm/health：引擎健康与定义计数；内部 metrics 需按内部网络/安全策略保护。

完整权限矩阵以 Controller 的 PreAuthorize 为准，前端按钮隐藏不是安全边界。

## 租户与数据

- BpmTenantContext 将平台 tenant/user 映射到 Flowable tenantId；Flowable Repository/Runtime/Task/History 查询必须显式带租户。
- 业务自定义表使用 public.onevue_bpm_*，包括 category、form、leave、script、mobile app 等；Flowable 自身表负责模型/部署/实例/任务/历史。
- 当前迁移目录包含 V1 bpm_business、V2 deploy_retry、V3 script、V4 category_tree、V5 form、V6 definition_category、V7 leave、V8 mobile_app。
- SQL 事务跨 Flowable 与业务表时必须核对事务管理器、失败补偿和重复提交；不能假设 Flowable API 与 JdbcTemplate 自动原子。

## 关键源码

BpmController、BpmModelController、BpmCategoryController、BpmDefinitionController、BpmFormController、BpmLeaveController、BpmScriptController、BpmModelService、BpmFormService、BpmLeaveService、BpmScriptService、BpmTenantContext、BpmXmlValidator。

## 验收

BPMN XML 安全/结构校验、租户隔离、模型版本/部署幂等、挂起激活、流程实例启动/历史、任务并发完成、表单关联、脚本沙箱/超时/权限、请假流程状态一致性、Flowable 与业务表事务、移动端配置和 metrics 保护。当前 Maven/Flowable/PostgreSQL E2E NOT_RUN。
