# Excel 画布操作要点

> 本文件由原配置手册按「页面 → 操作」拆分，入口与界面名称保留原文。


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
- 富文本里插入字段：光标定位 → 点右侧 `业务字段`/`系统字段` 的字段名 → 生成 `需方：${需方}` 这样的占位符，可和静态文字混排。占位符底层是 `<span fieldtype="Text" fieldcode="F0000904" contenteditable="false">${需方}</span>`，`fieldcode` 必须是真实字段编码；批量写入可直接拼这段 HTML（见 `04-rich-text.md`）。
- 合并单元格后，被合并覆盖的格子在数据里不再存在；填内容只要写左上角那一格。
- `套打类` 的子表需要预留空白行：1 行绑字段 + N-1 行空白，超行自动换页；`文档类` 则按实际行数自适应。
- 空白行/空单元格的样式也会保存，不要以为“没内容就不用管”。
