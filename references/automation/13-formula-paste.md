# 自动化公式弹窗整段粘贴

> 实测环境：自动化编辑器（`form-designer` 打包，iframe 内 `#/automation-group`），2026-12-15。

## 与表单设计器的公式弹窗不是同一套

同样是「公式」，自动化里用的是**另一套组件、另一套剪贴板格式**，两边的载荷不能混用：

| | 表单设计器（隐藏条件 / 数据范围 / 计算公式） | 自动化（字段赋值 → 公式计算） |
|---|---|---|
| 编辑器 | CodeMirror，`mode: formula` | `div.formula-editor`（`contenteditable`），字段 chip 是 `<img>` |
| 剪贴板类型 | `text/fx-formula` | `Text`（即 `text/plain`） |
| 载荷 | `{"copyText":"<field-wEsbLBvP>编码</field-wEsbLBvP> …","editorMark":"field-wEsbLBvP"}` | `{"text":"…","code":"…","dictionary":"…"}` |
| 字段写法 | `<field-wEsbLBvP>字段编码</field-wEsbLBvP>` | `text` 写 `{表单名.字段名}`，`code` 写 `{目标表schemaCode.字段编码}` |
| 只有纯文本 | **不生效** | **必须是 JSON**，非 JSON 直接 `return`（静默丢弃） |
| 参考文件 | `../form-design/20-formula-paste.md` | 本文件 |

## 载荷结构

```json
{
  "text": "IF(ISNULL({表单A.字段B}) OR {表单A.字段B} > TODAY(),-1,YEARS(TODAY(),{表单A.字段B}))",
  "code": "IF(ISNULL({目标表schemaCode.F0000001}) OR {目标表schemaCode.F0000001} > TODAY(),-1,YEARS(TODAY(),{目标表schemaCode.F0000001}))",
  "dictionary": "{\"text\":[],\"code\":[]}"
}
```

三个字段的分工（从粘贴后的 DOM 反推，已实测）：

| 字段 | 作用 | 注意 |
|---|---|---|
| `text` | 编辑区**显示**的文本，`{表单名.字段名}` 会渲染成字段 chip | 用给人看的名称，含点号，如 `{表单A.字段B}` |
| `code` | **真正落库**的编码串 | 用 `{目标表schemaCode.字段编码}`；粘贴后 chip 的 `data-value` 取的就是这里的值 |
| `dictionary` | **再套一层 JSON 字符串**的映射表，用于跨表单/跨环境把旧 `text` 改写成新 `code` | 同表单内粘贴用空结构 `{"text":[],"code":[]}` 即可 |

`dictionary` 是**字符串形式的 JSON**（`JSON.stringify` 过一次），不是对象——写成对象会解析失败。它的用途：从别的表单复制过来的公式，`text` 里的 `{旧表单.字段}` 与当前表单字段名不一致时，靠 `text`/`code` 两个数组做下标对应替换；字段名本来就一致时留空即可。

## 操作：派发粘贴事件

```js
const d = document.querySelector('iframe').contentDocument;   // 自动化编辑器在 iframe 里
const ed = [...d.querySelectorAll('.ant-modal')]
  .find(m => m.offsetParent !== null).querySelector('.formula-editor');

ed.focus();
const range = d.createRange();                                  // 必须建立选区，否则 Range 为空、内容不落位
range.selectNodeContents(ed);
range.collapse(false);
const sel = d.defaultView.getSelection();
sel.removeAllRanges(); sel.addRange(range);

const payload = JSON.stringify({
  text: 'SUM({表单A.数量})',
  code: 'SUM({目标表schemaCode.F0000002})',
  dictionary: JSON.stringify({ text: [], code: [] })
});
const dt = new DataTransfer();
dt.setData('Text', payload);
ed.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
```

要点：

1. **必须先在编辑器内建立选区**（`Range` + `Selection`）。`DoPaste` 走 `Range.deleteContents()` 后往光标处插，Range 为空时内容不落位——表现是"派发了但编辑区是空的"。
2. `DataTransfer` 的类型名用 `Text`（接口 `getData("Text")`），同时设 `text/plain` 也不会出错。
3. 编辑器在 **iframe** 内，`document` 要取 `iframe.contentDocument`，`Range`/`Selection` 用 `iframe.contentWindow` 的。

## 入口：怎么走到公式框

1. 表单设置 → `自动化` → 规则列表在 iframe `#/automation-group?appcode={appCode}`。
2. 规则卡片是 `.card-item`，标题取 `innerText` 首行；「编辑」按钮 hover 后才出现（`.header__right .action`）。
3. 抽屉 `.ant-drawer-body` 打开后**要先滚一次**，赋值区才渲染（懒加载，见 `12-editor.md`）。
4. 赋值行是 `.mapping-item-wrapper`；该行「匹配类型」`.field-box.value-type .source-type.trigger` 点开下拉，选 `公式计算`（`.menu-item`）。
5. 赋值区变成 `.formula-wrapper`，点它打开标题为 `新增字段` 的弹窗，里面就是 `.formula-editor`。

## 回读验证（A 级）

赋值行的 `.formula-text` 文本即 `text`（同时写在 `title` 属性里）：

```js
const item = [...d.querySelectorAll('.mapping-item-wrapper')][i];
item.querySelector('.field-box.assign-box .formula-text').getAttribute('title');
```

编辑区内部结构（判断字段 chip 是否真的被识别）：

```js
[...ed.querySelectorAll('img[executiontype="varible"]')]
  .map(i => ({ 显示: i.getAttribute('expression-text'), 编码: i.getAttribute('data-value') }));
```

`data-value` 应为 `code` 里的编码；若 chip 显示成纯文本，说明粘贴被当成普通文本了。

## 坑

| 现象 | 原因 | 处理 |
|---|---|---|
| 粘贴后编辑区空白 | 没建立选区（`Range` 为空）；或载荷不是合法 JSON | 先 `Range` + `Selection`；`JSON.parse` 自检一遍 |
| 粘贴后出现一堆普通文字 | 直接贴了 `{字段}` 文本，不是 JSON 结构 | 必须 `{"text","code","dictionary"}` 三件套 |
| `dictionary` 报错 / 字段没映射上 | 传了对象而不是字符串 | `dictionary: JSON.stringify({text:[],code:[]})` |
| 落库后字段变成 `{表单A.字段B}` 名称 | 只改 `text` 没改 `code` | `code` 必须是 `{schemaCode.字段编码}` |
| 跨表单复制的公式字段名对不上 | `text` 里的旧表单名与当前不一致 | 用 `dictionary` 做下标映射，或直接按当前表单重写 `text`/`code` |
| 点确定后没反应 / 编辑区清空 | 弹窗内部校验未过 | 先看编辑区是否有内容、chip 是否存在 |
| 抽屉里的公式行仍显示「请设置公式」 | 只改了弹窗没点`确 定` | 弹窗点`确 定`后再回读 `.formula-text` |

## 为什么不能直接把这段 JSON 当文件粘贴

`DoPaste` 开头就是 `try { JSON.parse(n) } catch { return }`，**非 JSON 一律静默丢弃**；所以不能在系统剪贴板里放纯文本公式，也不能直接粘贴一段"看起来像 JSON"的文本——必须是真的 `JSON.stringify` 结果。

## 适用边界

- 本节只解决**赋值行「公式计算」的公式怎么灌进去**；公式语法与函数见 `../recipes/01-functions.md`、`../form-design/08-formula.md`。
- 自动化其它节点（触发条件、筛选条件）若用同一 `formula-editor` 组件，可套用本节；实测只覆盖了「更新数据 → 主表字段赋值 → 公式计算」。
- 编辑区是 iview 树 + `contenteditable`，与表单设计器的 CodeMirror 完全不同，**两套载荷不能互换**。
