# 用接口增删改自动化规则（已实测）

> 适用：批量改规则状态、给已有规则补字段、新建规则。
> 比界面稳定得多——界面卡片是自定义组件，a11y 快照看不到，hover 才出「编辑」。

## 一、接口

```
POST /Automatic/OnAction
Content-Type: application/x-www-form-urlencoded; charset=UTF-8
Body: PostData=<urlencode(json)>

认证：Cookie: h3_token=<token>  +  engineCode: <租户编码>  +  Referer
```

### 读

| ActionName | 参数 | 返回 |
|---|---|---|
| `LoadTriggersByAppCode` | `AppCode` | `ReturnData.Triggers[].TriggerModels[]`，只有 ObjectId 和名称 |
| `LoadTrigger` | **`ObjectId`**（必须是这个名字，用 `Id` 会报「自动化已经被删除」） | `ReturnData.Trigger` 完整规则 |

### 写

```json
{
  "完整 Trigger 对象（LoadTrigger 的结果，改完整体回传）": "...",
  "ActionName": "SaveTrigger",
  "SchemaCode": "<规则所属表单编码>",
  "AppCode": "<应用编码>",
  "Operation": "isAdd"   // 新增用 isAdd，修改用 isUpdate
}
```

返回 `{"Successful": true}`。**注意是大写 `Successful`**，不是 `successful`。

---

## 二、判读规则的关键字段

| 键 | 含义 |
|---|---|
| `State` | **启用 / 停用**。不是 `Enable`，`Enable` 读出来是 `None` |
| `SortKey` | 规则编号，对应界面里的「自动化 8」之类 |
| `ExcuteType` | 触发事件 |
| `Condition.Expression` | 触发条件 |
| `Action[]` | 执行节点 |
| `Action[].RequestMapping.TargetSchemaValue` | `[appCode, 主表编码, 子表编码]` |
| `Action[].RequestMapping.InsertFieldMappings` | 新增时赋值 |
| `Action[].RequestMapping.UpdateFieldMappings` | 更新时赋值 |
| `Action[].ChildrenTriggerAction` | **子表赋值放这里** |

### `ExcuteType` 对照

| 值 | 触发事件 |
|---|---|
| `111` | 数据生效时 |
| `112` | 数据更新时 |
| `113` | 数据失效时 |
| `114` | 数据生效或更新时 |
| `401` | 自定义触发（按钮） |

### `RequestMapping.State` 对照

| 值 | 含义 |
|---|---|
| `2` + `FinishStartActivity: true` | 发起流程 |
| `1` | 新增生效数据 |

---

## 三、触发条件的写法

**不要**用 `ConditionExpressionText`——写了会被清空。

条件在 `Condition.Expression`，是**二维数组**：外层 OR，内层 AND。

```json
"Condition": {
  "Expression": [[
    {"PropertyName":"<字段编码>","Operator":"Equal","SubOperator":null,"ValueType":"Fixed","Value":"1"},
    {"PropertyName":"F0000020","Operator":"Above","SubOperator":null,"ValueType":"Fixed","Value":"0"},
    {"PropertyName":"<字段编码>","Operator":"Equal","SubOperator":null,"ValueType":"Fixed","Value":"<选项值>"}
  ]],
  "UpdatedFiled": {"Value":[], "Text":""},
  "ExcuteConfig": null,
  "TriggerTypeList": null,
  "ExcuteTypeList": [111],
  "DateFieldTrigger": null,
  "ButtonTrigger": null,
  "Schedule": null,
  "RelatedSchemaCodeAliases": [{"Alias":"<本表编码>@1","SchemaCode":"<本表编码>"}]
}
```

常用 `Operator`：`Equal`、`NotEqual`、`Above`（大于）、`NotBelow`（大于等于）、`IsBlank`、`NotBlank`。

---

## 四、字段赋值

### 主表

```json
{
  "SourceField": "<源表编码>@1.<源字段编码>",
  "SourceType": 1,
  "TargetField": "<目标字段编码>",
  "ValueSetType": 1,
  "Extension": {"AssociationPropertyName": ""}
}
```

- `SourceType`：`1`=字段 `2`=公式 `3`=固定值
- 取关联表单的某个属性（不只是 ObjectId）时，填 `Extension.AssociationPropertyName`

### 取关联表的属性

```json
{
  "SourceField": "<本表编码>@1.<关联字段编码>",
  "SourceType": 1,
  "TargetField": "F0000011",
  "ValueSetType": 1,
  "Extension": {"AssociationPropertyName": "ObjectId"}   // 取关联单据的 ObjectId
}
```

### 子表（关键坑）

**子表字段的赋值必须放在 `Action.ChildrenTriggerAction` 的子动作里。**

主动作的 `TargetSchemaValue` 改成子表编码，会报「自动化新增执行节点，存在重复的配置」；
直接在主表映射里写 `子表编码.字段`，会报 `ConvertToPropertyMappingSettingSchemaCode targetField error`。

正确结构：

```json
"Action": [{
  "RequestMapping": {
    "TargetSchemaValue": ["<appCode>", "<主表编码>", "<主表编码>"],   // 主动作是主表
    "State": 2, "FinishStartActivity": true,
    "InsertFieldMappings": [ ...主表字段... ]
  },
  "ChildrenTriggerAction": [{
    "RequestMapping": {
      "TargetSchemaValue": ["<appCode>", "<主表编码>", "<子表编码>"],  // 子动作是子表
      "State": 2,
      "InsertFieldMappings": [
        {
          "SourceField": "<源表编码>@1.<字段>",
          "SourceType": 1,
          "TargetField": "<子表编码>.<字段编码>",     // 带子表前缀
          "ValueSetType": 1,
          "Extension": {"AssociationPropertyName": ""}
        }
      ]
    },
    "DataSetType": 1, "GroupByPropertyMappings": true
  }]
}]
```

---

## 五、新建规则的最小骨架

必填且容易漏的（漏了会报「自动化执行动作格式不正确」）：

```json
{
  "ObjectId": "<uuid>",
  "SchemaCode": "<表单编码>",
  "DisplayName": "<规则名>",
  "ExcuteType": 111,
  "Condition": { "Expression": [[...]], "ExcuteTypeList": [111],
                 "RelatedSchemaCodeAliases": [{"Alias":"<表>@1","SchemaCode":"<表>"}] },
  "ConditionExpressionText": "",
  "Action": [{
    "Condition": [], "ChildrenTriggerAction": null,
    "PluginCode": "insertdata", "PluginAction": ["insertdata"],
    "ObjectId": "<uuid>", "DisplayName": "<动作名>",
    "SourceId": "<表>", "SourceIdAlias": "<表>@1", "SourceCode": "",
    "SchemaCode": "<表>", "SchemaCodeAlias": "<表>@1",
    "TriggerType": 111,                       // 必须是 111，null 会被拒
    "RequestMapping": { ... },
    "ResponseMapping": {},                    // 对象，不是数组
    "DataSetType": 1,                         // 1，不是 0
    "RelatedSchemaCodeAliases": [{"Alias":"<目标表>@1","SchemaCode":"<目标表>"}],
    "ParentConditionV2": [],                  // 数组
    "OnlyCreateChildren": false, "OnlyUpdateChildren": false, "OnlyRemoveChildren": false,
    "GroupByPropertyMappings": true,          // true，不是 null
    "SourceIsCondition": false, "GroupByPropertyMappings_Children": null
  }],
  "State": false,                             // 先建停用，验证后再改 true
  "SortKey": <编号>,
  "ExpressionEditable": true, "CustomBizObjectSchema": null,
  "Code": "", "IsDevMode": false
}
```

**建议**：先以 `State: false` 建，回读核对所有赋值正确后，再单独一次 `isUpdate` 把 `State` 改 `true`。

### `RelatedSchemaCodeAliases` 放什么（容易搞反）

三处别名字段，含义不同：

| 位置 | 放什么 |
|---|---|
| `Condition.RelatedSchemaCodeAliases` | 触发节点涉及的表单（含子表） |
| `Action[].RelatedSchemaCodeAliases` | **源表单**（触发规则的那张表），**不是目标表单** |
| `RequestMapping.RelationSchemaCodeAlias` | 目标表单，格式 `[[别名, 别名, 中文名]]` |

实测：新建「表单 A → 表单 B」的规则时，把目标表单 B 写进 `Action.RelatedSchemaCodeAliases`，
保存规则本身返回成功，但之后一改**源表单 A 的字段结构**就报
「自动化配置【xxx】中引用了被删除的表单」，表单结构完全存不进去。改正后立即恢复。

---

## 六、验证纪律

1. 每次写完必须 `LoadTrigger` 回读，核对 `State`、`SortKey`、条件、每条映射
2. 新建后按 `DisplayName` 回查 ObjectId（新建时给的 ObjectId 不一定是最终值）
3. 大批量改动前先全量备份：遍历 `LoadTriggersByAppCode` → 逐条 `LoadTrigger` → 落盘
