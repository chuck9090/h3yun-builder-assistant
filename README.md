# h3yun-builder-assistant（氚云搭建技能）

把氚云官方帮助中心里**搭建/配置类**文档（不含开发者/代码开发部分）整理成可执行的配置手册。当识别到用户需要让 AI **操作浏览器**去氚云上搭建/调整应用、表单，或把本地代码上线时，先弹窗询问用户是否使用 `h3yun-builder-assistant` 技能，确认后回答"这个配置在氚云哪里改、怎么配"以及用浏览器实际操作后台。同时内置"按客户权限表批量配置角色权限"的可验证流程（解析 → 确认 → 备份 → 配置 → 回读复核 → 交付），以及本地「氚云代码」目录中表单/列表前后端代码的浏览器上线流程（先读取线上基线 → 弹窗授权 → 刷新页面粘贴保存或重新 load 嵌入后请求保存 → 回读；不调用官方 MCP）。

## 目录

```
AGENTS.md                     项目级协作规范（页面/操作分层、脱敏、权限红线、自检）
SKILL.md                      核心心智模型、快速定位表、执行规范、角色权限批量配置、本地代码上线、高频函数
references/
  00-source-index.md          218 篇官方原文索引（标题 / 链接 / 本地文件）
  form-design/                表单设计：添加/选中/移动/删除控件、默认值、隐藏条件、公式、校验、表单属性、控件说明、公式整段粘贴、表单前后端代码上线、结构接口读写（备份）
  workflow-design/            流程设计：开关、节点、流转、超时、会签、处理人、节点操作权限
  form-settings/              表单设置：字段权限、提交校验、导入规则、详情页、功能按钮、关联表单、外链
  print-template/             打印模板：新建、打印设计、Excel 画布、富文本、子表循环、保存发布
  list-design/                列表设计：筛选、分组筛选、工具栏、8 种视图、列顺序、列表前后端代码上线
  dashboard/                  仪表盘：图表通用配置、各类图表、计算字段
  automation/                 自动化：触发节点、执行节点、字段赋值、排障、公式整段粘贴
  app-management/             应用配置与应用发布
  org-permission/             组织机构、角色权限、数据权限、字段/按钮权限
  permission-batch/           角色权限批量配置（API / 模型 / 坑位 / 模板）
  history-fix/                历史数据处理（临时数据处理表单 + OnLoad 执行 SQL/业务对象、验证、注释停用）
  system/                     系统管理、插件、AI 能力中心、高级数据源
  basics/                     术语、登录、工作台、日常使用、批量导入
  recipes/                    函数速查与典型场景配方
  ui-playbook/                后台结构、常见坑、验证清单、页面截图（自适应裁剪与长图）

每个页面文件夹都有 `00-index.md`，先看索引定位操作，再打开具体操作文件。
```

## 来源

- 官方帮助中心：https://help.h3yun.com
- 收录范围：帮助文档（氚云简介 / 新手入门 / 用户使用手册 / 应用搭建手册 / 系统管理手册）+ 实践指南
- 排除：开发者手册、数据模型、系统表、解决方案、更新动态
- 整理时间：2026-11；共 218 页，约 45 万字原文
- 角色权限批量配置流程与 `references/permission-batch/` 整合自 `h3yun-role-permission`（GPL-3.0），保留其原始结论与踩坑记录

## 维护与更新

`references/` 是官方文档提炼后的成品，仓库不包含抓取工具，更新时按下面流程手动维护：

1. 直接打开 https://help.h3yun.com 对应原文，以页面当前文字为准；
2. 只改受影响的操作文件，并同步该页面 `00-index.md` 的文件索引与 `SKILL.md` 第七章参考文档表；
3. 官方文字与现场界面冲突时以现场界面为准，并在文件内注明实测日期；
4. 改完按 `references/ui-playbook/03-verification.md` 做 A 级回读验证。

## 发布与打包

推送以 `v` 开头的 Tag 后，GitHub Actions（`.github/workflows/release.yml`）会自动：

1. 校验 `SKILL.md` 存在、frontmatter `name` 为 `h3yun-builder-assistant`、其中引用的 `references/*.md` 全部存在；
2. 打包 `h3yun-builder-assistant-<版本>.zip`，ZIP 顶层为同名技能目录，内含 `SKILL.md`、`references/`、`LICENSE`；
3. 创建同名 GitHub Release 并上传 ZIP（已存在则覆盖上传）。

首次发布（仓库需先推到 GitHub）：

```powershell
git add -A
git commit -m "初始化技能项目：搭建手册 + 角色权限批量配置"
git branch -M main

# 先在 GitHub 建好空仓库，再执行：
git remote add origin https://github.com/<账号>/h3yun-builder-assistant.git
git push -u origin main

git tag v1.0.0
git push origin v1.0.0
```

说明：

- Tag 必须指向已推送到 `main` 的提交，workflow 才能检出完整代码。
- `GITHUB_TOKEN` 由仓库自动提供；workflow 已声明 `permissions: contents: write`。
- 仓库 Settings → Actions → General 的 Workflow permissions 需允许读写（默认即可）。
- 本地产物 `h3yun-builder-assistant-*.zip` 已在 `.gitignore` 中忽略，不会被误提交。

## 使用建议

- **触发方式**：当识别到用户需要让 AI 操作浏览器在氚云上做应用/表单搭建、调整，或把本地写好的代码上线时，先用弹窗询问是否使用 `h3yun-builder-assistant` 技能，用户同意后执行；用户直接点名 `h3yun-builder-assistant` 时视为已同意，直接启用。仅问"这个配置在哪改"等不需要操作浏览器的问题不弹窗、不触发。
- 问"在哪配"：先看 `SKILL.md` 的快速定位表，进入对应页面文件夹的 `00-index.md`。
- 问"怎么配/动手配"：页面 `00-index.md` → 具体操作文件；浏览器操作细节读 `ui-playbook/`，改完回读验证。
- 要截列表页 / 表单详情页截图（自动适配窗口大小与分辨率、去掉左侧表单清单、长表单全展开）：读 `ui-playbook/05-screenshot.md`，按视口实时测量 clip，截完还原视口并关闭临时 tab。
- 问"按权限表批量配权限/核对线上权限"：先按 `SKILL.md` 第四章的触发门禁询问用户，确认后执行 9 步流程；API、坑位、模板读 `permission-batch/`。
- 要处理历史数据 / 批量修复历史数据：按 `SKILL.md` 第六章，临时新建数据处理表单 → OnLoad 写 SQL 或业务对象处理代码（先询问用户选哪种）→ 列表点「新增」触发 → SQL 回读验证 → 成功后加注释并注释执行语句再保存；细节读 `history-fix/`。
- 写代码（C#/JS）不要用本技能，用 `h3yun-dev-assistant`；写好并落在本地「氚云代码」目录后，用本技能上线。
- 把本地写好的表单/列表前后端代码上线：按 `SKILL.md` 第五章（浏览器操作），先读取线上基线并弹窗授权；编辑器方式先刷新页面再把完整原文粘贴到 `前端代码`/`后端代码` 页签并保存，接口方式先重新 `load` 最新表单/列表结构、嵌入代码再请求保存（两种方式都防止覆盖其他页面的设计改动），最后刷新/重新 `load` 回读；表单/列表操作分别读 `form-design/21-code-online.md`、`list-design/16-code-online.md`。本技能不调用官方 MCP `h3yundev`（那是另一套实现方案）。
- 改表单结构前要备份、或要批量改控件属性/读字段真实公式与隐藏条件：用接口 `formdesign/load` / `formdesign/save`，**只需 `h3_token` + `engineCode` 两个请求头**（另加 `Referer`），不必逐个点界面。**注意保存会清空代码**：必须先用 `POST /v1/codeeditor/loadcode {schemaCode,type:1}` 取出 `jsCode`/`behindCode`，保存时原样带回，保存后回读比对；`formdesign/load` 本身不返回代码。详见 `form-design/22-api-structure-backup.md`。
- 长时间操作：自上次 compact 起累计 **180 次工具调用** 时，先在工作目录写 `操作checkpoint_<主题>.md`，再 `opencode api post /api/session/{sid}/compact --data '{}'`（或 `/compact`），等完成并读回 checkpoint 再继续，避免单请求 `input` 超 1000 item 报错；详见 `ui-playbook/06-checkpoint-compact.md`。
- 两条固定规则（见 `AGENTS.md`）：表单内控件统一按「1 行 3 列」排布；用浏览器操作后台时，每一步先用一句话播报当前进度。
