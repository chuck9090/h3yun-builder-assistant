# 公式弹窗整段粘贴（跳过逐个点字段）

> 实测环境：表单设计器 `sprint_160_20261208`，2026-12-15。适用于隐藏条件、数据范围限定、计算公式、默认值（计算公式）、提交校验等所有公式类弹窗。

## 为什么需要这一节

公式弹窗左侧的「当前表单」字段树**只能点，不能打字**：手动输入字段名不会变成字段引用，`{字段}` 直接敲进去还会被编辑器拦掉。控件多时还要先滚动或搜索再点，AI 逐个点又慢又容易点错。

平台其实自带了**整段粘贴**通道：弹窗支持自定义剪贴板类型 `text/fx-formula`，一次能把整条公式连同字段引用一起灌进去。掌握它就不必再逐个点字段。

## 机制（实测结论）

| 项 | 值 |
|---|---|
| 剪贴板类型 | `text/fx-formula`（`text/plain` 无效） |
| 载荷结构 | `{"copyText":"<field-wEsbLBvP>字段编码</field-wEsbLBvP> ...","editorMark":"field-wEsbLBvP"}` |
| `editorMark` | 常量 `field-wEsbLBvP`（前端 `H3.Util.EDITOR_MARK`）。粘贴时用它匹配标签；改成别的值实测不能可靠生效，**一律用它** |
| 字段引用写法 | `<editorMark>字段编码</editorMark>`；组织机构/角色用 `<editorMark>-u>标识</editorMark-u>` |
| 编辑器 | CodeMirror，`mode: formula`；监听 `paste` 并 `preventDefault`，自行解析 |
| 纯文本粘贴 | **无效**。`text/plain` 里的 `{}` 会被 `beforeChange` 的 `/[{}]/` 规则直接取消 |

关键点：**粘贴靠 `<mark>编码</mark>` 标签识别字段，不认字段名称**。所以先要拿到字段编码。

## 字段编码从哪取

调表单设计器的读取接口，不用打开弹窗一个个抄：

```js
const schemaCode = '<表单编码>';   // 目标表单的 schemaCode（形如 DXXXXXX，用真实值替换）
const r = await fetch(`/v1/formdesign/load?schemaCode=${schemaCode}`, { credentials: 'include' });
const dc = JSON.parse((await r.json()).returnData.designContent);
const out = [];
(function walk(n) {
  if (!n || typeof n !== 'object') return;
  if (Array.isArray(n)) return n.forEach(walk);
  const o = n.Options || {};
  if (o.DataField) out.push({ 名称: o.DisplayName, 编码: o.DataField, 控件: o.ControlKey });
  (n.ChildControls || []).forEach(walk);
})(dc);
```

编码规则（实测）：

| 场景 | 编码形态 | 粘贴时的写法 |
|---|---|---|
| 主表普通字段 | `F0000001` | `<field-wEsbLBvP>F0000001</field-wEsbLBvP>` |
| 主表子表内字段 | `子表schemaCode.F0000002` | 带上子表前缀整段塞进标签 |
| 数据范围限定里的**目标表**字段 | `目标表schemaCode.F0000003` | 同上；渲染后显示为「目标表单.字段名」 |
| 组织机构 / 角色 | 组织节点 id | `<field-wEsbLBvP-u>组织id</field-wEsbLBvP-u>`，解析为 `u(id)`（源码确认，界面未实测） |

子表前缀是**子表自己的 schemaCode**，不是主表；数据范围里的目标表字段用**目标表单**的 schemaCode。这两处最常写错——写错的表现是粘贴后 chip 显示「已失效」。

## 操作：直接派发粘贴事件（AI 首选）

不需要系统剪贴板，在页面里构造 `ClipboardEvent` 即可：

```js
// 公式里用 {字段编码} 占位，脚本自动转成 token
const formula = '{F0000001} == "甲" AND ISNULL({F0000002})';
const MARK = 'field-wEsbLBvP';
const copyText = formula.replace(/\{([A-Za-z0-9._]+)\}/g, (m, id) => `<${MARK}>${id}</${MARK}>`);

const modal = [...document.querySelectorAll('.ant-modal')].find(m => m.offsetParent !== null);
const ta = modal.querySelector('.CodeMirror textarea');
ta.focus();
const dt = new DataTransfer();
dt.setData('text/fx-formula', JSON.stringify({ copyText, editorMark: MARK }));
ta.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
```

### 必须先清空编辑区

弹窗打开时会带出已有条件。粘贴走的是 CodeMirror 的 `replaceSelection`，**不清空就会把新公式接在旧条件后面**，点确定时报「表达式间缺少运算符」。

清空要用**真实键盘事件**，直接改 `textarea.value` 或 `dispatchEvent(keydown)` 都无效：

```
press(selector, 'Control+a')
press(selector, 'Delete')
```

选择器要落在**可见弹窗**内并且唯一。页面里历史弹窗的 DOM 会残留（`offsetParent` 为 null 但选择器照样命中），`".ant-modal .CodeMirror textarea"` 常报「matches 2 elements」。稳妥做法是先给可见弹窗的 textarea 打临时标记，再用标记做选择器。

### 提交

编辑区出现字段 chip（`.CodeMirror-widget.cm-field`，class 不含 `invalid`）后点`确定`，再回读属性行确认已变成 `{字段} ...`。

## 操作：系统剪贴板 + HTML 工具（人工场景）

需要让人在别的窗口 `Ctrl+V` 时，用页面写入 `text/fx-formula`：

```js
const handler = e => {
  e.clipboardData.setData('text/fx-formula', payload);
  e.clipboardData.setData('text/plain', '');
  e.preventDefault();
};
document.addEventListener('copy', handler, true);
document.execCommand('copy');           // 需用户手势触发（点击按钮内）
document.removeEventListener('copy', handler, true);
```

失败时退回 `navigator.clipboard.write([new ClipboardItem({ 'text/fx-formula': new Blob([payload]) })])`。若只有纯文本可用，则需要先采集一份氚云原生模板，把其中的公式原文替换成新公式、保留 JSON 转义，再写回——单靠 `text/plain` 的 `{字段}` 一定不生效。

## 操作：Windows 系统剪贴板直接写入（Win32，人工粘贴场景）

> 2026-12-30 实测：Windows + Chrome，写入后可在公式弹窗 `Ctrl+V` 正常渲染字段 chip。

无法在页面内派发 `paste`（例如 AI 不直接控制浏览器、只需把公式放进系统剪贴板交给人工 `Ctrl+V`）时，可用 PowerShell 直接写 Chromium 的剪贴板格式。优先仍用上面的页面内派发方案；本节只解决系统剪贴板。

### 必须保留来源格式

除 `Chromium Web Custom MIME Data Format` 外，剪贴板还必须同时保留 `Chromium internal source RFH token` 和 `Chromium internal source URL`，且这两个格式要来自**目标设计器页面**。做法：先在目标表单的任意公式弹窗里复制一次现有公式（`Ctrl+C`），再运行脚本；否则浏览器粘贴时不识别公式数据。

`Chromium Web Custom MIME Data Format` 是 Pickle，结构固定：

| 段 | 内容 |
|---|---|
| `uint32` | payload 总长度（整个 Pickle 字节数 − 4） |
| `uint32` | 条目数，固定 `1` |
| `uint32` | MIME 名字符数（`text/fx-formula` 为 `15`） |
| UTF-16LE | `text/fx-formula` + `\0` |
| `uint32` | JSON 字符数（字符数，不是字节数） |
| UTF-16LE | `{"copyText":"...","editorMark":"field-wEsbLBvP"}` |

`copyText` 的字段标签、`editorMark` 按前文：字段写成 `<field-wEsbLBvP>字段编码</field-wEsbLBvP>`，子表字段写 `<field-wEsbLBvP>子表schemaCode.字段编码</field-wEsbLBvP>`，字符串常量中的双引号做 JSON 转义；`editorMark` 仍统一用 `field-wEsbLBvP`。

### 脚本

附件：[set-fx-formula-clipboard.ps1](set-fx-formula-clipboard.ps1)（同目录，Windows PowerShell 7 STA）。

```powershell
# 1. 先在设计器公式弹窗里复制一次现有公式，取得来源格式
# 2. 写入公式（用 {字段编码} / {子表schemaCode.字段编码} 占位）
pwsh -STA -File references/form-design/set-fx-formula-clipboard.ps1 -Formula 'IF({F0000001}=="甲",1,0)'
# 公式较长或从文件读取
pwsh -STA -File references/form-design/set-fx-formula-clipboard.ps1 -FormulaFile C:\temp\formula.txt
# 只查看当前剪贴板是否具备公式来源格式
pwsh -STA -File references/form-design/set-fx-formula-clipboard.ps1 -Info
# 3. 到目标公式弹窗 Ctrl+V，再按下方回读验证
```

要点：

- 系统剪贴板一次只能放一条公式，多条公式逐个写入、逐个粘贴；
- 脚本只写本机剪贴板，不修改线上配置；
- 若 `Ctrl+V` 无反应或粘贴成纯文本，说明缺少来源格式或来源页面不是当前设计器，回到目标设计器重新复制一次现有公式再重跑；
- 仅支持 Windows + Chromium 内核浏览器（Chrome/Edge），且 PowerShell 必须为 STA 线程；
- 页面内能派发粘贴事件时不要用本节，直接派发更简单，也不依赖系统剪贴板。

## 回读验证（A 级，必做）

```js
const row = document.querySelector('.attribute-row.display-rule'); // 或 association-filter / computation-rule
row.querySelector('.h3-custom-button').textContent.trim();          // 期望形如 {F0000001} == "甲"
```

| 弹窗 | 属性行类名 |
|---|---|
| 隐藏条件 | `.attribute-row.display-rule` |
| 数据范围限定 | `.attribute-row.association-filter` |
| 计算公式（公式型控件 / 默认值） | `.attribute-row.computation-rule` |
| 提交校验 | 见 `../form-settings/02-submit-validation.md` |

顺带核对落库形态：`designContent` 里对应字段的 `Options.DisplayRule.Rule`、`Options.AssociationFilter.Rule`、`Options.ComputationRule.Rule` 应已更新。

## 坑

| 现象 | 原因 | 处理 |
|---|---|---|
| 粘贴后一个字都没有 | 用的 `text/plain`；或字段 `{}` 被拦截 | 必须用 `text/fx-formula` + `<mark>编码</mark>` |
| chip 显示「已失效」并带 `cm-field-invalid` | 字段编码错：漏了子表/目标表 schemaCode 前缀，或用了字段名 | 从 `formdesign/load` 的 `Options.DataField` 取原值 |
| 点确定报「表达式间缺少运算符」 | 没清空旧条件，新旧公式拼在一起 | 先 `Control+a`、`Delete` |
| 选择器报 matches 2 elements | 历史弹窗 DOM 残留 | 先给可见弹窗 textarea 打标记再做选择器 |
| 编辑器没有焦点 | `paste` 派发到未聚焦的元素 | 先 `ta.focus()` |
| 子表字段引用写成主表编码 | 子表字段前缀是子表 schemaCode | 用完整 `子表schemaCode.F0000002` |
| 字符串里塞了字段 | 平台禁止在 `""` 内插字段 | 字段放引号外，报错文案为「在字符串""中不应插入字段」 |
| 想固定隐藏，输入纯文本 `TRUE` 或 `1` 后保存条件变空 | 纯文本未经 `text/fx-formula` 粘贴，平台不解析 | 用 `text/fx-formula` 粘贴 `{"copyText":"TRUE","editorMark":"field-wEsbLBvP"}` |

## 固定隐藏（隐藏条件填 `TRUE` / `1`）

- 隐藏条件弹窗里填 `TRUE` 或 `1` 都表示**固定隐藏**（控件始终不显示）。
- **必须走 `text/fx-formula` 粘贴**，不要用纯文本键入 `TRUE` / `1`（纯文本保存后会静默丢失、条件变空）：

```js
const modal = [...document.querySelectorAll('.ant-modal')].find(m => m.offsetParent !== null);
const ta = modal.querySelector('.CodeMirror textarea');
ta.focus();
const MARK = 'field-wEsbLBvP';
const dt = new DataTransfer();
dt.setData('text/fx-formula', JSON.stringify({ copyText: 'TRUE', editorMark: MARK }));
ta.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
```

- 先按「必须先清空编辑区」清空旧条件，再派发上面的粘贴；点`确定`后回读 `.attribute-row.display-rule` 应显示 `TRUE`（或 `1`），保存并刷新后重新打开复验仍存在。

## 适用边界

- 本节只解决**公式文本怎么灌进去**；字段本身是否合法、运算符语义（隐藏条件 = 满足即隐藏）仍按 `07-hidden-condition.md`、`08-formula.md`。
- 组织/角色的 `-u` 标记来自前端源码，未实测，使用前先在一处试点并回读。
- 界面改版后 `editorMark` 常量可能变；取不到时先看 `H3.Util.EDITOR_MARK`，或复制一份原生公式采集真实载荷。
- **自动化里的公式是另一套格式**（`{"text","code","dictionary"}`、剪贴板类型 `Text`、编辑器是 `contenteditable`），本节载荷不能用于自动化，见 `../automation/13-formula-paste.md`。
