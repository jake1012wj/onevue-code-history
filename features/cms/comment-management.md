# 评论管理

- feature_key: `cms.comment-management`
- menu: 评论管理
- path: `/content/comments`
- component: `system/CmsPage` (section=comments)
- permission: `system:cms:list`
- status: IMPLEMENTED (menu seed and route section exist)

## 目标
管理 CMS 内容评论、审核、隐藏和违规处理。

## 验收
评论列表、内容关联、审核/屏蔽、敏感内容处理、分页、审计和租户隔离。
## 待核实
评论来源、审核状态机、用户身份展示和 API。
