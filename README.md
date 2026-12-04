# h3yun-builder-assistant（氚云搭建技能）

把氚云官方帮助中心里**搭建/配置类**文档（不含开发者/代码部分）整理成可执行的配置手册，供 AI 在回答"这个配置在氚云哪里改、怎么配"以及用浏览器实际操作后台时使用。同时内置"按客户权限表批量配置角色权限"的可验证流程（解析 → 确认 → 备份 → 配置 → 回读复核 → 交付）。

## 目录

```
AGENTS.md                     项目级协作规范（结构约定、内容规范、客户信息脱敏、权限硬约束、自检清单）
SKILL.md                      核心心智模型、快速定位表、执行规范、角色权限批量配置、高频函数、文档缺口
references/
  00-source-index.md          218 篇官方原文索引（标题 / 链接 / 本地文件）
  01-form-design.md           表单设计：控件、控件属性、表单属性、隐藏条件/默认值/公式/校验
  02-workflow-form-settings.md 流程设计 + 表单设置（字段权限、提交校验、打印、功能按钮等）
  03-list-dashboard.md        列表设计（筛选/工具栏/7 种视图）+ 仪表盘（21 种图表、计算字段）
  04-automation.md            自动化：触发节点、执行节点、字段赋值（57 个函数）
  05-recipes.md               函数速查（17 个）+ 22 个典型场景配方（自动化/扫码/AI）
  06-org-permission.md        组织机构、角色与数据权限、系统管理、高级数据源
  07-plugins-ai.md            插件（第三方连接/电子签章/短信…）+ AI 能力中心
  08-app-basics.md            术语表、应用管理与发布、新手入门、日常使用
  09-ui-playbook.md           后台页面结构 + 浏览器操作实战要点（易错点清单）
  10-role-permission-api.md   权限管理页官方 API、备份/指纹脚本、REST 兜底
  11-role-permission-model.md 权限模型：数据范围、标准操作、按钮依附、组织域
  12-role-permission-pitfalls.md 权限配置 22 个高频坑与处置
  13-role-permission-templates.md 权限作业单/诊断/交付/复核模板与 Excel 解析脚本
tools/crawl.mjs               文档抓取脚本（更新用）
```

## 来源

- 官方帮助中心：https://help.h3yun.com
- 抓取范围：帮助文档（氚云简介 / 新手入门 / 用户使用手册 / 应用搭建手册 / 系统管理手册）+ 实践指南
- 排除：开发者手册、数据模型、系统表、解决方案、更新动态
- 抓取时间：2026-11；共 218 页，约 45 万字原文
- 角色权限批量配置流程与 `references/10~13-role-permission-*.md` 整合自 `h3yun-role-permission`（GPL-3.0），保留其原始结论与踩坑记录

## 更新文档

```powershell
# 依赖：node 18+、cheerio、turndown
cd tools
npm i cheerio turndown
node crawl.mjs "<输出目录>"          # 抓取全部页面为 Markdown
node crawl.mjs "<输出目录>" --list-only   # 只生成 _pages.json（看目录清单）
```

然后用新的 Markdown 重新提炼各 `references/*.md`。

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

- 问"在哪配"：先看 `SKILL.md` 的快速定位表，再按需加载对应 reference。
- 问"怎么配/动手配"：加载对应 reference + `09-ui-playbook.md`，按入口路径操作，改完回读验证。
- 问"按权限表批量配权限/核对线上权限"：先按 `SKILL.md` 第四章的触发门禁询问用户，确认后执行 9 步流程；API、坑位、模板分别读 `10`~`13`。
- 写代码（C#/JS）不要用本技能，用 `h3yun-dev-assistant`。
