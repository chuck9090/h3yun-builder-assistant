# 自动化编辑器与批量接口

> 本文件由原配置手册按「页面 → 操作」拆分，入口与界面名称保留原文。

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
- 交叉核验：本地自动化规则配置中 `新增时赋值：` 出现次数 > 0，就说明一定有需要配的新增栏；`更新时赋值：` / `新增时赋值：` 数量应一一对应到界面的两个 tab。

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
