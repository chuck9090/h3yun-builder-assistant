# 常见坑清单

> 本文件由原配置手册按「页面 → 操作」拆分，入口与界面名称保留原文。

## 6. 常见坑清单

| 现象 | 原因 | 处理 |
|---|---|---|
| 设计器控件属性找不到"必填" | 必填属于字段权限/节点操作权限 | 见 SKILL.md 1.1 |
| 隐藏条件"点了字段没反应" | 字段列表需滚动；或点到了折叠标题 | 先滚动 `.field-list-content`，再回读坐标点击 |
| 公式/隐藏条件左侧找不到目标字段，或点了没插入 | 列表未滚动到该字段、分组被折叠、或点到视口外坐标 | 用 `请输入搜索内容` 过滤字段名；确认「当前表单」分组展开；滚动后再点 |
| 手打字段名后条件不生效 | 公式/隐藏条件要求字段 token | 必须点击左侧字段插入 `{字段}`；控件多时改用整段粘贴（见 `../form-design/20-formula-paste.md`） |
| 公式弹窗粘贴后一个字都没有 | 用了 `text/plain`；`{}` 被 `beforeChange` 拦掉 | 必须用剪贴板类型 `text/fx-formula`，字段写成 `<field-wEsbLBvP>编码</field-wEsbLBvP>` |
| 公式粘贴后 chip 显示「已失效」 | 字段编码错：漏子表/目标表 schemaCode 前缀，或写成了字段名 | 从 `formdesign/load` 的 `Options.DataField` 取原值 |
| 粘贴后点确定报「表达式间缺少运算符」 | 弹窗带出旧条件，新公式接在旧条件后面 | 先用 `Control+a`、`Delete` 清空，再粘贴 |
| 公式弹窗 textarea 选择器报 matches 2 elements | 历史弹窗 DOM 残留（`offsetParent` 为 null 仍命中） | 先给可见弹窗的 textarea 打临时标记，用标记做选择器 |
| 自动化里粘贴公式弹窗的载荷没反应 | 两套格式不通用：自动化要 `{"text","code","dictionary"}`（类型 `Text`） | 表单设计器用 `text/fx-formula`，自动化用 `Text`；见 `../automation/13-formula-paste.md` |
| 自动化公式粘贴后编辑区空白 | 没在 `contenteditable` 里建立 `Range`/`Selection`；或载荷不是合法 JSON | 先建选区再派发 `paste`，载荷用 `JSON.stringify` 生成 |
| **手打条件文字“看起来成功”，保存后重新打开变空** | 编辑区里是普通文本而非 `.cm-field` token，平台不解析 | 立即重做：滚左侧列表→点字段→补运算符；自检 `.cm-field` 存在且面板回读带 `{字段}` 花括号。**纯文本条件会静默丢弃、无任何报错** |
| 保存成功但刷新后配置回退 | 点错了按钮（点到帮助/预览），或未真正保存 | 认准 `保存` 按钮（提示 `保存成功`），保存后刷新回读 |
| 权限表格点不动 | checkbox 被隐藏 | 点 `label` 或坐标 |
| 表单设置里改字段权限无效 | 表单已开启流程 | 去流程节点操作权限改 |
| 新增表单字段标签抓不到 | 用了设计器类名 | 列表页用 `.control-name` |
| 打印画布里选中单元格打字没反应 | 画布不支持直接输入文字 | 用 `字段控件` / `子表` / `其他字段 → 富文本` 三种方式放内容 |
| 打印模板里“标签+值”被拆成两列、列宽绑死 | 字段控件默认占 2 格 | 合并单元格后改用 `富文本`，一格写 `标签：${字段}`（见 `../print-template/03-excel-canvas.md`） |
| 富文本双击打不开编辑弹窗 | 用了两次 click 或坐标单击 | 派发完整 `mousedown/mouseup/click/dblclick` 事件序列 |
| 打印明细区多出一行表头、合计行被挤走、字段显示 NaN/空白 | 用接口直接造了子表循环区域 | 子表区域在设计器里拖「子表/明细」生成；接口只做文本/样式微调 |
| 打印模板保存接口发布失败提示 TemplateCode 不能为空 | 发布接口参数名写错 | `/v1/toolkit/excelprint/template/publish` 的 body 用 `{templateCode}` |
| 加完字段，设计器画布/新增页看不到 | ① `ParentKey` 与所在容器不一致；②「一行多列」只渲染前 3 个字段；③ 字段被插到了别的分组 | ① 改 ParentKey 为容器 Key；② 多出的字段拆到新的「一行多列」容器（每容器最多 3 个）；③ 滚动到对应分组确认 |
| 拖拽字段排序后，字段变成整行、脱离三列 | 设计器把被拖字段插到外层 `control-container`，`ParentKey` 失效 | 不要拖拽；用 `formdesign/load` 的 `designContent` 重建 FormLayout 后调 `formdesign/save`（见 `../form-design/03-move-control.md`） |
| 表单里出现整行单字段，或一行只排了 2 个 | 新增/移动字段时自动落成单字段块，没并入三列容器 | 本技能要求统一「一行三列」：重建 FormLayout，每 3 个字段一行、余位补 `null`（见 `../form-design/03-move-control.md`） |
| 列表设计的列拖不动/顺序总是不对 | 列顺序以 `list.columns` 数组为准，拖拽不稳定 | 用 `view/designer/load` 改 `list.columns` 后调 `view/designer/save`（见 `../list-design/14-column-order.md`） |
| 新增字段后，第 1 列/某字段名变成其他表单的叫法 | 从其他表单复制模板时，把它的节点也放进了本表字段池，同 `Key` 覆盖 | 字段池只从本表单取；其他表单只读取属性值（见 `../form-design/01-add-control.md`） |
| 新增字段后列表页看不到新列 | 列表视图的 `list.columns` 不会自动加列 | 单独改 `view/designer/load` 的 `list.columns` 并保存（见 `../list-design/14-column-order.md`） |
| 接口返回成功但页面没变化 | 无改动时前端不发保存请求；或页面未刷新 | 先做可逆改动再保存；或直接调 `formdesign/save` / `view/designer/save` 提交完整结构，再刷新回读 |
| 保存表单时报"表单提交校验中的字段被删除" | 提交校验规则引用的字段已不在表单里 | 恢复该字段；或先改/停用对应校验规则。接口保存时可用 `GET /v1/formdesign/load` 的完整 `designContent` 覆盖 `formControls` 再提交 |
| 提交时报"字段[x]数据[y]已经存在，不能重复提交" | 字段开启了"不允许重复录入"或数据已存在 | 查重后再提交；批量新增时注意去重 |
| 自动化"更新时赋值"配好了，但新建的流水/数据里该字段仍为空 | 漏配了「新增数据」tab（两个 tab 都要配） | 滚到 `*主表字段赋值` 标题处检查 `无可更新数据时新增` 是否勾选；勾选则两栏都配（见 `../automation/12-editor.md`） |
| 滚动后自动化赋值区只剩一栏，找不到「新增数据」 | `更新数据 / 新增数据` 的 tab 行紧贴在赋值区上方，滚到列表中部就被滚出视口 | 把 `.ant-drawer-body` 往上滚到 `*主表字段赋值` 标题露出，再切 tab（见 `../automation/12-editor.md`） |
| 在自动化抽屉里滚动，右侧内容不动/左侧列表却动了 | 页面里有两个滚动容器，滚错了 | 必须滚 `.ant-drawer-body`；左侧是 `.rulelist-container` |
| 点 `+ 字段` 后加进来的是相邻字段（如想要「出入库方向」却加了「调拨出库仓库」） | 字段多选浮层位置随 `+ 字段` 位置变化，用了固定坐标盲点 | 先截图确认浮层位置再点；误加的点行尾 `.auto-delete-o` 删除 |
