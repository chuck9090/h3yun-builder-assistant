# 长会话 checkpoint 与 compact（防 input 超 1000 item 报错）

> 适用：本技能任何一次需要长时间、大量工具调用的浏览器操作（如连续排查、批量调整、权限批量配置、截图、公式粘贴、代码上线等）。
> 实测日期：2026-12-17；依据 OpenCode V2.5.1 真实失败会话数据（已脱敏）与官方 compaction 文档核对。

## 为什么会报错（实测结论）

- 报错原文：`The parameter input specified in the request are not valid: Invalid input: Maximum of 1000 items allowed in input`（HTTP 400）。
- 上限是单次模型请求 `input` 数组最多 **1000 个 item**（Responses API 限制）。每条 user/assistant message、每个 tool_call 及其 tool_result、每个 reasoning/text 块都可能各自算 item；`tool_call + tool_result` 最占数量。
- **不是 token 超限，也不是“浏览器操作步骤超过 200 次”**。实测某次失败会话：
  - 报错时上下文估算约 37.4 万 token，远低于 1M 窗口（触发线 89 万），所以自动 compaction **不会触发**；
  - 该会话仅在中途发生过 1 次 compaction，之后**累计约 348 次工具调用**，估算 item ≈ 1058 才撞线；
  - 另一失败会话从会话开始累计约 599 次工具调用（估算 item ≈ 2171）从未 compact 也撞线了。
- 结论：**token 没满也照样会撞 1000 item 上限**，必须按工具调用次数主动 checkpoint + compact。

## 计数口径与阈值（方案 A，180 次）

- 计数对象：**自上次 compact（或会话开始）以来，本技能执行的所有工具调用次数**（浏览器 `browse.*`/`browser.*`、`read`/`write`/`edit`/`grep`/`glob`/`shell`/`execute` 等，一个 assistant 回复里的多次并行调用每次各计 1 次）。
- 触发线：累计达到 **180 次**（预警线；留出约 1.5~2 倍安全余量，防止单次提醒/工具结果后下一请求就撞 1000）。
- 重置：一次 compact 完成后计数**归零**重新计；下一次累计到 180 次再执行同样流程。
- 每个安全节点（当前页面操作完成、表单/列表已保存并回读、等待用户确认前）先自查一次计数；**不要等到报错再处理**。

## 执行流程（checkpoint → compact → 等待 → 恢复）

### 1. 写 checkpoint 到当前工作目录

在 compact 前，把后续恢复需要的事实写成一个 Markdown 文件到**当前工作目录**，例如 `操作checkpoint_<主题>.md`（同一任务后续可覆盖更新或按序号追加）。内容至少包含：

| 项 | 必须写清的事实 |
|---|---|
| 目标与范围 | 当前任务目标、本轮要改动/核查的对象（应用名 / 表单名 + 编码 / 节点 / 控件 / 文件） |
| 进度 | 已完成清单（含保存/回读结果）、进行中项、待办项 |
| 关键定位 | 已确认的 URL（设计器 / 流程 / 列表 / 页签）、选择器或接口、已取得的编码/ID |
| 浏览器现场 | 当前 tab、当前页面、打开中的弹窗/抽屉、未提交的修改（如有） |
| 授权与约束 | 已获得的用户授权范围（上线授权、只读授权、B 级验证授权等）及红线（不删、不清空、不覆盖其他页面设计等） |
| 避免重复 | 已试过且失败的做法/报错；哪些已验证「保存成功 + 回读一致」可不再重复验证 |

- 写文件的动作也要遵守本技能脱敏红线：不写 `.h3token`、完整源码、敏感租户信息；只写定位链与结论摘要。
- 不能把未保存的改动只留内存：能保存的先按规范保存并回读，把状态落定再 compact。

### 2. 执行 compact

- 方式一（推荐，Code Mode 内或 shell 均可调用当前后台服务）：
  `opencode api post /api/session/{当前 sessionID}/compact --data '{}'`
  （当前会话 ID 可从环境变量 `$env:OPENCODE_SESSION_ID` 取）
- 方式二：在会话里由用户/客户端触发 `/compact`。
- 等待完成：收到压缩摘要或 `session.compaction.*` 事件完成后才算完成；compact 是**有损压缩**，近期约 15,000 token 由 `compaction.keep.tokens` 保留，细节靠刚才写的 checkpoint md 补全。

### 3. 等待完成后再继续

- compact 完成前不要发起新的浏览器操作，避免压缩态与页面状态错位。
- compact 完成后先**读回 checkpoint 文件**（并核对浏览器当前页面/tab 是否还在、登录是否仍有效），再继续后续步骤。
- 计数从 0 重新计；下一次到 180 次前重复同样流程。

## 注意事项

- 不依赖自动 compaction：1M 窗口下 token 使用率过低，自动压缩永远不会触发，而 1000 item 上限会先到。
- 不要为了省次数而跳过必要验证（A 级回读、上线前刷新/重新 load 防覆盖、弹窗授权等红线照常执行）。
- 能合并的工具调用尽量合并（例如一次 `eval` 批量读取、避免重复 `snapshot`/`screenshot`），但不得因此省略规则要求的关键步骤。
- 本规则不改变任何权限、写入授权、只读确认等门禁；checkpoint 文件本身不含客户敏感数据全文。
