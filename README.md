# h3yun-builder-assistant（氚云搭建技能）

把氚云官方帮助中心里**搭建/配置类**文档（不含开发者/代码部分）整理成可执行的配置手册，供 AI 在**用户明确要求使用 `h3yun-builder-assistant` 技能后**，回答"这个配置在氚云哪里改、怎么配"以及用浏览器实际操作后台时使用。同时内置"按客户权限表批量配置角色权限"的可验证流程（解析 → 确认 → 备份 → 配置 → 回读复核 → 交付）。

## 目录

```
AGENTS.md                     项目级协作规范（页面/操作分层、脱敏、权限红线、自检）
SKILL.md                      核心心智模型、快速定位表、执行规范、角色权限批量配置、高频函数
references/
  00-source-index.md          218 篇官方原文索引（标题 / 链接 / 本地文件）
  form-design/                表单设计：添加/选中/移动/删除控件、默认值、隐藏条件、公式、校验、表单属性、控件说明
  workflow-design/            流程设计：开关、节点、流转、超时、会签、处理人、节点操作权限
  form-settings/              表单设置：字段权限、提交校验、导入规则、详情页、功能按钮、关联表单、外链
  print-template/             打印模板：新建、打印设计、Excel 画布、富文本、子表循环、保存发布
  list-design/                列表设计：筛选、分组筛选、工具栏、8 种视图、列顺序
  dashboard/                  仪表盘：图表通用配置、各类图表、计算字段
  automation/                 自动化：触发节点、执行节点、字段赋值、排障
  app-management/             应用配置与应用发布
  org-permission/             组织机构、角色权限、数据权限、字段/按钮权限
  permission-batch/           角色权限批量配置（API / 模型 / 坑位 / 模板）
  system/                     系统管理、插件、AI 能力中心、高级数据源
  basics/                     术语、登录、工作台、日常使用、批量导入
  recipes/                    函数速查与典型场景配方
  ui-playbook/                后台结构、常见坑、验证清单
tools/crawl.mjs               文档抓取脚本（更新用）

每个页面文件夹都有 `00-index.md`，先看索引定位操作，再打开具体操作文件。
```

## 来源

- 官方帮助中心：https://help.h3yun.com
- 抓取范围：帮助文档（氚云简介 / 新手入门 / 用户使用手册 / 应用搭建手册 / 系统管理手册）+ 实践指南
- 排除：开发者手册、数据模型、系统表、解决方案、更新动态
- 抓取时间：2026-11；共 218 页，约 45 万字原文
- 角色权限批量配置流程与 `references/permission-batch/` 整合自 `h3yun-role-permission`（GPL-3.0），保留其原始结论与踩坑记录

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

- **本技能仅按技能 ID 强制指定才启用**：必须明确说"用 h3yun-builder-assistant"；仅说"氚云搭建技能""搭建技能"等泛称不会触发（环境中可能装有另一个氚云官方搭建技能，泛称无法区分）。
- 问"在哪配"：先看 `SKILL.md` 的快速定位表，进入对应页面文件夹的 `00-index.md`。
- 问"怎么配/动手配"：页面 `00-index.md` → 具体操作文件；浏览器操作细节读 `ui-playbook/`，改完回读验证。
- 问"按权限表批量配权限/核对线上权限"：先按 `SKILL.md` 第四章的触发门禁询问用户，确认后执行 9 步流程；API、坑位、模板读 `permission-batch/`。
- 写代码（C#/JS）不要用本技能，用 `h3yun-dev-assistant`。
