# 角色权限批量配置

> 本页对应 `SKILL.md` 第四章的 9 步流程。只在用户确认要执行批量权限配置时使用。

## 文件索引

| 文件 | 内容 |
|---|---|
| [01-api.md](01-api.md) | 权限管理页官方 API、备份与指纹脚本、REST 兜底 |
| [02-model.md](02-model.md) | 权限模型：三层结构、`scopeType`、标准操作、按钮依附、组织域 |
| [03-pitfalls.md](03-pitfalls.md) | 22 个高频坑与处置（配错应用、虚拟滚动、假成功、组织域、回读超限等） |
| [04-templates.md](04-templates.md) | Excel 解析脚本、作业单、诊断/交付/复核报告、按钮清单、提问清单模板 |

## 执行顺序

1. 确认应用与角色（阻塞）
2. 全量备份（阻塞）
3. 三方差分 + 口径确认
4. 角色成员增量补齐
5. 表单权限与按钮分批写入、逐批回读
6. 独立复核 + 交付报告

## 相关页面

- 单个权限项在哪配：`../org-permission/00-index.md`
- 字段权限与流程节点权限：`../form-settings/01-field-permission.md`、`../workflow-design/14-node-permission.md`
