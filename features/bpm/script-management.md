# BPM：流程脚本管理

- feature_key: `bpm.script-management`
- menu: 流程脚本管理
- path: `/workflow/control/scripts`
- component: `bpm/ScriptPage` / React `BpmScriptPage`
- permission: `bpm:model:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
管理流程模型可引用的受控脚本。

## 安全约束
脚本执行是高风险能力；必须限制语言/沙箱/资源/网络/文件权限，并记录版本和执行审计。

## 验收
脚本 CRUD、语法校验、版本、沙箱执行、超时/资源限制、越权访问拒绝和审计。
## 待核实
脚本运行时、支持语言、权限模型和 API。
