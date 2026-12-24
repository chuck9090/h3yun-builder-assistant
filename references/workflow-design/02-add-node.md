# 添加节点

> 入口：设计表单 > 流程设计。节点库和连线方式随版本不同，以当前界面为准。

## 步骤

1. 打开目标表单 → `设计表单` → `流程设计`。
2. 从左侧节点库选择节点类型，拖入画布；或在节点之间点`+`插入。
3. 选中新节点，在右侧设置节点名称、处理人、操作权限、超时等。
4. 连线并配置流转条件（见 `09-node-flow.md`）。
5. 点`保存`，重新打开流程设计回读节点、连线和处理人。

## 节点类型

| 类型 | 用途 | 详见 |
|---|---|---|
| 发起节点 | 流程起点，决定谁可以发起、发起时能填哪些字段 | `03-start-node.md` |
| 审批节点 | 审批人处理，可配置同意/驳回与字段权限 | `04-approval-node.md` |
| 经办节点 | 经办人办理业务，不走审批语义 | `05-handle-node.md` |
| 子流程 | 在主流程中调用另一条流程 | `06-subprocess.md` |
| 汇合节点 | 多条分支汇聚后继续 | `07-converge-node.md` |
| 抄送节点 | 通知相关人，不参与审批 | `08-cc-node.md` |

## 注意事项

- 节点处理人为空、连线条件冲突，流程可能无法保存或无法流转。
- 已开启流程的表单，字段「可见/可写/必填」在节点操作权限里配，不在表单设置的字段权限里配。
- 改完必须回读；流程设计器的保存提示不等于配置正确。

---

## ⛔ 禁止用接口写流程（硬性红线）

**不调用 `SaveWorkflow`、`PublishWorkflow` 或任何流程保存接口。** 流程的节点、连线、处理人、节点操作权限，只能由人在流程设计器页面操作；AI 只做只读核对和给操作步骤。

原因（已发生两次事故，涉及表单 A、表单 B）：

| 动作 | 结果 |
|---|---|
| `Init`（读流程定义） | ✅ 只读可用 |
| `PublishWorkflow`（写） | ❌ 返回成功但**不生效**，只推进版本号 |
| `SaveWorkflow`（写） | ❌ 返回成功但**按传入值覆盖**，`Activities` 被清空；随后页面保存报「发布失败；未将对象引用设置到对象的实例」，流程无法自行恢复 |

`SaveWorkflow` **不是草稿保存**，它和界面共用同一份线上数据。一旦清空，接口和页面都写不回去，只能靠平台回滚或人工重建。

### 读流程定义

```
POST /Console/WorkflowDesigner/OnAction
Content-Type: application/x-www-form-urlencoded; charset=UTF-8
Body: PostData=<urlencode({"ActionName":"Init","WorkflowCode":"<表单编码>","time":<毫秒>})>
```

返回结构：

```
ReturnData.Data.WorkflowTemplate
  .Activities[]   节点
      ActivityType: 0=开始  1=结束  3=经办/审批
      Participants: "{F0000017}"   参与人取字段
      ParticipateType: 2           表示按控件取值
  .Rules[]        连线
      PreActivityCode / PostActivityCode
      Formula / FormulaText        流转条件
  .StartActivityCode = "Activity2"
  .EndActivityCode   = "Activity4"
```

### 铁律

1. **写之前必须全量备份**流程定义（`Init` 结果落盘）
2. **写之后必须 `Init` 回读核对节点数和连线条数**，只看 `Successful: true` 不算验证
3. **同一路径失败 2 次就停手**，换思路或上报
4. 界面拖拽连线极不稳定（本编辑器实测：从节点边缘拖到另一节点基本不成功），要有心理准备
