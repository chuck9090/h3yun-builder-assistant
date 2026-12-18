# 自定义列表页（Vue 模板）上线

> 适用范围：把本地 `氚云代码/<应用>/<表单>/<表单>.vue` 这类**自定义列表页模板**上线到氚云后台。
> 与 `16-code-online.md`（列表设计的 `前端代码` / `后端代码` 两个页签）**不是同一入口**，走错页签会找不到粘贴位置。
> 实现方案：**浏览器操作 + 同源接口读写**，不调用官方 MCP `h3yundev`。
> 依据：2026-12 在真实应用的自定义列表页实测通过（PC 端约 3.7 万 → 4.2 万字符、三版迭代均成功）。

## 0. 一句话定位

Vue 模板**不在** `列表设计 → 前端代码`，而是存在列表视图对象的 `customViewSetting` 字段里，是一段 JSON 数组，按 `type` 分 PC 端和手机端两套模板。

## 1. 数据落点：customViewSetting

`GET /v1/view/designer/load?schemaCode={schemaCode}` 返回的 `ReturnData` 是**视图对象数组**：

- `isMain: true` 的是主视图（`displayName` 常为 `--`），它的 `behindCode` 才是「后端代码」页签存的内容；
- `isMain: false` 的那条才是**自定义列表页**（`displayName` 通常就是列表页名称），Vue 模板存在它的 `customViewSetting`。

`customViewSetting` 是**字符串化的 JSON**，结构：

```json
[
  {
    "type": 1,
    "isSupport": true,
    "id": "<guid>",
    "templates": [
      { "title": "<列表页名称>", "id": "<guid>", "template": "<template>...</template>", "isDefault": true }
    ]
  },
  {
    "type": 2,
    "isSupport": true,
    "id": "<guid>",
    "templates": [ { "title": "<列表页名称>", "id": "<guid>", "template": "...", "isDefault": true } ]
  }
]
```

| type | 含义 | 对应界面 |
| --- | --- | --- |
| `1` | **电脑端（PC）** 模板 | 列表设计 → 默认显示 → 电脑端 |
| `2` | **手机端（移动端）** 模板 | 列表设计 → 默认显示 → 手机端 |

要点：

- **两套模板内容不同、各自独立**，不是同一份代码的两个副本。实测两端列数与列名都不同（PC 14 列、手机端 15 列，各有独占列）。
- 改哪端就只替换哪端的 `template`，另一端的 `template` 必须**原样保留**，否则会被整体覆盖。
- `template` 是完整的单文件 `.vue`（`<template>` + `<script>` + `<style scoped>`），存在 JSON 字符串里时所有换行是真实的 `\n`，双引号已转义。

## 2. 判断本地 .vue 对应哪一套

本地只有一份 `.vue`，必须先确认它是基于 PC 还是手机端改的，**不能想当然按 PC 处理**。

```js
// 在已登录的页面里执行；t1 / t2 为线上两套模板，local 为本地文件文本
var norm = s => s.replace(/\r/g, '');           // 统一去掉 CR，只比 LF
var L = norm(local), A = norm(t1), B = norm(t2);

// 1) 长度最接近的通常是基线
// 2) 找第一个差异字符的位置：差异位置越靠后、差异越少，越可能是它的基线
function diffAt(a, b) {
  var n = Math.min(a.length, b.length);
  for (var i = 0; i < n; i++) if (a[i] !== b[i]) return i;
  return a.length === b.length ? -1 : n;
}
```

实测判据（比长度更可靠）：

- 用 `columns` 数组比对：两端列数与列名不同，各自有独占列（示例为 14 项 vs 15 项）。
- 用特征字符串比对：两端各有独占的类名 / 变量名（如某一端的 `qty-*` 类、另一端的 `purchase*` 变量），本地文件里命中哪端特征更多，就更接近哪端。
- 与哪端「第一个差异位置」越靠后、差异块越少（按行做集合差集统计），就是哪端的基线。

## 3. 六个可复用的技巧

### 3.1 大文件怎么送进页面（关键）

页面是 HTTPS，`fetch('http://127.0.0.1:xxxx')` 会被混合内容策略拦掉（`TypeError: Failed to fetch`）。可行做法：

1. 在页面里注入一个隐藏的 `<input type="file">`：
   ```js
   var inp = document.createElement('input');
   inp.type = 'file'; inp.id = '__h3vue';
   inp.style.cssText = 'position:fixed;left:0;top:0;width:180px;height:26px;z-index:99999';
   document.body.appendChild(inp);
   ```
2. 用 `browse.upload` 选中该 input 并指定文件路径。
   注意：`upload` 的 `files` 必须是绝对路径且**落在 browse 的 file roots 内**（默认 `%TEMP%`）。项目在桌面等目录时先 `Copy-Item` 到 `%TEMP%\opencode\`。
3. 页面内读文件：
   ```js
   var txt = await document.getElementById('__h3vue').files[0].text();
   ```

这样 4 万字符的模板不用经过对话传输，也不会被 URL 长度或剪贴板限制卡住。

### 3.2 用接口保存，不要用编辑器粘贴

自定义列表页**没有**现成的代码编辑器页签可直接粘贴，走接口：

```
GET  /v1/view/designer/load?schemaCode={schemaCode}   取最新 viewSettings
POST /v1/view/designer/save                            body: { schemaCode, viewSettings: [完整视图对象数组] }
```

保存返回 `{"returnData": true, "successful": true}`。

**必须只改 `template` 一个字段**，`customViewSetting` 里其他键（`id` / `isDefault` / `isSupport` / `title`）和视图对象其他字段（`list` / `queryItems` / `actions` / `behindCode` / `javascript` …）全部原样保留：

```js
var cv = JSON.parse(v.customViewSetting || '[]');
cv.filter(c => c.type === 1)[0].templates[0].template = newTemplate;  // 只改这一行
v.customViewSetting = JSON.stringify(cv);
```

### 3.3 换行统一成 LF

本地 `.vue` 通常是 CRLF（Windows），线上模板是 LF。写入前必须归一：

```js
var normalized = raw.split('\r\n').join('\n').split('\r').join('\n');
```

不归一也能保存成功，但回读逐字比对会因 `\r` 差异永远对不上，且后续 diff 噪音很大。

### 3.4 防覆盖：写入前重新 load 并核对基线长度

保存会把**整份 viewSettings** 提交，包括两个视图对象、所有列、筛选、按钮、另一个端的模板。所以：

```js
// 1) 先 load 最新结构
// 2) 核对目标端的 template 长度与授权时基线一致，不一致立即中止
if (curT1.length !== baselineLen) return { aborted: true, reason: 'baseline changed' };
// 3) 才替换 + 立即 save
```

### 3.5 回读要逐字比对，并且检查未改端

```js
function diffAt(a, b) {
  var n = Math.min(a.length, b.length);
  for (var i = 0; i < n; i++) if (a[i] !== b[i]) return i;
  return a.length === b.length ? -1 : n;
}
// 通过项：pcIdentical === true、pcFirstDiff === -1、mobileUnchanged === true（长度等于改前值）
```

多验收一项：**另一个端的 template 长度与写入前完全一致**，这是防误覆盖的最后一道闸。

### 3.6 运行验证：怎么在真实列表页看效果

设计器 URL（`/nx/designer/view/{appId}/{schemaCode}`）只给设计器，看不到渲染结果。真实列表页地址：

```
https://www.h3yun.com/nx/application/{appId}/{schemaCode}
```

打开方式是先到 `/nx/workbench`，点对应应用图标进入。

验证要点：

- 视口宽度：默认 1267px 时右侧宽列会被挤出可视区，先 `emulate({ viewport: { width: 1920, height: 1000 } })` 再 `reload`。
- 截图：`clip` 指定右侧区域，`scale: "device"` 出高清图。
- 悬浮窗验证：
  ```js
  // 找元素坐标 → browse.hover → 读 .step-tip 文本
  document.querySelectorAll('tbody tr')[i].querySelectorAll('.step')[j].getBoundingClientRect()
  document.querySelector('.step-tip').innerText
  ```
- 想直接读组件数据时：Vue 2 的 `el.__vue__` 在本平台**取不到**（返回 undefined），不要指望读 `rows`；改为读渲染后的 DOM 或悬浮窗文本。

## 4. 完整执行清单

| 步 | 动作 | 判据 |
| --- | --- | --- |
| 1 | 读本地 `.vue`，记长度、行数 | 文件存在且非空 |
| 2 | 只读打开 `/nx/designer/view/{appId}/{schemaCode}`，`load` 取 `customViewSetting` | 拿到 type:1 / type:2 两套 `template` 与长度 |
| 3 | 判断本地对应哪端（第 2 节） | 差异块明显更少的那端 |
| 4 | 生成差异摘要，`question` 弹窗授权 | 用户选「授权上线」 |
| 5 | 刷新页面 / 重新 `load`，核对基线长度未变 | 长度完全一致才继续 |
| 6 | 注入 file input → `browse.upload` → 页面读文件 → 归一 CRLF | 页面内长度与本地归一后长度一致 |
| 7 | 只替换目标端 `template` → `POST view/designer/save` | `successful: true` |
| 8 | 重新 `load` 回读，逐字比对 + 检查另一端长度 | `firstDiff === -1` 且另一端未变 |
| 9 | 打开真实列表页，截图与悬浮窗验证 | 新元素渲染出来 |

## 5. 易错点

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 列表设计里找不到 Vue 粘贴位置 | 走错入口，它在 `customViewSetting` 不在代码页签 | 按本文走接口保存 |
| 保存后手机端样式全变了 | 覆盖了 type:2 | 保存前只取目标 `type` 的 `templates[0]` |
| 回读长度对得上但内容不一致 | CRLF / LF 差异 | 写入前归一换行 |
| `fetch('http://127.0.0.1:port')` 报 `Failed to fetch` | HTTPS 页面的混合内容限制 | 改用 `browse.upload` 注入文件 |
| `browse.upload` 报 outside the file roots | 文件不在 browse 可访问目录 | 先复制到 `%TEMP%\opencode\` |
| `el.__vue__` 拿不到组件实例 | 该平台 Vue 实例未挂到 DOM | 改读 DOM / 悬浮窗文本 |
| 真实列表页打开是空白 | 用了 `/nx/app/...` 错误路由 | 正确路由是 `/nx/application/{appId}/{schemaCode}` |
| 右侧宽列看不到 | 视口太窄被横向滚动挤出 | 视口调到 1920 宽再截图 |
| 保存成功但界面没变 | 只改了 `behindCode` 没改 `customViewSetting`（或反之） | 前端渲染看 `customViewSetting`，`doAction` 数据看 `behindCode`，两处要配套上线 |

## 6. 与 16-code-online.md 的分工

| 要上线的东西 | 入口 | 文档 |
| --- | --- | --- |
| `form-frontend.js` / `form-backend.cs` | 表单设计 → 前端代码 / 后端代码 | `../form-design/21-code-online.md` |
| `list-frontend.js` / `list-backend.cs` | 列表设计 → 前端代码 / 后端代码 | `16-code-online.md` |
| `<表单>.vue`（自定义列表页） | 列表设计 → 自定义列表页 → `customViewSetting` | **本文** |

注意：`list-backend.cs` 走的是**主视图的 `behindCode`**（`isMain: true` 的那条），`<表单>.vue` 走的是**非主视图的 `customViewSetting`**（`isMain: false` 的那条）。同一个 `view/designer/load` 响应里能看到两者，但保存时改的是同一个 `viewSettings` 数组的不同位置。
