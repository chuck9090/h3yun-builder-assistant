# 表单结构的接口读写（备份 / 批量改结构 / 字段定义核对 / 代码保全）

> 入口对应「设计表单 > 表单设计」，但本文讲**绕开设计器界面**、直接用同源接口读写表单结构。
> 适用场景：改结构前的结构备份、批量加字段、批量改控件属性、读取字段真实定义（公式/隐藏条件/关联填充）、
> 设计器界面点不动或控件太多时的替代方案。
> 实测环境：2026-12，新版表单设计器（`sprint_*`），以当前接口返回为准。

## 〇、最容易出事的一条：保存会清空代码（已实测复现）

**这是本页最重要的结论，动手前必须先读完。**

`formdesign/save` 的请求体**包含** `jsCode` 和 `behindCode` 两个字段，但：
- `formdesign/load` **不返回**这两个字段（只有结构）；
- 从设计器界面点`保存`时，前端送的 `jsCode`/`behindCode` 是 **空字符串**；
- 结果：**只要保存一次结构，线上表单前后端代码就会被清空**，被替换成平台默认模板。

实测记录（一次「原样保存、什么都不改」的验证）：

| 项 | 保存前 | 保存后 |
|---|---|---|
| `behindCode` | 17,977 字符 | **0** |
| `jsCode` | 2,321 字符 | **0** |
| 结构控件数 | 14 | 14（不变） |

设计器界面里看到的不是 0，而是平台重新生成的默认骨架（约 652 / 1,053 字符）——**很容易误以为代码还在**，实际业务逻辑已经全丢。

### 所以必须这样做

```
① codeeditor/loadcode 取代码 → 立刻落盘
② formdesign/load 取结构
③ 改结构
④ formdesign/save，把 ① 拿到的 jsCode / behindCode 原样放进请求体
⑤ codeeditor/loadcode 回读比对长度与内容
```

- **第 ④ 步漏带代码 = 清空代码**；带了就是安全的（实测恢复后逐字一致）。
- 只改结构、不打算改代码时，也必须带。
- 保存后用 `loadcode` 回读比对，不要只看设计器里有没有内容。

## 一、什么时候该用接口，什么时候该用界面

| 场景 | 建议 | 原因 |
|---|---|---|
| 改结构前做备份 | **接口** | 一条命令拿到完整结构，界面无法导出 |
| 读字段真实公式/隐藏条件/关联填充 | **接口** | 界面上隐藏条件、计算规则只在弹窗里，读不全；接口直接给 JSON |
| 批量加字段、批量改控件属性 | **接口** | 逐个点界面容易漏、易错 |
| 加 1~2 个控件、建新子表 | 界面 | 新建子表会创建物理表，界面最稳；控件位置、`ParentKey`、布局容器由设计器处理 |
| 调整字段顺序 | 接口（重建 `FormLayout`） | 界面拖拽会破坏三列布局，见 `03-move-control.md` |
| 需要看布局效果 | 界面 | 接口保存后仍需打开设计器确认渲染 |

> 新建子表一定要先走界面保存一次，让平台生成真实子表编码和物理列；**之后**再用接口往这个已有子表里加字段就是纯结构变更，安全得多。

## 二、认证：只需要两个请求头

**不需要完整 cookie 串。** 只需要登录态里的 `h3_token` 和引擎编码。

| 请求头 | 值 |
|---|---|
| `Cookie` | `h3_token=<登录 token>` |
| `engineCode` | 当前租户引擎编码 |

- `h3_token`：已登录后台页面里取，`document.cookie.match(/(?:^|;\s*)h3_token=([^;]+)/)[1]`。
- `engineCode`：同页面 `document.cookie` 的 `h3_EngineCode`，或 `GET /v1/engine/info` 的 `returnData.engineCode`。
- 有效期约 48 小时（token 内 `expireshours`）；过期重新取一次。
- 这是登录凭据，**不写进对话、日志、代码仓库**，落本地临时文件按需读取。

> 请求还要带 `Referer` 指向设计器页面，否则部分接口拒绝。

## 三、两套独立接口：结构 vs 代码

**不要以为 `formdesign/load` 没返回代码就代表线上没代码。** 代码在另一套接口里。

### 3.1 结构：`GET /v1/formdesign/load`

```
GET /v1/formdesign/load?schemaCode={表单编码}
```

返回结构：

```jsonc
{
  "returnData": {
    "parentCode": "...",              // 保存时必传
    "functionNode": { "displayName", "icon", "nodeType", "pcVisible", "mobileVisible", "summary" },
    "layout": { "pc": {...}, "mobile": {...} },
    "designContent": "[...]",         // 注意：JSON 字符串，需再 parse 一次
    "nameSchema": "{SeqNo}",
    "enableFormSNS", "enableTask", "enableDataLog", "enableDataAcl",
    "rollupMapping": {}, "controlSettings": [...],
    "treeStructureControlCode": "", "dataTotalCount": 0,
    "controlSizeLimit": 62500, "seqNoNullCount": 0
  },
  "successful": true
}
```

**这份返回里没有任何代码字段**（唯一名字像的是 `parentCode`、`treeStructureControlCode`，都不是代码）。

### 3.2 代码：`POST /v1/codeeditor/loadcode`

```
POST /v1/codeeditor/loadcode
Content-Type: application/json;charset=UTF-8

{"schemaCode":"{表单编码}","type":1}
```

| `type` | 内容 |
|---|---|
| `1` | **表单**前后端代码 |
| `2` | **列表**前后端代码 |

返回：

```jsonc
{ "returnData": { "jsCode": "...", "behindCode": "..." }, "successful": true }
```

- 没有代码时返回 `null`（不是空字符串）。
- `type` 传字符串、或漏传，会报 `loadcode.fail / 类型不正确`；`codeType` 等别的键名也不认。
- 找不到 `savecode` / `updatecode` 这类独立保存接口；代码就是随 `formdesign/save` 一起提交的。

### 3.3 `designContent` 的结构

`designContent` 是**字符串**，解析后是节点数组：

| 节点类型 | `Type` | 说明 |
|---|---|---|
| 一行多列容器 | `102` | `Options.ControlKey = "FormLayout"`，`Options.Layout` 为 `threeCols`/`twoCols`，`PercentageBlock` 为 `threeCols-111` 这类；`ChildControls` 直接放字段节点（1~3 个），**不是列容器** |
| 字段节点 | 其他 | `Key` 与 `Options.DataField` 一致，全表唯一 |
| 子表 | `104` | `ControlKey = FormGridView`，有独立 `ChildControls`；子表内字段的 `DataField` 形如 `子表编码.字段名`，`ParentKey` 等于子表编码 |

递归遍历 `ChildControls` 才能拿全字段。**不要只遍历顶层数组**——大部分字段在容器里。

### 读某个字段的完整定义

```js
function walk(nodes, depth = 0) {
  for (const n of nodes) {
    if (!n) continue;
    yield { node: n, depth };
    if (n.ChildControls) yield* walk(n.ChildControls, depth + 1);
  }
}
function find(nodes, key) {
  for (const { node } of walk(nodes)) if (node.Key === key) return node;
  return null;
}
```

字段节点关键属性：

| 属性 | 内容 |
|---|---|
| `Options.DataField` | 字段编码 |
| `Options.DisplayName` | 控件名称 |
| `Options.ControlKey` | 控件类型（`FormFormula` = 公式型，`FormNumber` = 数字，`FormRollup` = 汇总…） |
| `Options.ComputationRule.Rule` | 计算公式 |
| `Options.DisplayRule.Rule` | **隐藏条件** |
| `Options.BindType` / `DecimalPlaces` | 数据类型 / 小数位 |
| `Options.ShowMode` | 公式型控件的「仅展示」 |
| `Options.MappingControls` / `MappingFill` | 关联填充映射 |
| `Options.RollupSettings` | 汇总计算的来源、条件、取数字段 |

> 实测价值：**隐藏条件里可能被误填了公式**。界面上隐藏条件只显示一行提示，不点开看不出来；接口回读能立刻发现。改前备份 + 读定义应成为改结构的固定前置动作。

> 另一处实测：**「必填」不在 `designContent` 里**。所有 `Options` 都没有 required 类键——必填由字段权限/流程节点操作权限控制（见 `../../workflow-design/14-node-permission.md`）。所以接口新增的字段默认就是非必填。

## 四、保存：`POST /v1/formdesign/save`

`Content-Type: application/json;charset=UTF-8`。以下字段**缺一项即失败或丢配置**：

| 字段 | 来源 |
|---|---|
| `engineCode` | 引擎编码 |
| `appCode` | 设计器 URL `/nx/designer/form/{appId}/{schemaCode}` 里的 `appId` |
| `schemaCode` | 表单编码 |
| `parentCode` | `load` 返回 |
| `displayName` / `summary` / `icon` / `nodeType` | `load` 返回的 `functionNode` |
| `nameSchema` | `load` 返回 |
| `enableFormSNS` / `enableTask` / `enableDataLog` / `enableDataAcl` | `load` 返回（布尔，原样传） |
| `pcLayout` / `mobileLayout` | `load` 返回的 `layout.pc` / `layout.mobile` |
| `treeStructureControlCode` | `load` 返回，没有就 `""` |
| `nodeVisible` | `1` |
| `associationMappings` | `{}` |
| `describeImageList` | `[]` |
| `changedControlIds` | `[]` |
| `formControls` | 改好的控件数组（`designContent` 解析后的数组） |
| `controlSettings` | `load` 返回，原样传 |
| **`jsCode`** | **`codeeditor/loadcode` (`type:1`) 返回，原样传** |
| **`behindCode`** | **同上** |

返回 `{"returnData":{"schemaCode":"...","hasAsyncTask":false,"dataExists":true},"successful":true}` 即接口成功。

## 五、四个必须遵守的红线

### 1. `jsCode` / `behindCode` 必须是真实代码，不能是空串

见第〇节。空串 = 清空代码。**改结构前先用 `loadcode` 取一份代码到手里。**

### 2. 保存前必须重新 `load` 最新结构

禁止用「打开页面时那一份」直接保存——期间别人（或用户在另一个标签页）改过设计，会被整份覆盖。正确顺序：

```
重新 load 结构 + loadcode 代码 → 只改目标节点 → 立即 save → 回读验证
```

### 3. 保存成功 ≠ 配置生效

必须重新 `load` 回读结构、重新 `loadcode` 回读代码，确认新值已落库；涉及渲染的还要在设计器里打开画布确认。「提示保存成功」只代表接口返回 200。

### 4. 新建子表先走界面

新子表要在数据库建物理表和字段列。先用界面建好、保存一次，确认 `designContent` 里出现该子表节点（`Type:104`、子表编码形如 `D2906...`）和至少一个字段，之后再用接口往里加字段。

## 六、改完回读的固定动作

```js
// 1. 结构
const rd = (await (await fetch('/v1/formdesign/load?schemaCode=' + code)).json()).returnData;
const controls = JSON.parse(rd.designContent);
const node = find(controls, '字段编码');
console.log(node.Options.ComputationRule.Rule, node.Options.DisplayRule.Rule);

// 2. 代码（必做）
const cd = (await (await fetch('/v1/codeeditor/loadcode', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json;charset=UTF-8' },
  body: JSON.stringify({ schemaCode: code, type: 1 })
})).json()).returnData;
console.log((cd.jsCode || '').length, (cd.behindCode || '').length);   // 与改前一致
```

## 七、备份产物建议（落盘格式）

每张表单一个 JSON，四块齐全，便于回滚与比对：

```jsonc
{
  "_meta": {
    "form": "表单 A", "schemaCode": "...", "appCode": "...", "engineCode": "...",
    "source": "v1/formdesign/load + codeeditor/loadcode",
    "controlCount": 0, "jsCodeLen": 0, "behindCodeLen": 0
  },
  "load": { /* load 的完整 returnData，原样保存 */ },
  "formControls": [ /* designContent 解析后的数组，可直接改后回传 */ ],
  "jsCode": "...",       // 必存
  "behindCode": "..."    // 必存
}
```

回滚时：`formControls` 换成备份数组，其余字段从 `load` 取，`jsCode`/`behindCode` 从备份取，整体 save。

> 备份文件名带「改前 + 日期」；同一表单多次改动留多份，不覆盖。
> 代码另存一份纯文本（`.cs` / `.js`），出问题时能直接粘贴回编辑器。

## 八、踩过的坑

| 现象 | 原因 | 处理 |
|---|---|---|
| 保存后前后端代码消失，设计器里只剩一段默认骨架 | 保存时 `jsCode`/`behindCode` 传了空串 | 改结构前先 `loadcode` 取代码，保存时原样带上；保存后 `loadcode` 回读比对。**这是最容易引发线上事故的一条** |
| 以为线上没代码，因为 `formdesign/load` 返回里找不到 | 代码在 `codeeditor/loadcode`，两套接口 | 用 `POST /v1/codeeditor/loadcode {schemaCode,type:1}` 查 |
| `loadcode` 报「类型不正确」 | `type` 没传或传了字符串 | `type` 必须是数字 `1`（表单）/ `2`（列表） |
| 页面内 `fetch` 本地 `http://127.0.0.1` 直接失败 | HTTPS 页面访问明文端口触发 **Private Network Access** 拦截 | 本地服务在 `OPTIONS` 预检返回 `Access-Control-Allow-Private-Network: true`；或干脆不中转，由脚本直接调远端接口 |
| 页面里 `a[download]` 点击后文件没落地 | 浏览器下载策略/静默拦截，程序触发不算用户激活 | 不要依赖浏览器下载；脚本直接把返回写文件 |
| 用脚本调接口返回空或 401 | 只带 `h3_token` 缺 `Referer`；或 token 过期 | 补 `Referer`；重新取 token |
| 保存后字段公式变空 | 公式回传成纯文本 `{字段}`，未按 token 结构写 | 接口层 `Rule` 直接用 `{字段编码}` 字符串即可；**界面层**才需要 `text/fx-formula` token 粘贴（见 `20-formula-paste.md`），两者不要混 |
| 改名/改结构后列表看不到新字段 | 列表视图是独立对象 | 另需 `view/designer/load` → 插入列 → `view/designer/save`（见 `../list-design/14-column-order.md`） |
| PowerShell 写入的中文文件名乱码 | 控制台代码页与文件编码不一致 | 改用 Python 脚本落盘（UTF-8 无 BOM） |
| 接口加的子表字段在界面上不显示 | `ParentKey` 没指向子表编码，或行内超过 3 个字段 | 子表内字段的 `ParentKey` 必须等于子表编码；每个 `FormLayout` 容器最多 3 个字段 |
| 删除关联填充映射后，接口回读已消失，但界面里映射又回来了 | 关联填充存了两份：`MappingControls`（JSON 对象）和 `MappingFill`（JSON 数组 `[{"Map":{...}}]`），**界面渲染读 `MappingFill`** | 两处必须同步改。只改 `MappingControls` 等于没改 |
| 设计器打开正常表单却显示「未命名的表单」+ 临时编码（如 `D288359`） | 浏览器登错了租户 | 核对 `h3_token` payload 里的 `enginecode` 与目标租户是否一致；多浏览器实例时 `navigate` 必须显式传 `browser`，别依赖默认实例 |
| 改了 `DisplayRule`，界面仍按旧条件隐藏/显示 | `DisplayRule` 有两处语义：`Rule` 为空表示"始终可见"，`OR TRUE` 之类恒真表达式虽等价但会掩盖真实意图 | 统一写空串表示可见；改完在设计器画布里确认控件确实露出 |
| 数字字段 `DefaultValueRuleType: 2` 被误判成"有计算规则" | `2` 只是"由用户填默认值"，同表所有手工录入数字字段都是 `2` | 判断是否被公式锁定看 `ComputationRule.Rule` 是否为空，不看 `DefaultValueRuleType` |

## 九、哪些改动可以只走接口

| 改动类型 | 接口能否独立完成 | 备注 |
|---|---|---|
| 改公式、隐藏条件、默认值、小数位、选项 | 能 | 只改 `Options` 下对应字段 |
| 在**已有**子表/表单里新增字段 | 能 | 新字段的 `Key`/`DataField` 全表唯一；按 `ParentKey` 放进正确容器；同步列表视图 |
| 新建子表 | **不建议** | 要先建物理表，界面走一遍更稳 |
| 删除字段 | 能 | 先确认没有公式、隐藏条件、关联填充、汇总、自动化引用它 |
| 改字段类型 | **不能**（`FormNumber` → `FormFormula` 例外） | 一般改类型会与已有数据冲突。但**数字型转公式型**是平台支持的：`ControlKey` 改 `FormFormula`、`Type` 改 `304`，补 `BindType`/`DecimalPlaces`/`ShowMode`/`DateTimeMode`/`Referenceable`，并删掉 `DefaultValueRuleType`/`DefaultValue`/`RangeRule`/`PlaceHolder`。改完变只读，且**不可回改** |

> 「控件先加、代码后改」这类分阶段上线，用接口批量加字段最省事：
> 一次 `load` + 一次 `loadcode`、一次批量插入节点、一次 `save`、两次回读，全部非必填，不影响现有逻辑。

## 十、和设计器界面的配合顺序

```
① codeeditor/loadcode → 代码落盘（必做，且要早于任何保存）
② formdesign/load     → 结构落盘（改前基线）
③ 界面或接口改结构
④ formdesign/save     → 带上 ① 的 jsCode / behindCode
⑤ 回读：load 结构 + loadcode 代码，双确认
⑥ 打开设计器画布，确认渲染与三列布局正常
⑦ 业务验证（提交一张单）属于 B 级，需单独授权
```

第 ① 步不能省也不能晚：**先保存结构再取代码，代码已经被清掉了。**
第 ⑥ 步不能省：接口保存的字段可能因 `ParentKey` 不对或容器超 3 列而不渲染，见 `../ui-playbook/02-pitfalls.md`。
