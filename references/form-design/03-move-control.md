# 移动控件位置 / 调整字段顺序

> 入口：设计表单 > 表单设计。**不要用拖拽调整顺序**，实测会破坏「一行多列」布局。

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
   - **表单控件统一「1 行 3 列」**：不允许出现整行单字段（除非字段总数为 1），也不允许一行放 4 个以上；字段数超过 3 的倍数时，最后一行补 `null` 到 3 格。
   - 子表、标签页、分组标题、描述说明等全宽布局控件单独占整行，不计入三列分组；其内部字段同样每行 3 个。
4. `POST /v1/formdesign/save`（`Content-Type: application/json;charset=UTF-8`），body 必填：
   `engineCode`（`GET /v1/engine/info` 的 `returnData.engineCode`）、`appCode`（URL `/nx/designer/form/{appId}/...` 中的 appId）、`schemaCode`、`parentCode`（load 返回）、`displayName`、`summary:""`、`icon`（原保存请求里的值，如 `icon-cgfk`）、`nodeType:200`、`nameSchema`（load 返回）、`enableFormSNS` / `enableTask` / `enableDataLog` / `enableDataAcl`（load 返回布尔）、`treeStructureControlCode:""`、`pcLayout` / `mobileLayout`、`nodeVisible:1`、`associationMappings:{}`、`describeImageList:[]`、`changedControlIds:[]`、`formControls`（重建后的数组）、`controlSettings`（load 返回）、`jsCode:""`、`behindCode:""`。
5. 返回 `{"returnData":{"schemaCode":"..."},"successful":true}` 即成功。

**验证（A 级）**：刷新设计器看画布三列排列；再 GET `formdesign/load` 回读，检查：每行非空字段数 ≤3、每个字段 `ParentKey === 所在行 Key`、没有顶层游离字段。
**注意**：若表单未开放手工新增（列表页无「新增」按钮），"打开新增页验证"无法做，用"设计器画布截图 + 布局数据回读"替代并在汇报中说明。

**新增字段（接口重建时一并插入）**
1. **模板只能从本表单取**：同类型控件（单行文本/数字/关联表单）直接复制本表单已有节点的 `Options`，改 `Key`、`Options.DataField`、`Options.DisplayName` 即可。**不要把其他表单的字段节点放进本表字段池**——`SeqNo`、`ProductName` 这类编码跨表单重复，会覆盖本表同名字段（实测把采购订单的 `SeqNo` 混进来后，流水表单第 1 列变成「采购单号」）。
2. 需要参照其他表单的属性时（如数值控件的小数位），**只读取值、不保留节点**：`GET formdesign/load` 解析后取 `Options.DecimalPlaces`，再把本表数字控件的 `DecimalPlaces` 改成相同值（实测某表单采购单价 `DecimalPlaces=2`，以现场为准）。
3. 关联表单字段：复制本表已有 `FormQuery` 节点，改 `BOSchemaCode` + `BOSchemaInfo`（从目标表单的关联字段取，含 AppPackage/AppMenu），并**清空 `MappingControls`**，否则会变成"带出字段"而不是单纯关联。
4. 新字段 `Key` 与 `DataField` 保持一致且全表唯一；新增后字段总数可能超过 24（8 行×3 列），要按 `Math.ceil(字段数/3)` 新建 FormLayout 容器。
5. **新增字段后必须同步列表视图**：`view/designer/load` 的 `list.columns` 不会自动带上新字段，要手动插入列对象后 `view/designer/save`，否则列表页看不到。
