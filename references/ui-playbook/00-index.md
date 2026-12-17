# 后台操作实战

> 本页按「页面 → 操作」组织；先用索引定位操作，再打开对应文件。

## 操作播报约定（用浏览器落地时必守）

每执行一步浏览器操作（打开页面、点击、切 tab、滚动定位、保存提交）前，先用**一句中文**说明正在做什么、目的是什么，例如：

- 「正在打开表单 A 的设计器，确认它是否开启了流程。」
- 「正在回读控件的隐藏条件文本，核对刚才的改动。」

只播报一句，不罗列步骤、不堆细节；让用户能随时判断进度和是否卡住。改完集中汇报时再展开表格。

## 页面能力地图

后台整体结构、设计器结构、常见坑清单、验证清单、页面截图（列表页/表单详情页自适应裁剪与长图）。

## 文件索引

| 文件 | 内容 |
|---|---|
| [01-backend-structure.md](01-backend-structure.md) | 后台整体结构 |
| [02-pitfalls.md](02-pitfalls.md) | 常见坑清单 |
| [03-verification.md](03-verification.md) | 验证清单（改完必做） |
| [04-designer-structure.md](04-designer-structure.md) | 设计器与页面结构（流程设计器 / 表单设置页 / 列表页新增表单） |
| [05-screenshot.md](05-screenshot.md) | 页面截图：列表页 / 表单详情页按视口自适应裁剪、去左侧表单清单、长图展开（实测 2026-12-17） |
| [06-checkpoint-compact.md](06-checkpoint-compact.md) | 长会话 checkpoint 与 compact：累计 180 次工具调用先写检查点再压缩，防 input 超 1000 item 报错 |

## 相关页面

- `../form-design/00-index.md`
- `../workflow-design/00-index.md`
- `../list-design/00-index.md`
