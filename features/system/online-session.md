# 在线会话

- feature_key: `system.online-session`
- menu: 在线会话
- path: `/system/session`
- component: `system/OnlineSessionPage` / React `OnlineSessionPage`
- permission: `system:session:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
查看当前在线登录会话，并在授权范围内执行会话撤销。

## 安全约束
会话列表只暴露必要元数据；撤销必须检查租户/管理员权限、审计操作者和目标用户，不能回显 refresh token/session secret。

## 验收
在线列表、用户/设备/时间筛选、单会话撤销、用户全会话撤销、Redis 多实例一致性、撤销后访问拒绝、租户隔离和审计。
## 待核实
当前支持的会话协议、过滤字段、接口和撤销动作权限。
