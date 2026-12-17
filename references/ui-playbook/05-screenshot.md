# 页面截图（列表页 / 表单详情页自适应裁剪与长图）

> 适用：用浏览器工具给氚云应用的「列表页」「表单详情页 / 新增页」截图。
> 要求：**自动适应用户浏览器窗口大小与分辨率**，去掉左侧表单清单，只保留列表页或表单详情页。
> 实测日期：2026-12-17；界面与类名以当前页面为准。

## 1. 入口与工具

- 首选 `browse.*`（CDP 扩展控制真实浏览器）：`navigate`、`snapshot`、`click`、`wait_for`、`emulate`（调视口）、`eval`、`screenshot`（`clip` 裁切）、`press`。
- 只有 `browser.*` 时：它有 `screenshot`（`fullPage` / `ref`）与 `evaluate`，但**没有视口模拟**，表单长图方案（§4）不可用，只能截当前视口或 `fullPage`，必须向用户说明限制。
- 没有可用 tag 时用 `browse.navigate` 打开后台页面（后台标签即可）；用完关闭自己开的 tab。
- 截图是**只读操作**：只打开页面、点`新增`或明细行，不填写、不暂存、不提交、不改任何数据。
- 截图 `path` 必须在浏览器工具的 file roots 内（默认 `%TEMP%`，如 `C:\Users\PC\AppData\Local\Temp`）；直接写项目/桌面目录会报 `outside the file roots`。**先存临时目录，再用 shell 复制到目标目录**。
- 按「操作播报约定」，每步操作前播报一句。

## 2. 页面几何结构（实测）

应用运行页 URL `/nx/application/{appId}/{schemaCode}`，一次访问三块区域：

| 区域 | 选择器 | 实测说明 |
|---|---|---|
| 左侧表单清单 | `aside#h3-layout-content-left`（`.content-left`） | 贴左，宽恒为 239px（1366～2560 视口实测一致） |
| 主内容区 | `section.content-main` | `x=239`，宽 `vw-239`，高 `vh`，即左侧清单之外的全部区域 |
| 主内容顶部栏 | `.content-header` | 高 48px：表名、`设计表单`、用户入口 |
| 列表视图 | `.app-view` / `.runtime-view-content` / `.view-body` / `.h3-grid-view` | 列表页数据区（位于主内容区内） |
| 表单弹层（新增 / 详情抽屉） | `.form-container`（位于 `.ant-drawer-open` → `.ant-drawer-content-wrapper` 内） | **宽 = 视口宽 × 80%**，x 居中，高 = 视口高，y=0 |
| 弹层头 | `.form-header`（详情页，高 48px） | 详情页另有汇总条 `.form-summary`（高 64px）；新增页头部区约 68px |
| 表单滚动区 | `.form-core-wrapper` > `.form-core` | `.form-core` 是内部滚动容器（`overflow-y:auto`），真正的表单内容在此 |
| 弹层底部 | `.form-footer`（高 48px） | **新增页有 footer，详情页没有 footer**；详情页用 `.form-container` 底部兜底 |

关键结论：**抽屉宽、位置、高全部由视口决定（80% 宽、居中、占满视口高）**，不能写死截图坐标，必须截图前用 `getBoundingClientRect()` 实时计算。

实测不同视口下的弹层（width × height → 弹层宽 / x）：1366×768 → 1093 / 273；1440×900 → 1152 / 288；1536×864 → 1229 / 307；1920×1080 → 1536 / 384；2560×1440 → 2048 / 512。左侧栏恒 239px。

## 3. 列表页截图（去掉左侧表单清单）

1. 打开列表页 `/nx/application/{appId}/{schemaCode}`，`wait_for({ tab, ms: 1500 })` 等加载（必要时再 `wait_for({ selector: '.h3-grid-view' })`）。
2. 用 `eval` 实时测量主内容区 clip（**从 DOM 取边界，不写死 239**）：

```js
const r = await tools.browse.eval({
  tab,
  expression: `(() => {
    const sb = document.querySelector('#h3-layout-content-left') || document.querySelector('aside.content-left');
    const main = document.querySelector('.content-main');
    const x = sb ? Math.round(sb.getBoundingClientRect().right)
                 : main ? Math.round(main.getBoundingClientRect().left) : 0;
    return { x, y: 0, width: Math.round(window.innerWidth) - x, height: Math.round(window.innerHeight) };
  })()`
});
```

3. 截图：`tools.browse.screenshot({ tab, clip: r.value, path: '…\\list.png' })`。
4. 校验：图里没有左侧表单清单；保留顶部标题栏、列表工具栏与数据区；`width` 约等于 `innerWidth - 239`。窗口大小或分辨率变化时无需改代码，clip 自动跟随。
5. 高 DPI 屏：`screenshot` 默认 `scale: "css"`，1 图素 = 1 CSS 像素，clip 用 CSS 像素即可；需要物理分辨率再传 `scale: "device"`（未实测）。

> 说明：`screenshot({ selector: '.content-main' })` 也能截主内容区；但元素高度等于视口、内部再有滚动容器时 `clip` 更稳、可精确到像素。

## 4. 表单详情页 / 新增页长图（整页展开）

### 4.1 为什么这样做

- 弹层高 = 视口高，`.form-core` 内部滚动；普通视口截图只看到上半截。
- **`fullPage` 无效**：它只扩展 document 高度，弹层内部滚动容器 `.form-core` 不会展开，下半部分仍然缺失。
- **不要用 CSS 强行展开**（把 `.form-core` / `.form-body` / `.ant-tabs*` 设 `height:auto; overflow:visible; flex:0 0 auto`）：会破坏 flex 布局，`.form-core` 宽度被子表撑到数千像素、字段被横向裁切。正确做法是**调高视口**，让弹层自然展开到完整内容高度。

### 4.2 步骤

1. 打开列表页，点击`新增`：
   - `snapshot` 找 `button "新增" [ref=...]` 后 `click({ tab, ref })`；或直接 `click({ tab, selector: 'button:has-text("新增")' })`。
   - 详情页：点击明细行的数据标题（`.tg-cell .tg-link`），打开同一 `.form-container` 抽屉。
   - 不要用 `?bizObjectId=` 拼 URL 打开新增页（实测无效，必须点按钮）。
2. `wait_for({ tab, selector: '.form-core', timeoutMs: 20000 })`，再 `wait_for({ tab, ms: 1000 })` 等表单渲染完。
3. 记下当前视口宽 `VW`（`eval('innerWidth')`）。**先压小视口测内容真实高度**：`emulate({ tab, viewport: { width: VW, height: 360, deviceScaleFactor: 1, mobile: false } })` → 等 800ms → 读 `.form-core.scrollHeight`。
   - 视口高大于内容时 `.form-core` 会被拉伸填满（`scrollHeight == clientHeight`），量不到真实内容；必须小视口让内容溢出才量得到。
4. **迭代调高视口直到无纵向溢出**（最多 5 次，一般 2 次收敛）：

```js
const EX = `(() => {
  const c = document.querySelector('.form-core');
  const t = document.querySelector('.form-container');
  const f = document.querySelector('.form-footer');
  const cr = t.getBoundingClientRect();
  const fb = f ? Math.round(f.getBoundingClientRect().bottom) : Math.round(cr.bottom);
  return { sh: c.scrollHeight, ch: c.clientHeight,
           cw: Math.round(cr.width), cx: Math.round(cr.left), fb, vh: innerHeight };
})()`;

let g = (await tools.browse.eval({ tab, expression: EX })).value;
let need = g.sh, tries = 0;
while (tries < 5) {
  const H = need + 116;   // 头约 68 + footer 48 的余量；详情页无 footer 时同样够
  await tools.browse.emulate({ tab, viewport: { width: VW, height: H, deviceScaleFactor: 1, mobile: false } });
  await tools.browse.wait_for({ tab, ms: 750 });
  g = (await tools.browse.eval({ tab, expression: EX })).value;
  tries++;
  if (g.sh <= g.ch + 1) break;
  need += (g.sh - g.ch) + 16;
}
```

5. **按弹层几何裁切截图**：

```js
const shot = await tools.browse.screenshot({
  tab,
  clip: { x: g.cx, y: 0, width: g.cw, height: g.fb },
  path: tempPng
});
```

   - `g.cx / g.cw` 为 `.form-container` 的实时左边界 / 宽度，`g.fb` 为 footer 底部（无 footer 取容器底部）。
   - 弹层位于遮罩之上，clip 天然不含左侧清单与列表背景；即使窗口很窄、弹层 x 小于 239 也一样干净。
   - 弹层 `y=0`，clip 从 0 开始。
6. **关闭并还原**：`press({ tab, key: 'Escape' })` → 等 500ms（若弹「确定退出编辑？」点`确定`）→ `emulate({ tab, viewport: 'reset' })` 还原用户视口 → 关闭自己开的 tab。**不还原会把用户浏览器留在超高的模拟视口里。**
7. 校验图片：`shot.width` 为弹层宽（随视口变化），`shot.height ≈ g.fb`；`g.sh - g.ch ≤ 1`（说明收敛）；首字段到最底部全部可见、无大块空白。
8. **统一输出宽度（可选）**：若需要固定宽度规格（例如历史文档统一 1229px 宽的抽屉图），先 `emulate({ width: 1536 })`（抽屉宽 = 80% = 1229）再执行第 3～5 步；**默认保持用户当前视口宽度，才是真正的自适应**，高度由算法自动量。

## 5. 批量截图

- 按批分组，每批 6～13 张、单张约 10 秒；每张记录 `{ code, name, tries, overflow, size, err }`。
- 单张失败（没有`新增`按钮、超时）记录 `err` 后继续，不中断整批；结束后汇总。
- 每张结束都 `Escape` 关弹层、等 400ms 再进下一张。
- `execute` 里写多行 JS 时，把 `eval` 表达式抽成双引号字符串常量（如上 `EX`），避免嵌套反引号/正则转义导致的 `SyntaxError`。
- 全部截完后统一把临时目录截图复制到目标目录并重命名，清理临时文件。

## 6. 注意事项（踩坑汇总）

| 现象 | 原因 | 处理 |
|---|---|---|
| 长图缺下半部分 | 弹层 100vh + `.form-core` 内部滚动 | 调高视口（§4），不要用 `fullPage` |
| CSS 强行展开后字段横向裁切、右侧出屏 | flex 布局被 `height:auto` 破坏，`.form-core` 被撑宽到数千像素 | 不改 DOM/CSS，用调高视口方案 |
| 调高视口后仍溢出 | 宽度不变但内容重排（表格/子表高度变化） | 按差值 +16 再调，最多 5 轮；每轮重测 `sh/ch` |
| 量到的高度不对 | 视口高 > 内容时 `.form-core` 被拉伸填满 | 先用小视口（高 240～360）量 `scrollHeight` |
| 详情页取 `.form-footer` 为 null | 详情页无 footer、多 `.form-summary` | `footer ? footer.bottom : container.bottom` 兜底 |
| 直接带 `?bizObjectId=` 打不开新增页 | 新增页只能由按钮触发 | 先开列表页再点`新增` |
| 点按钮被 `ant-drawer-mask` 盖住 | 上一个弹层没关 | 先 `Escape` 关弹层再操作 |
| 截图路径报 `outside the file roots` | 直接写到项目/桌面 | 先存 `%TEMP%` 再复制 |
| 结束后用户浏览器视口变超大 | 未重置 emulate | 收尾 `emulate({ viewport: 'reset' })` |
| 图尺寸对但缺字段/底部空白大 | 没收敛就截或误用视口截图 | 确认 `sh <= ch + 1` 再截 |
| 只有 `browser.*` 工具 | 没有 `emulate` | 换 `browse.*`；只有 browser.* 时向用户说明只能截当前视口/`fullPage` |

限制：截图单边上限约 16384px、约 16MP；超长表单改用 `format: "jpeg"` 或分段截。

## 7. 验收清单

- [ ] 列表页：左侧表单清单完全裁掉；顶部标题栏 + 工具栏 + 列表数据完整；宽 = 视口宽 − 左侧栏宽。
- [ ] 表单详情/新增页：无左侧清单、无列表背景；`sh <= ch + 1`；从首字段到最底部完整可见；无大块空白。
- [ ] 换窗口/分辨率（如 1366×768、1920×1080）重新测量，clip 自动跟随，无写死坐标。
- [ ] 截完：`Escape` 关弹层、`viewport: "reset"` 还原、临时 tab 关闭、临时文件清理。
