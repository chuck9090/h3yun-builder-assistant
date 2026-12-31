# 历史数据处理（操作细节）

> 配合 `SKILL.md` 第六章使用。适用于「处理历史数据」「批量修复历史数据」或用户点名让本技能处理历史数据的场景。
> 核心方法：搭一个临时「数据处理」表单，把处理代码放进表单后端 OnLoad，通过列表「新增」触发执行；验证成功后把执行代码注释停用。

## 1. 触发与适用

| 触发说法 | 典型任务 |
|---|---|
| 处理一下历史数据 / 修复历史数据 / 批量改一批数据 | 批量修复字段值、按 Excel 清单更新记录、补写缺失字段 |
| 按这份清单更新/删除/新增业务数据 | 按名单更新部门/人员/金额、删除重复记录、补建业务对象 |
| 点名让 h3yun-builder-assistant 处理历史数据 | 直接按本文执行 |

**不适用**：需要业务规则/流程审批实时生效的日常单据操作（应走正常表单/自动化）；需要改表结构的（DDL 禁止）。

## 2. 前置确认（阻塞）

### 2.1 核对处理范围

1. 先用只读 SQL（`query_sql`）或页面查询，把目标记录查出来；
2. 列给用户确认：**将处理 N 条：旧值 → 新值 / 删除 N 条 / 新建 N 条**，并保留受影响记录的 `ObjectId` + 关键字段作为回滚依据；
3. 涉及报表口径的，先说明处理后会影响的报表/金额。

### 2.2 询问执行方式（必问）

用 `question` 弹窗，二选一：

| 方式 | 说明 | 适用 | 风险 |
|---|---|---|---|
| **SQL** | 直接对 `i_表单编码` 表执行 `UPDATE / INSERT / DELETE`（`SqlHelper.Execute(engine.Query, sql)`） | 批量字段修复、按 ObjectId 清单精确改 | 绕过业务规则/事件/操作日志；必须限定精确条件、可回滚 |
| **业务对象** | `H3.DataModel.BizObject` 的 `Create()` / `Update()` / `Remove()` | 需要触发业务规则、保留日志、少量数据 | 速度慢、字段编码多、依赖表单结构 |

默认建议业务对象；用户明确选择 SQL 且确认影响范围后再用 SQL。两者都不允许无条件改数据，也不允许 DDL。

### 2.3 备份

处理前保存一份受影响记录快照：`ObjectId`、关键字段旧值、记录数、金额合计。写入本地文件或记录在对话中；不能回滚的操作要先向用户说明。

## 3. 五步流程

### 第 1 步：新增数据处理表单

1. 打开应用后台：`/nx/application/{appCode}`；
2. 左侧「搜索表单」旁 `+` → `表单` → `新建空白表单`；
3. 设置表单名称（如「XXX数据处理（一次性）」）；
4. 添加至少一个「处理说明」单行文本字段并设为数据标题（数据标题必填）；
5. 点右上角`保存`，记录表单完整编码（保存后 URL 中的 `schemaCode`）。

### 第 2 步：写处理代码到表单后端 OnLoad 并保存

1. 设计器 → `表单设计` → `后端代码`；
2. 在 `OnLoad` 中写处理代码（模板见第 4 节）；
3. 点`保存`；
4. 回读确认：`POST /v1/codeeditor/loadcode {schemaCode, type:1}`，检查 `behindCode` 是否已保存（字段名以实际返回为准），不要只看页面提示。

> 注意：OnLoad 在**新增和编辑**打开表单时都会触发。代码必须幂等、只命中目标数据。写代码后不要再改表单结构并保存，避免代码被清空。

### 第 3 步：点击列表「新增」触发

1. 回到表单列表页：`/nx/application/{appCode}/{schemaCode}`；
2. 点工具栏`新增`，打开新增表单即触发 OnLoad 执行；
3. **不要填写、不要提交**，避免产生业务数据；
4. 执行后按 `Escape` 退出；如提示「确定退出编辑？」选`确定`。

### 第 4 步：检查是否处理成功

用 `query_sql` 回读目标表：

- 受影响条数是否等于预期；
- 目标字段值是否正确（逐条或分组核对）；
- 处理前后总量/金额是否一致；
- 涉及报表的，按报表口径再跑一次汇总 SQL 对账。

**不能以页面未报错作为成功判据。**

### 第 5 步：收尾

**成功**：

1. 给后端代码加注释：什么时候用、更新/创建/删除了什么、为什么、影响范围、如何再次执行（模板见第 5 节）；
2. 把执行语句注释掉（SQL 版注释 `SqlHelper.Execute` 一行；业务对象版注释 CRUD 调用）；
3. 保存并回读确认；
4. 临时表单保留或按用户要求删除（删除前确认）。

**失败**：

1. 保留现场，不盲目重复执行；
2. 用 `query_sql` 核对已改/未改的数据范围；
3. 把失败原因、影响范围、已执行情况告知用户；
4. 如已部分写入且不符合预期，先按备份数据回滚，再修代码重试。

## 4. 代码模板

### 4.1 SQL 更新模板（批量字段修复）

```csharp
using System;
using System.Collections.Generic;
using System.Text;
using H3;

public class 表单编码 : H3.SmartForm.SmartFormController
{
    public 表单编码(H3.SmartForm.SmartFormRequest request) : base(request)
    {
    }

    protected override void OnLoad(H3.SmartForm.LoadSmartFormResponse response)
    {
        base.OnLoad(response);

        // 只更新清单内的 ObjectId，且只修复空值，保证幂等
        string sql = "UPDATE i_表单编码 SET 字段编码 = CASE ObjectId "
            + "WHEN '记录1ObjectId' THEN '目标值1' "
            + "WHEN '记录2ObjectId' THEN '目标值2' "
            + "END WHERE ObjectId IN ('记录1ObjectId','记录2ObjectId') "
            + "AND (字段编码 IS NULL OR 字段编码 = '')";
        SqlHelper.Execute(this.Request.Engine.Query, sql);
    }

    protected override void OnSubmit(string actionName, H3.SmartForm.SmartFormPostValue postValue, H3.SmartForm.SubmitSmartFormResponse response)
    {
        base.OnSubmit(actionName, postValue, response);
    }
}
```

要点：

- `WHERE ObjectId IN (...)` 精确到记录；
- 加旧值条件（如 `AND (字段 IS NULL OR 字段 = '')`）保证重复执行不覆盖已维护数据；
- 部门/人员/合同等外键先查系统表/业务表拿 ObjectId，不要猜；
- SQL 字符串用单行拼接（平台对多行字符串敏感）。

### 4.2 SQL 删除模板（按精确条件）

```csharp
        string sql = "DELETE FROM i_表单编码 WHERE ObjectId IN ('记录1ObjectId','记录2ObjectId')";
        SqlHelper.Execute(this.Request.Engine.Query, sql);
```

删除前必须导出这些记录的完整快照（含子表），并确认没有关联数据依赖。

### 4.3 业务对象更新模板

```csharp
        H3.IEngine engine = this.Request.Engine;
        string systemUserId = H3.Organization.User.SystemUserId;
        H3.DataModel.BizObject bo = H3.DataModel.BizObject.Load(systemUserId, engine, "表单编码", "记录ObjectId", false);
        if(bo != null)
        {
            bo["字段编码"] = "目标值";
            bo.Update();
        }
```

### 4.4 业务对象创建模板

```csharp
        H3.IEngine engine = this.Request.Engine;
        string systemUserId = H3.Organization.User.SystemUserId;
        H3.DataModel.BizObjectSchema schema = engine.BizObjectManager.GetPublishedSchema("表单编码");
        H3.DataModel.BizObject bo = new H3.DataModel.BizObject(engine, schema, systemUserId);
        bo.ObjectId = System.Guid.NewGuid().ToString();
        bo.Status = H3.DataModel.BizObjectStatus.Effective;
        bo.CreatedBy = systemUserId;
        bo.OwnerId = systemUserId;
        bo["字段编码"] = "字段值";
        bo.Create();
```

### 4.5 业务对象删除模板

```csharp
        H3.IEngine engine = this.Request.Engine;
        string systemUserId = H3.Organization.User.SystemUserId;
        H3.DataModel.BizObject bo = H3.DataModel.BizObject.Load(systemUserId, engine, "表单编码", "记录ObjectId", false);
        if(bo != null)
        {
            bo.Remove();
        }
```

## 5. 注释停用模板

```csharp
    /*
     * 【一次性数据处理，已执行完成，执行语句已注释停用】
     *
     * 什么时候用：YYYY-MM-DD 一次性执行，用于修复/更新/删除 …（目标表单、数据范围）。
     *
     * 更新什么：更新 i_表单编码 的 …字段，仅限 …个 ObjectId，且仅当原值为空时；
     *           …（逐条/分组说明旧值 -> 新值）。
     *
     * 为什么要改：…（业务背景、对报表/流程的影响、金额差异等）。
     *
     * 触发方式：在表单列表点击「新增」打开本表单时，由 OnLoad 事件执行；
     *          现在执行语句已注释，打开本表单不会再执行任何 SQL。
     *
     * 如何再次执行：取消下面执行语句前面的 // 并保存后，再点「新增」；
     *              重复执行不会覆盖已维护的数据（WHERE 已限定旧值）。
     */
    protected override void OnLoad(H3.SmartForm.LoadSmartFormResponse response)
    {
        base.OnLoad(response);
        string sql = "…";
        // SqlHelper.Execute(this.Request.Engine.Query, sql);
    }
```

## 6. 实操案例（2026-12-31，已脱敏）

**任务**：批量修复某业务表单 N 条历史记录的字段值（原值为空导致报表少计金额，客户在 Excel 中补充了目标值）。

**过程**：

1. 用 `query_sql` 查出 N 条记录的 `ObjectId`、唯一业务标识与旧值，与客户补充 Excel 逐条核对；
2. 用户确认用 SQL 方式；
3. 新建临时数据处理表单，添加「处理说明」字段并设为数据标题；
4. 在 OnLoad 写入 N 条 `CASE ObjectId` 的 UPDATE（带 `WHERE ... AND 字段为空`）；
5. 列表点「新增」执行；
6. `query_sql` 验证 N 条字段值全部修复，空值记录归零；
7. 报表口径总额增加与客户补充 Excel 一致；
8. 给代码加注释、注释掉 `SqlHelper.Execute`，保存并 `loadcode` 回读确认（执行语句 0 处未注释）。

**结论**：从「新增表单」到「验证完成 + 注释停用」全流程一次成功；关键是执行前核对 ObjectId 清单、执行后必须 SQL 回读。

## 7. 踩坑清单

1. **新建表单入口**：应用首页左侧「搜索表单」旁 `+` → `表单` → `新建空白表单`；不是「设计表单」。
2. **数据标题必填**：新增字段后要在「表单属性」里选它为数据标题，否则保存失败。
3. **保存后记录 schemaCode**：保存成功后 URL 变成 `/nx/designer/form/{appCode}/{schemaCode}`，用这个编码回读代码/打开列表。
4. **后端代码编辑器是 Monaco**：可用页面 `window.monaco.editor.getModels()[0].setValue(code)` 整段写入；保存后用 `/v1/codeeditor/loadcode` 回读，不能只看保存提示。
5. **OnLoad 每次打开都会触发**：新增/编辑都触发；代码必须幂等，WHERE 带 ObjectId 清单和旧值条件。
6. **不要提交新增表单**：点「新增」触发后直接 `Escape` 退出，避免产生脏数据；确认列表条数没有意外增加。
7. **验证必须用 SQL**：逐条核对目标字段 + 总量/金额；涉及报表按报表口径再算一遍。
8. **成功后立即注释停用**：临时表单如果保留，OnLoad 里不能留未注释的执行语句。
9. **删除临时表单前确认**：删除表单会连同代码一起删除；先问用户是否需要保留记录。
