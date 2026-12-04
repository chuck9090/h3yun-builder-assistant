# 氚云后台页面结构与浏览器操作要点（实战总结）

> 本文来自实际操作 aib/Chrome 中氚云后台（`https://www.h3yun.com/nx/...`）的经验，用于让 AI 稳定地"点得中、改得对、验得了"。

## 1. 后台整体结构

```
左侧菜单（应用内）
  基础信息维护 / 物料与库存 / 研发与样品 / ... （分组，可折叠）
    └ 具体表单（点击进入该表单的数据列表）

主区域（表单列表页）
  工具栏：设计表单 | 新增 | 导入 | 导出 | 打印二维码 | 删除 | 更多 | 行高 | 字段配置 | 排序 | 筛选
  数据表格 + 分页（"共 N 条" 可作为数据量断言）

设计器（点「设计表单」后进入，独立 URL）
  顶部 tab：表单设计 | 流程设计 | 列表设计 | 表单设置
  表单设计子 tab：图形设计 | 后端代码 | 前端代码 | 新手引导 | 样式设置 | 保存
```

关键 URL：
- 应用/表单列表：`/nx/application/{appId}/{schemaCode}`
- 表单设计器：`/nx/designer/form/{appId}/{schemaCode}`
- 流程设计器：`/pc/workflow-designer.html?id={schemaCode}`（从设计器内嵌打开）

## 2. 表单设计器（图形设计）结构

| 区域 | 说明 |
|---|---|
| 左侧控件库 | 基础控件 / 布局控件 / 系统控件 / 高级控件 / 扩展控件；可拖入画布 |
| 中间画布 | 控件卡片，包含标题（`.control-adapter__label-name` 或 `.h3-form-label__name`）和内容 |
| 右侧面板 | tab「控件属性 / 表单属性」；选中控件后显示控件属性 |
| 右上 | `样式设置` `保存` |

控件属性常见行（`div.attribute-row`，名称在 `.attribute-name`）：
`控件编码` `控件名称` `副标题` `控件定义` `隐藏条件` `默认值` `格式` `输入范围限定` `条件样式` `校验`（不允许重复录入）`扫码` `输入框提示` `悬浮提示`

**注意：控件属性里没有「必填」开关**。必填在字段权限 / 流程节点操作权限（见 SKILL.md 1.1）。

### 2.1 选中控件

- 点击控件标题元素（例如 `[data-field="...F0000011"]` 的 `.h3-form-label__name`）。
- 选中后右侧面板出现该控件属性；用 `控件编码` 反查确认选对了（与目标字段编码一致）。

### 2.2 配置隐藏条件（高频、易错）

1. 控件属性 →「隐藏条件」行右侧 `+`（`div.attribute-row.display-rule .h3-custom-button`）。
2. 弹窗左侧是可折叠的「当前表单」字段树 + 「组织机构」「角色」。
3. **必须先滚动左侧列表**（`.field-list-content`，`scrollTop` 设到目标字段可见），再点击目标字段；否则点击坐标会落到别的元素上（常见现象：把分组折叠了、或什么都没插入）。
4. 点击成功后，编辑区出现一个 `CodeMirror-widget cm-field` 的字段 token，回读文本形如 `借用对象`；保存后面板显示为 `{借用对象}`。
5. 在 token 后用键盘补充运算符和值，例如 ` != "借用人"`。CodeMirror 里可能出现换行，平台保存时会规范化，不影响结果。
6. 点`确定` → 回读 `.attribute-row.display-rule` 的文本，确认变为 `{字段} != "值"`。
7. 语义：「满足条件时隐藏」。要"仅在某值时显示"，条件写反（`!=`）。

### 2.3 公式 / 默认值 / 数据联动 / 提交校验

- 控件属性 →「默认值」下拉：`计算公式` 或 `数据联动`；公式型控件用「计算公式」；表单设置 → 提交校验也用同一个公式弹窗。
- 弹窗左侧「当前表单」是**独立滚动列表**（`.field-list-content`，`scrollTop` 控制），**控件多时目标字段在视口外，必须先滚动再点**：
  - 不滚动直接按坐标点，会点到别的元素（表现为"点了没反应"或把「当前表单」分组点折叠了）；
  - 列表上方有 `请输入搜索内容`，可直接输入字段名过滤，比滚动更稳。
- 点击字段会插入 `CodeMirror-widget cm-field` 的 token（保存后显示为 `{字段}`）；**不要手打字段名**。
- 公式型控件（高级控件）额外有「类型」「仅展示」，类型保存后不可改。

### 2.4 保存

- 点右上 `保存`（`.nav-bar__btn` 或 `button:text("保存")` 附近，坐标约 x=1869,y=72）。
- 成功提示为顶部消息 `保存成功`（`.ant-message-notice`）。
- **保存后刷新页面回读**：重新选中控件/节点看配置是否持久化。

### 2.5 调整字段顺序 / 三列布局（不要用拖拽）

**实测结论（2026-12，`sprint_160` 表单设计器）：拖拽会破坏三列布局，不要用。**
把字段拖到别的字段上，它会被插入到外层 `control-container`，**脱离「一行多列」容器**，宽度变成整行（1308px），`ParentKey` 也不再指向任何 FormLayout。换落点（目标中心/左缘/右缘/行尾空白格、"先拖出再拖回"）结果都一样。

正确做法是用接口整组重建，一次到位：

1. `GET /v1/formdesign/load?schemaCode={schemaCode}` → `returnData.designContent` 是 **JSON 字符串**。解析后是一个节点数组：
   - 每行 = `{ Type:102, Options:{ ControlKey:"FormLayout", Layout:"threeCols", PercentageBlock:"threeCols-111" }, Key, ChildControls:[...] }`；
   - `ChildControls` 直接放字段节点（1~3 个），**不是列容器**；
   - 单字段独立块（如批次号）可能是顶层节点，`ParentKey` 为空。
2. 收集全部字段节点（各 `ChildControls` 的非空项 + 顶层独立节点），按目标顺序排列。
3. 每 3 个字段重建一行：复用原 FormLayout 的 `Key`/`Options`，`ChildControls` 填字段节点（不足 3 个补 `null`），并**逐个把字段的 `ParentKey` 改成该行 Key**。
4. `POST /v1/formdesign/save`（`Content-Type: application/json;charset=UTF-8`），body 必填：
   `engineCode`（`GET /v1/engine/info` 的 `returnData.engineCode`）、`appCode`（URL `/nx/designer/form/{appId}/...` 中的 appId）、`schemaCode`、`parentCode`（load 返回）、`displayName`、`summary:""`、`icon`（原保存请求里的值，如 `icon-cgfk`）、`nodeType:200`、`nameSchema`（load 返回）、`enableFormSNS` / `enableTask` / `enableDataLog` / `enableDataAcl`（load 返回布尔）、`treeStructureControlCode:""`、`pcLayout` / `mobileLayout`、`nodeVisible:1`、`associationMappings:{}`、`describeImageList:[]`、`changedControlIds:[]`、`formControls`（重建后的数组）、`controlSettings`（load 返回）、`jsCode:""`、`behindCode:""`。
5. 返回 `{"returnData":{"schemaCode":"..."},"successful":true}` 即成功。

**验证（A 级）**：刷新设计器看画布三列排列；再 GET `formdesign/load` 回读，检查：每行非空字段数 ≤3、每个字段 `ParentKey === 所在行 Key`、没有顶层游离字段。
**注意**：若表单未开放手工新增（列表页无「新增」按钮），"打开新增页验证"无法做，用"设计器画布截图 + 布局数据回读"替代并在汇报中说明。

**新增字段（接口重建时一并插入）**
1. **模板只能从本表单取**：同类型控件（单行文本/数字/关联表单）直接复制本表单已有节点的 `Options`，改 `Key`、`Options.DataField`、`Options.DisplayName` 即可。**不要把其他表单的字段节点放进本表字段池**——`SeqNo`、`ProductName` 这类编码跨表单重复，会覆盖本表同名字段（实测把采购订单的 `SeqNo` 混进来后，流水表单第 1 列变成「采购单号」）。
2. 需要参照其他表单的属性时（如采购单价的小数位），**只读取值、不保留节点**：`GET formdesign/load` 解析后取 `Options.DecimalPlaces`，再把本表数字控件的 `DecimalPlaces` 改成相同值（华锐项目采购单价=2）。
3. 关联表单字段：复制本表已有 `FormQuery` 节点，改 `BOSchemaCode` + `BOSchemaInfo`（从目标表单的关联字段取，含 AppPackage/AppMenu），并**清空 `MappingControls`**，否则会变成"带出字段"而不是单纯关联。
4. 新字段 `Key` 与 `DataField` 保持一致且全表唯一；新增后字段总数可能超过 24（8 行×3 列），要按 `Math.ceil(字段数/3)` 新建 FormLayout 容器。
5. **新增字段后必须同步列表视图**：`view/designer/load` 的 `list.columns` 不会自动带上新字段，要手动插入列对象后 `view/designer/save`，否则列表页看不到。

## 3. 流程设计器结构

| 区域 | 说明 |
|---|---|
| 左侧 | 节点库：经办节点 / 审批节点 / 汇合点 / 抄送节点 / 子流程 / 连接线 |
| 中间画布 | 开始 → 发起节点 → … → 结束 |
| 右上 | `关闭流程`（若已启用）、`保存`（`.btnSave`） |
| 右侧 | tab「节点属性 / 流程属性」 |

选中节点后，节点属性：
- `节点编码`、`节点名称`
- `基础设置` / `高级设置` 两个子 tab
- 基础设置内含：`经办人`、**`操作权限`**（表格列：可见 / 可写 / 必填 / 打印 / 下载）
- 高级设置内含：`功能按钮`（暂存/提交/转交/退回/打印/重命名）、超时处理、通知等

### 3.1 操作权限表格操作要点

- 表格选择器：`table.property-permissions-table`
- 每行：`tr[item-name="{schemaCode}.{fieldCode}"]`，字段名在 `td.PropertyTitle`（子表字段显示 `子表名.字段名`）
- 每行 4 个 checkbox（`input[data-index]`：0=可见,1=可写,2=必填,3=打印，部分表单还有下载）
- checkbox 的 `input` 被 CSS 隐藏（`getBoundingClientRect()` 可能为 0），**要点 `label[for=...]` 或坐标点可见方框**
- 行可能在滚动区内：先 `scrollIntoView({block:'center'})` 再点
- 改完 `保存`，刷新后重新选中节点，回读 `checked` 状态验证

### 3.2 权限语义

| 列 | 含义 |
|---|---|
| 可见 | 该节点处理人能否看到字段 |
| 可写 | 能否编辑 |
| 必填 | 提交时是否必填（必填必然可写） |
| 打印 | 是否允许打印 |
| 下载 | 是否允许下载（部分表单） |

## 4. 表单设置页结构

左侧导航：`字段权限` `提交校验` `导入规则` `AI能力` `表单详情页` `打印模板` `消息提醒` `功能按钮` `关联表单管理` `表单外链` `自动化`。

- 「字段权限」页若出现黄色提示"当前表单已开启流程，请在【流程设计 - 流程节点】中设置新增发起字段权限"，说明此页对已开流程表单不生效。
- 「提交校验」空态文案："您还没添加任何提交校验规则 / 在提交表单时，触发校验规则的数据将不允许提交 → 立即设置"。
- 「打印模板」空态文案："您还没添加任何自定义打印模板 / 可以对表单内的字段进行自由的排版用于日常单据的打印"。点 `立即设置` 后弹出画布选择：**`Excel 画布`（标注"推荐"，客户现场统一用这个）** / `空白画布`。选完进入打印设计器，保存后还要给角色分配模板权限，并在流程节点 `高级设置 > 功能按钮` 开启 `打印`。

### 4.1 打印设计器（Excel 画布）操作要点

**界面**：左侧控件区（`业务字段` / `流程字段` / `系统字段` / `其他字段`）、中间表格画布（列 A、B… 行 1、2…，灰色区为不可打印区）、右侧 `模板设置`（打印类型、打印模式、纸张大小/方向/页边距、页眉页脚、背景图）、顶部工具栏（字体、字号、加粗/斜体/下划线、颜色、对齐、边框、合并单元格）。

**画布单元格可以双击进入编辑**：双击普通单元格会出现 `textarea.content-edit`（可输入文字）；双击**富文本**单元格会打开「富文本编辑」弹窗。单击只选中、不进入编辑。单元格内容来源：手动双击输入、拖入的字段控件、拖入的 `子表`、`其他字段 → 富文本`。

**自动化批量编辑的写法**（键盘事件有时进不了 iframe，推荐用 JS）：

- 双击必须派发完整事件序列（连续两次 click 无效）：
  ```js
  const doc = document.querySelector('iframe.print-iframe').contentDocument;
  const cell = doc.querySelectorAll('div.wrap')[row * 20 + col]; // 20 = 画布列数
  const r = cell.getBoundingClientRect();
  const o = { bubbles:true, cancelable:true, view:doc.defaultView, clientX:r.x+r.width/2, clientY:r.y+r.height/2 };
  ['mousedown','mouseup','click','dblclick'].forEach(t => cell.dispatchEvent(new MouseEvent(t, o)));
  ```
- 富文本：编辑区是 `.print-designer-richText-box_left_content`，直接 `ed.innerHTML='<div>正文</div>'` + 派发 `input`，再点弹窗内文本为「确定」的 `button`。
- 普通单元格：双击后设 `textarea.content-edit` 的 `value`，再点其它单元格（失焦）提交。
- 打印设计器整体在 `iframe.print-iframe` 内，页面坐标 = iframe 内坐标 + 偏移（常见 y≈48）。

**关键：字段控件默认占 2 个单元格**（左格字段名、右格 `${字段}` 值）。所以“标签 + 值”这种单据头，正确做法不是把标签和字段各拖一格，而是：

1. 先框选并**合并单元格**（右键 `合并单元格`，或工具栏合并按钮）；
2. 左侧 `其他字段` → `富文本`，拖进该合并格；
3. 弹出的 `富文本编辑` 里手写标签文字，把光标停在要取值处，点右侧 `业务字段` / `系统字段` 的字段插入占位符，得到 `出库编号：${领料单号}`；
4. `确定` → `保存`。双击该单元格可再次编辑。

**其它要点**：

- 单元格宽度/行高：右键列头/行头 → `列宽` / `行高`（单位 mm），会作用于当前选中的列/行区域。
- 边框：工具栏边框按钮 → `左边框/右边框/上边框/下边框/外边框/全边框/无边框`，下面还有 `线条`、`线条颜色`；只画单侧的写法（如仅 `bottom`）常用来做“字段下方的下划线”。
- 富文本里插入字段：光标定位 → 点右侧 `业务字段`/`系统字段` 的字段名 → 生成 `需方：${需方}` 这样的占位符，可和静态文字混排。占位符底层是 `<span fieldtype="Text" fieldcode="F0000904" contenteditable="false">${需方}</span>`，`fieldcode` 必须是真实字段编码；批量写入可直接拼这段 HTML（见 02 文档 3.6.1/3.6.2）。
- 合并单元格后，被合并覆盖的格子在数据里不再存在；填内容只要写左上角那一格。
- `套打类` 的子表需要预留空白行：1 行绑字段 + N-1 行空白，超行自动换页；`文档类` 则按实际行数自适应。
- 空白行/空单元格的样式也会保存，不要以为“没内容就不用管”。

### 4.2 自动化编辑器（右侧抽屉）操作要点

**入口与卡片**：`表单设置 → 自动化` 打开规则列表。卡片是自定义组件，**a11y 快照里看不到**，且「编辑 / 复制 / 查看日志 / 删除」只在 hover 后出现。

- 定位卡片：`[...document.querySelectorAll('div.rulelist-item-box')]`，用 `innerText.split('\n')[0]` 取标题。
- 打开编辑器：先 `hover` 卡片（`div.rulelist-item-box:has-text("规则名")`），再用 JS 取「编辑」按钮坐标点击；直接按文本点 `编辑` 常报 "no visible box"。
- 规则名不统一：写流水的自动化可能叫 `同步出入库流水`、`同步入库流水`、`生效新增出入库流水`、`同步调出流水` 等，**按"目标表单=出入库流水"筛，不要按名字猜**。

**滚动：页面里有两个滚动容器，滚错容器是最大陷阱。**

| 容器 | 选择器 | 说明 |
|---|---|---|
| 右侧编辑器 | `.ant-drawer-body` | **内容都在这里，要滚的是它** |
| 左侧规则列表 | `.rulelist-container` | 也可滚动，宽约 950，x≈608 |

通用写法：`document.querySelector('.ant-drawer-body').scrollTop = N`。若用"找第一个可滚动 div"的方式，会选中左侧列表，表现为"滚了但右侧内容没变"。

**懒加载**：抽屉刚打开时步骤内容是空的。必须先滚一次 `.ant-drawer-body`（如 `scrollTop=600` 再 `=1300`），`主表筛选条件` / `主表字段赋值` 才会渲染出来。

**核心坑：每个「更新数据」步骤有 `更新数据` / `新增数据` 两个 tab，tab 行会被滚出视口，导致漏配。**

- tab 行紧贴在 `*主表字段赋值` 标题**上方**；一旦滚到赋值列表中部/底部，tab 行就离开视口，界面看起来只有一栏 → 只配了更新、漏了新增。
- 是否出现两个 tab，由 `主表字段赋值` 右侧的复选框 **「无可更新数据时新增」** 决定：
  - 勾选 → **必须同时配「更新数据」和「新增数据」两栏**，否则新建流水时字段为空；
  - 未勾选 → 只有「更新数据」一栏。
- 正确顺序：先把 `更新数据` 栏配全 → 需要新增时勾选 `无可更新数据时新增` → 再切到 `新增数据` 栏核对。
- **勾选该复选框时，系统会把 `更新数据` 栏的赋值整体复制到 `新增数据` 栏**（含手工新增的字段行），通常勾完就已齐全，只需核对并补差异行——**不要从空栏一行行重配**。
- 反向操作（取消勾选）会丢掉 `新增数据` 栏，取消前先确认业务上不再需要"找不到就新增"。
- 交叉核验：本地 `automation.md` 中 `新增时赋值：` 出现次数 > 0，就说明一定有需要配的新增栏；`更新时赋值：` / `新增时赋值：` 数量应一一对应到界面的两个 tab。

**赋值行与下拉的坐标规律**（视口 1920×889 实测；行高≈39，列中心 x 固定）：

| 列 | 中心 x |
|---|---|
| 目标表单字段 | 1133 |
| 赋值方式（设为/清空…） | 1380 |
| 匹配类型（字段/固定值/公式计算/拆分值） | 1546 |
| 匹配值 | 1710 |

- 匹配类型下拉展开后：`字段` ≈ 行 y+45，`固定值` ≈ 行 y+69，`公式计算` ≈ 行 y+93。
- 匹配值（单选项）下拉：`入库` ≈ 行 y+39，`出库` ≈ 行 y+75。
- 行靠近视口底部时下拉会向上翻，上述偏移失效，必须以截图为准。

**`+ 字段` 面板（字段多选）**：

- 点列表末尾的 `+ 字段` 弹出浮层，内容为 `全选 / 拥有者 / 所属部门 / 出入库日期 / 出入库人员 / 出入库方向 / 调拨出库仓库 / 出入库物料 …`，勾选即插入一行。
- **浮层位置随 `+ 字段` 所在位置变化，不要用固定偏移盲点**：点偏会误加相邻字段（如把「出入库方向」点成「调拨出库仓库」）。
- 误加的处理：点该行行尾的删除图标（`.auto-delete-o`，x≈1873）立即删除，不要让脏行留在配置里。
- 勾选后浮层常不会自动关闭，需再点一下其它控件或按 `Escape`。

**保存与验证**：

- 抽屉右下角是 `取消` / `更新`；**无改动时 `更新` 是禁用灰态**，别误以为按钮坏了。
- 保存成功：右上角 toast `更新成功`，规则卡片上的修改人/时间刷新为当前账号与时间。
- A 级验证：重新打开该规则，回到 `主表字段赋值`，确认两个 tab 里都有目标字段行且取值正确。

### 4.3 自动化规则批量读取与修改（接口）

**读取规则（不需要逐条打开抽屉）**
- 页面：`/nx/application/{appCode}?page=automation`，规则列表在 iframe `#/automation-group?appcode={appCode}`。
- 接口：`POST /Automatic/OnAction`，`Content-Type: application/x-www-form-urlencoded`，body 为 `PostData=` + `encodeURIComponent(JSON.stringify({ ActionName, ... }))`。
- 列表：`{ ActionName:"LoadTriggersByAppCode", AppCode }` → `ReturnData.Triggers[].TriggerModels[]`。
- 单条：`{ ActionName:"LoadTrigger", ObjectId }`（**参数名必须是 ObjectId**，用 Id 会报“自动化已经被删除”）→ `ReturnData.Trigger`。
- 判读目标表单：`Action.RequestMapping.TargetSchemaValue = [appCode, schemaCode, schemaCode]`。
- 判读赋值：`RequestMapping.UpdateFieldMappings`（更新栏）/ `InsertFieldMappings`（新增栏），元素 `{ SourceField, SourceType, TargetField, ValueSetType, Extension }`。

**保存规则**
- `{ ActionName:"SaveTrigger", SchemaCode, AppCode, Operation:"isUpdate" }` + **完整 Trigger 对象**（LoadTrigger 的结果，改完再整体回传）。`Operation` 新增时为 `"isAdd"`。
- 成功返回 `Successful:true`；保存后必须再 LoadTrigger 回读。

**关联表单字段取值（关键）**
- 不要拼三跳长路径（`关联字段@1.字段` 会报 `ConvertToPropertyMappingSettingValue sourceField error`）。
- 正确写法：`SourceField` 只写关联字段本身（如 `...@1.ProductionMaterialsId`），**目标属性放 `Extension.AssociationPropertyName`**，例如
  `{ SourceField:"...@1.ProductionMaterialsId", SourceType:1, TargetField:"SpecificationModel", ValueSetType:1, Extension:{ AssociationPropertyName:"SpecificationModel" } }`。
- 批量核查某字段是否所有规则都赋值：遍历所有应用，按 `TargetSchemaValue` 过滤写目标表单的动作，再在两个映射数组里找 `TargetField`。

## 5. 列表页与新增表单

- 新增抽屉：`.ant-drawer-open`；字段标签类名在**列表页新增表单**里是 `.control-name`（不是设计器的 `.control-adapter__label-name`）。
- 必填标记：列头 `.header-column__title` 后的 `span.is-required`；主表字段标题前的 `*`。
- 子表列头：`.header-column__title`（子表字段），主表字段标签：`.control-name`。
- 退出：`Escape` → 若弹"确定退出编辑？"点`确定`；若弹"上次有未完成的填写内容，是否继续？"点`放弃`。
- 新增后不要提交，避免产生脏数据；验证完即退出。

### 5.1 列表设计：列顺序调整（接口，比拖拽稳）

- 入口 URL：`/nx/designer/view/{appId}/{schemaCode}`，右上 `保存`。
- `GET /v1/view/designer/load?schemaCode={schemaCode}` → `returnData[0]` 是视图对象；**列顺序就是 `list.columns` 数组顺序**，元素含 `propertyName / displayName / visible / width / fixed`。
- 调整数组顺序后 `POST /v1/view/designer/save`，body `{ "schemaCode": "...", "viewSettings": [ 视图对象 ] }`，返回 `successful:true`。
- 提交前先备份整个视图对象；**在「显示字段」里点删除会真正移除列**，重排时如需保留要手动补回：
  `{ childColumns:null, isChild:false, propertyName:"BatchNumber", displayName:null, visible:true, width:0, fixed:false }`。
- 无改动时点「保存」**不会发请求**（前端判空），不要靠"无改动保存"抓包；要抓格式就先做一个可逆改动（删一列/加一列）。
- 验证（A 级）：刷新列表设计读 `.tg-header-name` 的 x 顺序；或再 GET `view/designer/load` 核对 `list.columns`。

## 6. 常见坑清单

| 现象 | 原因 | 处理 |
|---|---|---|
| 设计器控件属性找不到"必填" | 必填属于字段权限/节点操作权限 | 见 SKILL.md 1.1 |
| 隐藏条件"点了字段没反应" | 字段列表需滚动；或点到了折叠标题 | 先滚动 `.field-list-content`，再回读坐标点击 |
| 公式/隐藏条件左侧找不到目标字段，或点了没插入 | 列表未滚动到该字段、分组被折叠、或点到视口外坐标 | 用 `请输入搜索内容` 过滤字段名；确认「当前表单」分组展开；滚动后再点 |
| 手打字段名后条件不生效 | 公式/隐藏条件要求字段 token | 必须点击左侧字段插入 `{字段}` |
| 保存成功但刷新后配置回退 | 点错了按钮（点到帮助/预览），或未真正保存 | 认准 `保存` 按钮（提示 `保存成功`），保存后刷新回读 |
| 权限表格点不动 | checkbox 被隐藏 | 点 `label` 或坐标 |
| 表单设置里改字段权限无效 | 表单已开启流程 | 去流程节点操作权限改 |
| 新增表单字段标签抓不到 | 用了设计器类名 | 列表页用 `.control-name` |
| 打印画布里选中单元格打字没反应 | 画布不支持直接输入文字 | 用 `字段控件` / `子表` / `其他字段 → 富文本` 三种方式放内容 |
| 打印模板里“标签+值”被拆成两列、列宽绑死 | 字段控件默认占 2 格 | 合并单元格后改用 `富文本`，一格写 `标签：${字段}`（见 4.1） |
| 富文本双击打不开编辑弹窗 | 用了两次 click 或坐标单击 | 派发完整 `mousedown/mouseup/click/dblclick` 事件序列 |
| 打印明细区多出一行表头、合计行被挤走、字段显示 NaN/空白 | 用接口直接造了子表循环区域 | 子表区域在设计器里拖「子表/明细」生成；接口只做文本/样式微调 |
| 打印模板保存接口发布失败提示 TemplateCode 不能为空 | 发布接口参数名写错 | `/v1/toolkit/excelprint/template/publish` 的 body 用 `{templateCode}` |
| 加完字段，设计器画布/新增页看不到 | ① `ParentKey` 与所在容器不一致；②「一行多列」只渲染前 3 个字段；③ 字段被插到了别的分组 | ① 改 ParentKey 为容器 Key；② 多出的字段拆到新的「一行多列」容器（每容器最多 3 个）；③ 滚动到对应分组确认 |
| 拖拽字段排序后，字段变成整行、脱离三列 | 设计器把被拖字段插到外层 `control-container`，`ParentKey` 失效 | 不要拖拽；用 `formdesign/load` 的 `designContent` 重建 FormLayout 后调 `formdesign/save`（见 2.5） |
| 列表设计的列拖不动/顺序总是不对 | 列顺序以 `list.columns` 数组为准，拖拽不稳定 | 用 `view/designer/load` 改 `list.columns` 后调 `view/designer/save`（见 5.1） |
| 新增字段后，第 1 列/某字段名变成其他表单的叫法 | 从其他表单复制模板时，把它的节点也放进了本表字段池，同 `Key` 覆盖 | 字段池只从本表单取；其他表单只读取属性值（见 2.5 新增字段） |
| 新增字段后列表页看不到新列 | 列表视图的 `list.columns` 不会自动加列 | 单独改 `view/designer/load` 的 `list.columns` 并保存（见 5.1） |
| 接口返回成功但页面没变化 | 无改动时前端不发保存请求；或页面未刷新 | 先做可逆改动再保存；或直接调 `formdesign/save` / `view/designer/save` 提交完整结构，再刷新回读 |
| 保存表单时报"表单提交校验中的字段被删除" | 提交校验规则引用的字段已不在表单里 | 恢复该字段；或先改/停用对应校验规则。接口保存时可用 `GET /v1/formdesign/load` 的完整 `designContent` 覆盖 `formControls` 再提交 |
| 提交时报"字段[x]数据[y]已经存在，不能重复提交" | 字段开启了"不允许重复录入"或数据已存在 | 查重后再提交；批量新增时注意去重 |
| 自动化"更新时赋值"配好了，但新建的流水/数据里该字段仍为空 | 漏配了「新增数据」tab（两个 tab 都要配） | 滚到 `*主表字段赋值` 标题处检查 `无可更新数据时新增` 是否勾选；勾选则两栏都配（见 4.2） |
| 滚动后自动化赋值区只剩一栏，找不到「新增数据」 | `更新数据 / 新增数据` 的 tab 行紧贴在赋值区上方，滚到列表中部就被滚出视口 | 把 `.ant-drawer-body` 往上滚到 `*主表字段赋值` 标题露出，再切 tab（见 4.2） |
| 在自动化抽屉里滚动，右侧内容不动/左侧列表却动了 | 页面里有两个滚动容器，滚错了 | 必须滚 `.ant-drawer-body`；左侧是 `.rulelist-container` |
| 点 `+ 字段` 后加进来的是相邻字段（如想要「出入库方向」却加了「调拨出库仓库」） | 字段多选浮层位置随 `+ 字段` 位置变化，用了固定坐标盲点 | 先截图确认浮层位置再点；误加的点行尾 `.auto-delete-o` 删除 |

## 7. 验证清单（改完必做）

**A 级：无副作用，必须做**
1. 刷新设计器 → 重新选中目标控件/节点 → 回读配置文本或 checkbox 状态。
2. **加完控件必须打开「新增」表单确认字段真的渲染出来**（标题 + 输入框都在）：只看不填不提交，切换条件选项看显隐、看列头必填星号。设计 JSON 里有字段 ≠ 界面能看到。
3. 列表页核对数据量（"共 N 条"）与关键字段值。
4. 退出时不留草稿、不提交测试数据。

**B 级：需写入数据，只有客户明确要求才做**
5. 暂存/提交一张测试单据，验证提交校验、必填拦截、流程流转。
6. 触发自动化或公式落库后，查执行记录与结果数据。
7. 验证完成后清理测试数据（删除或作废），并在汇报中说明。

**汇报格式**：配置项 / 位置 / 改前 / 改后 / 验证方式（A 级或 B 级）。未做 B 级验证时明确写"需提交数据才能验证，未执行"。
