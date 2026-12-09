# OneVue 管理端统一页面与数据组件架构规范

> 版本：2026-12-09  
> 适用仓库：`jake1012wj/onevue-admin`  
> 状态：架构基线提案（需评审；未代表已完成代码重构）  
> 语言约束：代码注释、组件说明、提交说明、验收报告使用中文

## 1. 目标与强制原则

管理端所有 CRUD、树形资源、权限配置、监控和 AI 工作台页面统一遵循同一套页面骨架、组件契约和交互约束。统一不是强迫所有数据形态使用同一个 DOM，而是统一其外层布局、状态模型、交互语义、样式 token、可访问性、国际化和验收行为。

强制原则：

1. 页面只负责业务字段、业务列、数据请求和业务动作；通用筛选、表格、树表、分页、排序、列设置、工具栏、空态、加载态、错误态、表单容器不得在页面重复实现。
2. 普通表格与树形表格共享同一 DataView 契约和组件底座；树形结构是 DataView 的一种数据模式，不是另一套分页/工具栏/操作体系。
3. 所有远端列表默认服务端分页、排序、筛选；仅明确的小型静态字典/本地树数据可使用客户端分页，并显式标记 `mode="client"`。
4. 所有可见操作按钮必须同时满足前端 UX 权限和后端 API 权限；前端隐藏不是安全边界。
5. 所有字段、列标题、筛选项、状态、空态、校验、确认、错误、成功提示必须 i18n；禁止新增硬编码中文/英文 UI 文案。
6. Tenant、用户数据范围、字段权限、ABAC 只能展示服务端真实返回的决策/范围；禁止前端自行推导或放宽授权。
7. 页面布局、交互密度、表格高度、横纵滚动、列固定、分页位置、抽屉/弹窗尺寸遵循统一 tokens 和响应式规则。
8. 组件迁移必须分批完成并具备回归测试，不允许一次性全仓替换后没有可回滚的阶段提交。

## 2. 当前源码审计结论

当前管理端为 React + TypeScript + Ant Design。公共组件位于 `src/pages/admin/components`，目前已有：

- `AdminTable`：工具栏、列显隐、排序、行操作、分页的组合式表格。
- `AdminTablePanel`：包裹 Ant Design Table，注入排序、滚动容器和固定底部区域。
- `AdminPagedTable`：客户端切片分页。
- `AdminTableFooter`：统一分页器。
- `AdminTableToolbar`：业务动作、视图工具、列显隐等工具栏。
- `AdminTablePage`：页面/表格外壳。
- `AdminFilter`：输入/选择/日期范围查询。
- `TreePanel`：左侧树导航。
- `treeOptions.ts`：扁平数据转树、树裁剪。
- `FormDialog`、`StatusTag`、`useTablePagination`、`useColumnVisibility` 等。

发现的问题：

1. `AdminTable` 内部已有完整表格面板/分页能力，而 `AdminTablePanel` 又实现另一套表格面板、排序注入和尺寸测量，职责交叉。
2. `AdminPagedTable` 采用客户端切片，不能被误用为远端分页；其数据集语义与服务端分页不同。
3. `AdminTableFooter` 独立于分页状态 Hook，页面仍需手动拼装 state、pageSize、total、onChange。
4. `TreePanel` 是导航树，不是树形数据表格；菜单页使用带 expandable 的 Table，角色页使用 Tree/Checkbox Tree，机构页使用 TreePanel + Table，地区页使用 Tree + Table，树结构交互并未统一。
5. `MenuPage`、`RolePage`、`OfficePage`、`AreaPage`、`PermissionPage` 的工具栏、筛选、分页、表格组合存在多种拼法。
6. 部分页面存在直接使用 Ant Design Table/Tree 的情况，绕过公共组件的列显隐、排序、密度、统一空态和操作列。
7. 高度测量、滚动、固定列和 MutationObserver/ResizeObserver 逻辑分散在多个组件，可能形成重复监听与布局差异。
8. 树导航、树形表格、权限勾选树、表单 TreeSelect 是不同交互语义，不能强行合成一个树组件；应共享 Tree primitives 与主题/搜索/展开/空态约定，再按用途提供薄封装。

本规范要求在现有公共组件上收敛，先建立兼容适配层，再迁移页面，最后废弃重复入口；不立即删除现有组件。

## 3. 目标组件分层

### 3.1 页面骨架层

目录建议：`src/pages/admin/components/layout/`

- `AdminPage`：统一页面根节点，负责标题区、描述/面包屑、主操作区、内容区和响应式布局。
- `AdminPageHeader`：标题、图标、说明、主/次操作、右侧扩展槽。
- `AdminPageContent`：统一卡片/内容容器与最小高度。
- `AdminSplitLayout`：树导航 + 主内容区的标准双栏布局。
- `AdminDetailLayout`：详情/编辑页的主次栏布局。

页面骨架只控制布局，不直接持有业务查询和 CRUD 逻辑。

### 3.2 DataView 统一底座

目录建议：`src/pages/admin/components/data-view/`

唯一入口建议：`AdminDataView<T>`。

```ts
type DataViewMode = 'table' | 'tree-table'
type DataLoadMode = 'server' | 'client'

interface AdminDataViewProps<T> {
  id: string
  mode: DataViewMode
  loadMode: DataLoadMode
  columns: AdminDataColumn<T>[]
  dataSource: T[]
  rowKey: string | ((row: T) => React.Key)
  loading?: boolean
  query?: ReactNode
  toolbar?: AdminDataToolbarConfig<T>
  pagination?: AdminDataPagination
  selection?: AdminDataSelection<T>
  rowActions?: AdminDataRowActions<T>
  tree?: AdminTreeTableConfig<T>
  empty?: ReactNode
  error?: AdminDataErrorState
  onRefresh?: () => void
  onSortChange?: (sort: AdminDataSort) => void
  onFilterChange?: (filters: AdminDataFilters) => void
}
```

说明：这是目标契约草案，不是现有 API，不可在后端接口未确认时误用。

DataView 负责统一：
- 标题行工具栏、查询区、数据区、分页栏；
- loading/skeleton、empty、error/retry、permission-denied 状态；
- 列显示/隐藏、列顺序（如启用）、列宽、固定列；
- 服务端排序与筛选事件；
- 行选择、批量操作、行操作；
- 密度、表格高度、横向/纵向滚动；
- 列配置持久化、状态恢复和 schema 版本；
- i18n、键盘导航和 aria 标签。

### 3.3 普通表格与树形表格

普通表格：`mode="table"`。

树形表格：`mode="tree-table"`，仍使用相同列模型、工具栏、分页、排序、行选择、行操作和空态。树形特有配置仅放在 `tree`：

```ts
interface AdminTreeTableConfig<T> {
  childrenKey: keyof T & string
  defaultExpandAll?: boolean
  expandedRowKeys?: React.Key[]
  onExpandedRowsChange?: (keys: React.Key[]) => void
  indentSize?: number
  showExpandColumn?: boolean
  loadChildren?: (row: T) => Promise<T[]>
}
```

树表约束：
- 使用稳定 rowKey，禁止使用数组下标。
- 服务端分页必须定义分页层级语义：根节点分页、整棵树分页或按父节点懒加载只能择一并由 API 明确；禁止前端先 flatten 再随意切片破坏父子关系。
- 过滤后保留匹配节点的必要祖先；命中节点自动展开祖先，但不得改变服务端授权范围。
- 排序必须声明同级排序或全树排序；默认同级排序，服务端负责确定性排序。
- 勾选父节点是否级联子节点、半选状态、跨页选择语义必须显式配置。
- 展开/收起不应触发重复请求；懒加载要有 loading/error/retry 与缓存失效策略。
- 操作列、状态标签、列显隐和密度与普通表格一致。
- 行级禁用/不可见由服务端数据/权限结果驱动，前端不能把隐藏行作为授权措施。

### 3.4 树组件族：按语义拆分，统一基础行为

目录建议：`src/pages/admin/components/tree/`

| 组件 | 用途 | 约束 |
|---|---|---|
| `AdminTreeNavigation` | 左侧资源/机构/地区导航 | 搜索、展开、选中、空态统一 |
| `AdminTreeTable` | 树形数据表格 | 复用 AdminDataView |
| `AdminCheckTree` | 角色菜单、机构、权限勾选 | checked/halfChecked、级联语义显式 |
| `AdminTreeSelectField` | 表单父级/机构选择 | 搜索、清空、禁选自身/后代 |
| `AdminTreeView` | 只读层级展示 | 展开、搜索、状态节点统一 |

共享 `AdminTreeBase` 只封装 Tree 的主题、节点标题、搜索、展开、键盘、空态和加载状态；不把上述不同业务语义塞入一个带大量布尔 Props 的万能组件。

## 4. 统一页面组件元素规则

### 4.1 页面标题与工具栏

固定布局：
- 左：页面标题、图标、可选说明/面包屑。
- 右：主操作（新增/创建）与次操作（导入/导出/刷新/列设置/密度/全屏）。
- 主操作最多一个强调按钮；危险操作与常规操作分组。
- 操作按钮统一尺寸、图标位置、Tooltip、loading、权限码校验。
- 页面不再自行拼装第二套 toolbar。

### 4.2 查询区域

- 默认使用统一 `AdminFilter` 字段配置。
- 支持文本、单选/多选、日期范围、数字范围、树选择、异步远端选择。
- 明确即时查询（防抖）或显式查询（点击查询）模式，不允许同一页面混用且无提示。
- Reset 必须同时重置草稿值、已应用值、页码、排序和选择状态。
- 查询条件改变时默认回到第一页。
- 过滤值必须与 API DTO 一一映射，未知字段不允许直接透传。

### 4.3 表格列与单元格

统一列类型扩展：
- `key/dataIndex/title/width/minWidth/fixed/align/ellipsis`
- `valueType`：text、code、number、dateTime、status、tag、user、tenant、actions。
- `render` 只处理页面专有展示；通用值类型由 Cell renderer 渲染。
- 状态统一使用 `AdminStatusCell/StatusTag`；日期、金额、代码、用户/租户使用对应 Cell。
- 列标题全部 i18n；空值统一展示占位符。
- 列配置使用稳定列 key 和 schemaVersion；权限变化后不保留已无权显示的列配置。
- 敏感字段必须遵循后端字段权限结果，不能仅靠隐藏列。

### 4.4 行操作与批量操作

- 统一 `AdminRowActions` 和 `AdminBulkActions`。
- 详情、编辑、删除、启停、授权、撤权采用统一图标/文案/确认模式。
- 危险操作必须显示对象和影响范围；高风险操作二次确认。
- 多操作按权限逐项控制，后端仍强制校验。
- 批量操作要有选择数量、部分成功/失败明细、幂等/重试反馈。

### 4.5 分页、排序和选择

统一分页契约：
```ts
interface AdminDataPagination {
  mode: 'server' | 'client'
  current: number
  pageSize: number
  total: number
  pageSizeOptions?: number[]
  onChange: (current: number, pageSize: number) => void
}
```

- 所有远端业务列表使用服务端分页。
- pageSize 默认 20，允许 10/20/50/100（业务可声明上限）。
- pageSize 变化回到第一页；筛选变化回到第一页。
- total 必须来自服务端真实总数，不用当前页长度伪造。
- 服务端排序字段使用白名单；UI 只传列 key，API 层映射到允许字段。
- 跨页选择必须明确：当前页、跨页缓存或服务端选择令牌；不得默认把当前页选择当全量选择。

### 4.6 表单与详情

- 统一 `FormDialog`，页面设置只决定 Drawer/Modal 模式，不另写独立容器。
- 表单统一 label、help、extra、必填提示、校验错误、提交中状态。
- 高风险授权表单展示主体、资源、动作、租户、有效期和影响摘要。
- 新旧字段映射要可见、可追溯；迁移期保留兼容值。

### 4.7 状态、空态、错误和加载

每个 DataView 必须定义：
- 首次加载：Skeleton/Spin；
- 刷新加载：保留已有数据并显示局部 loading；
- 空结果：说明当前筛选条件下无数据，并提供清空筛选；
- 错误：显示统一错误文案、traceId（若有）和重试；
- 无权限：明确显示无权访问，不伪装为空列表；
- 部分成功：展示逐项结果，不把部分失败显示为整体成功。

## 5. 统一样式 Token 与布局约束

新增/收敛 CSS variables（由 theme 提供）：
- 页面间距：`--admin-page-gap`、`--admin-section-gap`
- 内容容器：`--admin-card-radius`、`--admin-card-padding`
- 表格：`--admin-table-row-height`、`--admin-table-cell-padding`、`--admin-table-header-height`
- 工具栏：`--admin-toolbar-height`、`--admin-toolbar-gap`
- 筛选：`--admin-filter-control-width`、`--admin-filter-gap`
- 树：`--admin-tree-row-height`、`--admin-tree-indent`
- 状态：统一 semantic tokens，不在页面散落硬编码颜色。

布局约束：
- 页面根节点统一 flex column + min-height:0；数据区 flex:1/min-height:0。
- 只有数据区滚动；页面标题、筛选区和分页栏不跟随表格纵向滚动。
- 横向滚动由 DataView 唯一容器管理；禁止父子两层横向滚动。
- 固定列必须有明确宽度并验证窄屏布局。
- 禁止每个表格组件各自实现 ResizeObserver/MutationObserver；高度由统一 Layout/Viewport hook 管理。
- 不使用全局 DOM 查询/Portal 作为默认工具栏定位机制；优先使用显式 React Slot。
- 支持亮/暗主题、键盘焦点、屏幕阅读器和响应式断点。

## 6. 统一状态与数据 Hook

建议收敛：
- `useAdminDataQuery`：query、draft、applied、reset、debounce。
- `useAdminDataPagination`：server/client分页状态。
- `useAdminDataSort`：排序字段白名单与方向。
- `useAdminDataSelection`：当前页/跨页选择。
- `useAdminColumnPreferences`：列显隐、顺序、宽度、schemaVersion。
- `useAdminTreeState`：expanded/selected/checked/halfChecked。
- `useAdminDataSource`：loading/error/retry/cancel/stale response 防护。
- `useAdminCrudActions`：CRUD、幂等、成功/失败提示与列表刷新。

Hook 不可重复维护同一状态；分页、筛选、排序变更统一重置 selection。

## 7. 目录建议与兼容迁移

建议最终结构：
```
src/pages/admin/components/
  layout/
    AdminPage.tsx
    AdminPageHeader.tsx
    AdminPageContent.tsx
    AdminSplitLayout.tsx
  data-view/
    AdminDataView.tsx
    AdminTableView.tsx
    AdminTreeTableView.tsx
    AdminDataToolbar.tsx
    AdminDataFooter.tsx
    AdminDataColumn.tsx
    AdminCellRenderers.tsx
    types.ts
  tree/
    AdminTreeBase.tsx
    AdminTreeNavigation.tsx
    AdminCheckTree.tsx
    AdminTreeSelectField.tsx
    treeOptions.ts
  form/
    AdminFormDialog.tsx
    AdminFormSection.tsx
  hooks/
    useAdminDataQuery.ts
    useAdminDataPagination.ts
    useAdminDataSort.ts
    useAdminDataSelection.ts
    useAdminColumnPreferences.ts
    useAdminTreeState.ts
    useAdminDataSource.ts
  feedback/
    AdminStatusTag.tsx
    AdminEmpty.tsx
    AdminErrorState.tsx
```

兼容策略：
- 先新增统一 Facade，内部可暂时代理现有 `AdminTable/AdminTablePanel/AdminPagedTable`。
- 新页面只能使用 Facade；旧页面迁移时逐步切换。
- 不允许新页面直接引入 Ant Design Table/Tree，除非经组件架构负责人批准并写明例外。
- 迁移完毕后再将旧组件标记 deprecated，最后删除重复实现。
- `TreePanel` 迁移为 `AdminTreeNavigation`；权限勾选树迁移为 `AdminCheckTree`；Menu expandable Table 迁移为 `AdminTreeTable`。
- TreeSelect 作为表单控件保留独立语义，使用统一封装，不强制并入树表。

## 8. 页面迁移顺序

第一批（基础样板）：
1. `PermissionPage`：普通服务端表格，作为 DataView 标准模板。
2. `MenuPage`：树形表格，验证树节点分页/筛选/展开/操作。
3. `OfficePage`：左侧 TreeNavigation + 右侧 DataView，验证 SplitLayout。
4. `RolePage`：普通表格 + CheckTree + 授权矩阵，验证复杂交互。
第二批：`AreaPage`、`CompanyPage`、`PostPage`、`UserPage`、`EmployeePage`。
第三批：审计、在线会话、OAuth2、AI 配置、AI Dev、AI Studio、文件、CMS、BPM 等所有后台页面。
第四批：全仓清理直接 Table/Tree、重复 CSS 和旧 Hook。

## 9. 必须建立的组件验收矩阵

### 单元/组件测试
- 普通表格：列显隐持久化、固定列、排序、分页、密度、行操作。
- 树形表格：展开/收起、同级排序、筛选祖先保留、懒加载、级联勾选、半选。
- TreeNavigation：搜索、选中、展开、空态。
- CheckTree：父子级联、半选、禁用节点、受控状态。
- Pagination：服务端 total、pageSize 变更、筛选回第一页、无重复请求。
- Query：防抖、Enter、Reset、请求竞态与过期响应。
- Feedback：loading、empty、error、retry、permission denied。
- Column preferences：schema 升级、权限变更、损坏本地缓存恢复。

### 页面 E2E
- 普通 CRUD 页面结构一致。
- 树表展开/搜索/分页/操作一致。
- SplitLayout 树选择驱动右侧列表筛选。
- 不同权限用户看到正确的按钮，但直接 API 仍由后端拒绝。
- 多语言、暗色主题、窄屏、键盘导航。
- 列配置刷新恢复；无权字段不会因本地缓存重新出现。
- 切换菜单/Tab 后无滚动错位、无重复请求、无事件监听泄漏。

验收记录必须包括 40 位 SHA、branch、命令、exit code、测试数、失败详情和日志路径。未运行标记 `NOT_RUN`，Hosted CI 不替代本地 Self-hosted Runner 证据。

## 10. 开发门禁

新页面/新组件 PR 必须回答：
1. 是否使用统一 AdminPage/DataView/Tree 组件？
2. 是否复用统一 query/pagination/sort/selection hooks？
3. 是否服务端分页？若否，为什么数据集足够小且静态？
4. 普通表格/树表语义是否明确？
5. 是否有 i18n、权限码、loading/empty/error/denied 状态？
6. 是否支持亮/暗主题、窄屏、键盘和无障碍？
7. 是否有组件测试和页面 E2E？
8. 是否存在直接 Table/Tree 或自定义 CSS？例外原因是什么？
9. 是否核对 API DTO，未臆造字段/接口？
10. 是否提供真实验收证据与回滚方式？

未满足门禁，不接受新增页面的独立表格/树实现。

## 11. 本提案当前状态

本文件是架构与开发约束提案，不代表统一组件代码已经实现，也不代表现有页面已经迁移。当前尚未运行 npm build、lint、unit、Playwright/E2E。下一步应先对组件 API 进行评审，随后实现 Facade 与第一批样板迁移；每批独立构建和验收，避免一次性全仓风险。


## 12. 源码基线与可执行脚本盘点

本轮通过 GitHub branch ref 精确读取到 `onevue-admin/main`：
- branch：`main`
- SHA：`4052b32e6340adeeb0d0d176a78e3e758a13a340`

精确读取的组件：
- `src/pages/admin/components/AdminTable.tsx`：305 行；内部包含工具栏、列显隐持久化、操作列、分页和表格高度测量。
- `src/pages/admin/components/AdminTablePanel.tsx`：177 行；包含排序注入、滚动面板、ResizeObserver/MutationObserver 高度测量。
- `src/pages/admin/components/AdminPagedTable.tsx`：客户端切片分页。
- `src/pages/admin/components/TreePanel.tsx`：左侧树导航，不承担树形表格职责。

前端 package scripts 已确认：
- `build`: `tsc -b && vite build`
- `lint`: `eslint .`
- `test:e2e`: `playwright test`
- `check:admin-page-standard`: `node tools/check-admin-page-standard.mjs`
- `test:unit:admin-page-standard`: `node --test tools/check-admin-page-standard.test.mjs`
- 另有 tabs 与 RBAC catalog 的 Node 单元测试。

这说明项目已经存在 Admin Page Standard 静态检查入口，可将本规范的强制约束逐步纳入该检查器：新增页面绕过统一 DataView、直接 Table/Tree、未分页、硬编码文案、缺少权限门禁等应由静态门禁识别；复杂树表行为仍需组件测试和 Playwright E2E。上述脚本本轮仅确认存在，**未执行**，状态均为 `NOT_RUN`。


## 13. 超出视口自动滚动与滚动容器统一规则

### 13.1 本轮源码问题确认

管理端外壳 `.admin-shell` 已锁定 `100vh/100dvh` 并使用 `overflow:hidden`；`.admin-content` 本身已有纵向滚动。但普通路由容器 `.admin-content > .admin-route-pane` 原先为 `height:100%; min-height:0; overflow:hidden`。这使得当路由子页面没有单独实现滚动时，超出视口的表单、树、详情和长内容可能被裁切。

### 13.2 滚动容器职责

- 浏览器 body：管理端运行时不承担主滚动，避免顶栏/侧栏随页面抖动。
- `.admin-content`：内容工作区的主纵向滚动容器。
- `.admin-route-pane`：单个路由页面的兜底纵向/横向滚动容器，确保任何超出可视区域的内容均可访问。
- DataView：表格数据区内部滚动；分页/工具栏固定在各自组件布局位置。
- TreeNavigation：树节点超出树面板高度时在树面板内部滚动。
- SplitLayout：左右分栏各自约束高度，左右内容区不得撑破父容器。
- Drawer/Modal：大表单在弹层内部滚动，页头/底部操作按组件约定固定。

### 13.3 实施规则

1. 所有可滚动 Flex/Grid 子项必须显式设置 `min-height:0` 和必要的 `min-width:0`，避免默认 min-content 尺寸阻止滚动。
2. 默认同时允许 `overflow:auto` 的横纵滚动；普通页面内容不得被 `overflow:hidden` 裁切。
3. 对滚动区使用 `overscroll-behavior:contain`，避免滚动链传递到 body。
4. 可视区滚动条出现/消失不能造成列宽和工具栏抖动；可使用 `scrollbar-gutter:stable`，但需验证不同浏览器支持与布局效果。
5. 表格内部滚动和路由兜底滚动可以嵌套，但必须避免同方向多层滚动导致用户滚轮被错误截获；优先让最接近内容的数据区消费滚动，边界处滚动链不穿透。
6. 不允许给全局所有节点统一加 `overflow:auto`；必须按页面壳、路由、DataView、树、弹层分层定义。
7. 横向溢出时优先让 DataView 的表格滚动；非表格长内容由路由容器兜底横向滚动，不得全局缩放文字或裁切操作列。
8. 移动窄屏下需检查固定列、长表单、树节点、页头按钮换行与触摸滚动。

### 13.4 本轮真实实现

管理端 PR #411：
- 仓库：`jake1012wj/onevue-admin`
- branch：`fix/admin-route-pane-overflow-scroll-20261209`
- 基线：`4052b32e6340adeeb0d0d176a78e3e758a13a340`
- commit：`be15c101f651db6214edea458001fd1e39557d1a`
- 文件：`src/pages/admin/admin.css`
- 修改：路由容器从 `overflow:hidden` 调整为 `overflow:auto`，并增加 `min-width:0`、`overscroll-behavior:contain`、`scrollbar-gutter:stable`。
- PR：`https://github.com/jake1012wj/onevue-admin/pull/411`，Open / Draft，1 commit，1 changed file。

该改动仅提供路由层兜底滚动，保留现有表格/树的内部滚动；不能据此声称所有嵌套滚动场景已通过浏览器验收。npm build、lint、Playwright 和本地 Self-hosted Runner 均为 `NOT_RUN`。后续必须覆盖长页面、长表单、树节点、宽表格、窄屏、滚动边界、Drawer/Modal 与固定分页。


## 14. 统一主框架第一阶段产品代码落地（2026-12-09）

### 14.1 目标调整

实施目标由“每个页面各自适配规则”升级为“统一主框架作为新页面默认入口”。标准业务页面只声明业务数据、列、查询和动作；框架统一负责页面骨架、数据视图、分页、树表模式、布局、反馈状态和滚动边界。只有画布、流程设计器等具有特殊交互模型的页面允许申请受控例外，仍继承全局主题、权限、国际化、审计和滚动契约。

### 14.2 Admin 产品代码提交

仓库：`jake1012wj/onevue-admin`

- PR：`https://github.com/jake1012wj/onevue-admin/pull/412`
- branch：`feat/admin-main-framework-foundation-20261209`
- base SHA：`4052b32e6340adeeb0d0d176a78e3e758a13a340`
- 最新已知 HEAD：`be8ab5259d7b5b42d70b8e767153fdde8de55295`
- PR 状态：Open / Draft，未合并。

新增代码：
- `src/pages/admin/components/framework/AdminPage.tsx`：统一页面标题、描述、操作区和内容容器。
- `src/pages/admin/components/framework/AdminDataView.tsx`：普通表格/树形表格共用的数据视图入口与受控分页契约。
- `src/pages/admin/components/framework/AdminListPage.tsx`：标准 CRUD/资源列表的一站式组合入口。
- `src/pages/admin/components/framework/index.ts`：统一导出入口。
- `src/pages/admin/components/framework/admin-framework.css`：页面骨架、数据视图、最小宽高和窄屏布局。

标准页面示例：

```tsx
<AdminListPage
  title={title}
  columns={columns}
  dataSource={rows}
  rowKey="id"
  pagination={pagination}
/>
```

树形数据通过 `mode="tree-table"` 与 `childrenColumnName` 声明数据模式，复用统一表格契约；树导航、权限勾选树、TreeSelect 仍须按各自交互语义提供专用适配器，不能把 AntD Table 的树数据模式误当成树组件体系已经全部统一。

### 14.3 主框架静态门禁升级

同一 PR 增强：
- `tools/check-admin-page-standard.mjs`：新增/修改的标准列表页必须通过 `AdminListPage`；禁止页面同时使用标准入口又直接渲染底层 Table/AdminTable/AdminPagedTable。
- 特殊交互页面可使用 `@admin-page-special: <明确业务原因>` 声明受控例外，原因长度不足时拒绝通过。
- 保留对潜在 bigint 主键精度损失的 Number 转换检测。
- `tools/check-admin-page-standard.test.mjs`：更新为覆盖标准入口通过、旧式直接拼装拒绝、特殊页面合理例外、例外理由过短拒绝、底层表格绕行和 bigint 风险。

门禁只检查 PR 本次变更页面，避免把存量页面债务错误归因给无关 PR；后续仍需扩大到新增页面创建、组件导入边界与全仓治理。

### 14.4 明确未完成项

本阶段是主框架基础层，不代表旧组件已经合并或所有页面已经迁移：
- `AdminTable`、`AdminTablePanel`、`AdminPagedTable` 仍是存量独立实现，尚未完全收敛。
- 列偏好持久化、统一查询/排序/选择 Hook、远端数据源竞态管理、批量操作、统一 Cell Renderer 尚未迁入新内核。
- TreeNavigation、TreeTable、CheckTree、TreeSelect 适配器尚未完整实现。
- PermissionPage、MenuPage、OfficePage、RolePage 尚未完成样板迁移。
- 全站页面仍未完成统一入口改造。

### 14.5 验收状态

本阶段只记录 GitHub 源码提交与静态阅读证据。以下运行验收均为 `NOT_RUN`：
- `npm run build`
- `npm run lint`
- `npm run check:admin-page-standard`
- `npm run test:unit:admin-page-standard`
- Playwright / 独立 BrowserContext E2E
- 本地 `onevue-mac` Self-hosted Runner

PR #412 保持 Draft，不合并、不部署。后续优先级：先将旧表格能力迁入统一内核，再迁移 Permission/Menu/Office/Role 四类样板页面，最后强制全站新页面只通过统一主框架创建。


## 15. 统一服务端数据源 Hook 补充（2026-12-09）

Admin 主框架 PR #412 后续增加：

- `useAdminDataSource<T, Q>`：统一查询条件、服务端分页、排序、加载、错误和刷新状态。
- 使用请求序号丢弃过期响应，避免快速筛选/翻页时旧请求覆盖新结果。
- 当筛选后服务端 total 缩小、当前页越界时，清空过期页数据并回到最后一个有效页重新请求。
- 标准 `AdminDataView` 与 `AdminListPage` 要求显式提供稳定 `rowKey`，不允许隐式依赖数组下标。
- Hook 的 `load` 回调要求由调用方通过 `useCallback` 稳定引用，避免请求 effect 因函数身份变化而重复触发。

当前 Admin PR #412 最新源码：
- branch：`feat/admin-main-framework-foundation-20261209`
- HEAD：`f2c9b4e7f7b73e379dfa8b4e31b27fe4b1fbf1a6`
- 新增/修改覆盖主框架、远端数据源、静态门禁和门禁单测。
- Hosted workflow `48227333536`：三个 build/门禁 Job 为 FAILURE；两个认证 E2E 因依赖失败而 SKIPPED。
- 对失败 Job 执行了仅重跑失败任务：run `48227333536` attempt 2 仍为 FAILURE；三个失败 Job 的 steps API 仍为空，日志下载仍为 `404 BlobNotFound`，失败根因 `UNKNOWN / NOT_VERIFIED`。
- 本地 build、lint、门禁单测、Playwright 和 Self-hosted Runner 均为 `NOT_RUN`。

这意味着门禁与数据源能力已进入源码，但尚不能宣称主框架通过 CI 或已迁移任何存量页面。后续先查明 CI 失败，再迁移 Permission/Menu/Office/Role 样板。


## 16. 本轮前后端并行增量（2026-12-09）

### Admin 前端主框架

- 分支：`feat/admin-main-framework-foundation-20261209`
- 最新 HEAD：`cea7a65aa38301032c421b974e7a6fb83413de75`
- 本轮修复 `useAdminDataSource`：当 `enabled` 从 true 切换为 false 时，递增请求序号使在途响应失效，并清除残留 loading，避免禁用后界面永久显示加载中。
- 标准数据源仍要求调用方通过 `useCallback` 稳定 load；分页由服务端返回，不进行静默客户端切片。
- PR #412 仍 Open/Draft；当前 HEAD 没有可确认的新 workflow run，不能将上轮失败或新提交标记为通过。
- 上轮失败 run `48227333536` 对应旧 HEAD `f2c9b4e7f7b73e379dfa8b4e31b27fe4b1fbf1a6`，重跑 attempt 2 仍失败；三个失败 Job 的步骤和日志无法取回，根因仍 `UNKNOWN / NOT_VERIFIED`。
- 新 HEAD 的 build/lint/guard/unit/Playwright/Self-hosted Runner 均 `NOT_RUN`。
- 旧组件收敛和 Permission/Menu/Office/Role 页面迁移尚未开始。

### Backend A2 Outbox Worker

- 分支：`feat/auth-version-outbox-a2-worker-projection-20261209`
- 最新 HEAD：`4cc9e5b414835f980e42bb232c3d43a2dda78dc9`
- 本轮在 Redis 投影前、投影后确认前分别续租，减少批量队列等待和慢 Redis 导致租约失效的风险。
- 旧 Worker 检测到租约失效时不再写 RETRY/DEAD；对状态更新返回 false 记录告警。
- 增加租约失效不投影、不确认的单测覆盖。
- PR #1573 仍 Open/Draft；workflow `48228806155` 当前 Pending。
- Maven、PostgreSQL、Redis、多实例故障注入及本地 Self-hosted Runner 均 `NOT_RUN`。
- A3 授权写入口的 DB auth_version bump + Outbox insert 同事务闭环仍未实施；不能把 Worker 基础设施描述为生产撤权闭环。

### 本轮风险判断

- 前端 CI 失败根因未取回，禁止猜测性修复。
- 后端 Worker 的续租与 fencing 仍需真实 PG/Redis 集成测试验证；单元测试源码存在不等于已执行。
- 两条产品分支均未合并、未部署；Worker 默认关闭。


## 17. 管理端门禁升级为 TypeScript AST（2026-12-09）

Admin PR #412 本轮继续强化页面门禁：

- 将 `tools/check-admin-page-standard.mjs` 从 TSX 正则扫描升级为 TypeScript AST 解析。
- AST 识别 JSX 组件节点，避免注释或普通字符串中的 `<Table>` 文本触发误报。
- 识别 Ant Design `Table` 的命名导入别名，例如 `Table as DataTable`。
- 识别统一入口 `AdminListPage` 的命名导入别名，但要求导入来源路径包含 `framework`，避免从 legacy/fake 模块伪造标准入口。
- 通过 AST 检查标准入口本身是否提供 `rowKey`，以及是否同时直接渲染底层表格。
- 识别 `React.createElement(TableAlias, props)` 绕过 JSX 的底层表格渲染，并纳入门禁测试。
- 保留 bigint 主键 Number 转换检查。
- 增加 AST 别名、伪造入口、注释文本不应误判的测试用例。
- CI 的门禁单测与变更检查 Job 显式安装 TypeScript parser 依赖（npm ci）。

最新 Admin PR #412 HEAD：
- `c13239dc56b4cde11b56e4bfdcaac3b2b5b37749`
- 20 commits / 9 files / +595 lines。
- 本地 TypeScript parser、门禁单测、build、lint 尚未执行；标记 `NOT_RUN`。
- 此 HEAD 对应 Hosted workflow `48229365304`：`completed / FAILURE`；Typecheck and build、Changed admin page standard、Admin page standard unit tests 三个 Job 均失败，两个认证 E2E 因依赖失败而 SKIPPED。
- 三个失败 Job 的 steps API 均为空，日志下载均返回 `404 BlobNotFound`，失败根因仍 `UNKNOWN / NOT_VERIFIED`。
- AST 当前识别命名导入、AntD namespace Table 和 React.createElement；复杂自定义 wrapper 传递、默认组件导入仍需继续审查，不将静态门禁描述为形式化证明。

前端统一框架仍未迁移 Permission/Menu/Office/Role 存量页面；旧表格组件能力收敛仍待实施。


## 18. 最新验收重跑状态（2026-12-09）

Admin PR #412 当前 HEAD `c13239dc56b4cde11b56e4bfdcaac3b2b5b37749`，workflow run `48229365304`。

- 对失败任务执行了仅重跑失败 Job 的操作，GitHub 返回请求成功。
- 最新 attempt 仍为 FAILURE：Typecheck and build、Admin page standard unit tests、Changed admin page standard 三个 Job 失败；两个认证 E2E 仍因 build 依赖失败而 SKIPPED。
- 最新 Job IDs：`148055943510`、`148055943886`、`148055943897`。
- 三个最新 Job 的 steps 均不可读取，日志下载仍返回 `404 BlobNotFound`；因此失败根因继续标记 `UNKNOWN / NOT_VERIFIED`，不得归因于 TS AST、npm 安装或源码。
- Workflow artifacts 列表为空，当前没有可下载的诊断 artifact。
- 未对前端做猜测性改动；TypeScript 编译、门禁测试、build、lint、Playwright 和本地 Runner 均仍为 `NOT_RUN`。

这轮重跑没有提供可诊断证据，后续应先修复 CI 诊断产物/日志可用性或由本地可信 Runner 复现，再决定是否改源码。不得把“重跑请求成功”误写为 CI 通过。
