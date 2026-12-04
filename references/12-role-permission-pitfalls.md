# 已知坑与规避

按踩坑频率排序。遇到问题先查这里。

---

## 1. 配错应用：相似应用名导致全部白做

**现象**

配完了才发现配到了「副本_【业务应用】」或者「（不用）【业务应用】」上。

**原因**

客户权限表**只写表单名称，不写应用名称，也不会有 appCode**。而系统里同系列应用往往有 3~5 个，名字极像：

| 应用名 | 说明 |
|---|---|
| 【业务应用】 | ✅ 真正的目标 |
| （不用）【业务应用】 | 废弃的，但还挂着 |
| 副本_【业务应用】 | 有人复制出来的副本 |
| 【业务应用_其他行业版】 | 同系列，不同业务 |
| 【另一个业务应用】 | 完全不同的业务 |

**规避**

1. **登录后第一件事就是列应用让用户选**，不要凭表单名猜
2. 主动标出可疑项（带「副本」「不用」前缀的）
3. 确认后**锁定 appCode**，全程不再更换
4. 每次调用 `getRoleAclChildren` 都显式传这个 appCode，不要依赖页面当前选中项

> 这是**最高频的致命错误**。配错应用比配错权限更难查，因为所有接口都返回正常。

---

## 2. 权限页是虚拟滚动，DOM 操作基本不可行

**现象**

- `.permission-matrix__schema` 只能拿到 5~6 行，即使应用有 69 个对象
- 行的 `getBoundingClientRect().top` 出现 `-9952` 这种荒谬值（因为容器只有 418px 高，但 `scrollHeight` 是 26500）
- 滚动 `scrollTop` 后渲染的行不更新
- 无法通过坐标点击

**原因**

页面用了 `recycle-scroller`（虚拟列表），DOM 里只保留视口内的节点，其余节点用绝对定位挂在外层。

**规避**

**不要做 DOM 操作。一律用 `window.h3Daf.Api.Permission.*`。**

---

## 3. 点「保存」按钮可能根本不发请求

**现象**

在页面上点「保存」，弹出「保存成功」的 toast，但 `browser.network.list` 里没有任何新的 POST 请求。

**原因**

疑似前端状态判断问题（没有变更时短路返回）。也可能是前一步的配置没被识别为 dirty。

**规避**

- 用 `saveRoleAclNodes` API 写，不要依赖 UI 按钮
- 如果必须诊断，用 `10-role-permission-api.md` 里的 hook 脚本确认有没有发请求
- **不要因为看到「保存成功」就认为配置生效了，必须回读**

---

## 4. `saveRoleAclNodes` 返回成功但值没变

**现象**

```js
{ returnData: true, successful: true }
```

但回读发现 `hasAcl` 还是旧的。

**原因**

- `aclNode` 结构不完整（缺 `actionsAllChecked` / `viewPageScopeType` / `creatorOnlyActionCodes`）
- 或者传了自己拼的 `actions`，平台判定为无效节点

**规避**

1. `aclNode` 必须包含全部字段：

```js
{
  actions, actionsAllChecked: false, scopeType,
  customExpression: null, viewPageScopeType: 0,
  viewPageIds: [], creatorOnlyActionCodes: []
}
```

2. `actions` 必须基于 `getRoleAclChildren` 读到的原文映射，不能凭空构造
3. **写完立刻回读**，不信 `successful`

---

## 5. 自己拼 actions 会静默丢掉自定义按钮

**现象**

配完权限后发现表单上的自定义按钮（订单关闭、批量设置仓库等）全都消失了，但没有任何报错。

**原因**

`aclNode.actions` 传的是一个全新数组，只包含想开的操作。平台会用传入的数组**整体替换**原有 actions，没传的按钮就被删了。

**规避**

```js
// ✅ 永远这样写
const actions = (原节点.actions || []).map(a => ({
  code: a.code, name: a.name, type: a.type, roleAclNode: null,
  hasAcl: 目标集合.has(a.code)   // 自定义按钮单独判断
}));
```

**如果已经踩了**：从配置前备份里找回按钮 code，重新授权。

---

## 6. 回读体积超过工具上限

**现象**

```
browser.evaluate failed. Browser result exceeds 512000 JSON characters.
```

**原因**

`getRoleAclChildren` 一次传 60+ 个 schemaCodes，返回的每个节点都带完整 actions 数组（含 name、type），体积爆炸。

**规避**

- **一批 10~12 个 code**
- 只返回需要的字段，不要 `return 整个 returnData`

```js
// ✅ 精简返回
return (res.returnData||[]).map(s => s.code + '|' + s.hasAcl + '|' + s.roleAclNode.scopeType).join('\n');
```

---

## 7. `errorTitle` 里带完整 JWT

**现象**

打印错误对象时，输出里出现 `Bearer eyJhbGciOiJSUzI1NiIsInR5cCI6...` 超长字符串。

**原因**

错误对象里的 `request.options.headers.Authorization` 是完整 token。

**规避**

- **任何错误输出只取 `errorCode` / `errorTitle` / `errorMessage`**
- 不要在对话里贴 `JSON.stringify(err)` 全量
- 已经把 token 贴出去了，要去氚云后台重置

```js
const brief = (r) => r.successful ? {ok:true} : {ok:false, code:r.errorCode, msg:r.errorTitle};
```

---

## 8. 角色成员加不进去：组织域不一致

**现象**

```
acl.role.member.unit.invalid
成员集合包含不存在、已停用、类型不正确或与角色组织域不一致的成员
```

页面上：搜人名搜不到、点部门显示「暂无人员」。

**原因**

该人员属于其他组织（外部公司），不在当前登录引擎的组织域内。

**判断方法**

```js
const m = await api.loadRoleMembers({ roleId: 全员角色, pageIndex:0, pageSize:200 });
// 看 m.returnData.members.find(x => x.name === '张三').parentNames
// 如果 parentNames 里没有当前组织的部门 → 加不进去
```

**规避**

不要反复重试（一定失败）。直接判定为阻塞项，向用户说明并给方案：

- 给该人员加本组织部门
- 切到对方组织配置
- 换人
- 暂空

**注意**：人员同时挂「外部组织 + 本组织部门」时是**可以**加的。判断依据是**有没有本组织部门**。

---

## 9. `searchRoleMembers` 有分页，会漏人

**现象**

「所有用户」角色实际 28 人，搜索只返回 20 人，目标人员不在里面。

**原因**

默认 `pageSize` 是 20。

**规避**

```js
await api.searchRoleMembers({ roleId, keyword: '', pageIndex: 0, pageSize: 200 });
await api.loadRoleMembers({ roleId, pageIndex: 0, pageSize: 200 });
```

**要拿全员名单时，用 `loadRoleMembers` 而不是 `searchRoleMembers`**（后者在 `keyword` 为空时行为不稳定）。

---

## 10. `son5oifla2eofdqznud1k` 这类 code 抄错

**现象**

`getRoleAclChildren` 返回的 `returnData` 里少了某个对象，但不报错。

**原因**

手工复制 code 时错了一个字符（`eof` 写成 `eod`），平台静默忽略不存在的 code。

**规避**

- **code 一律从 `cmax.json` 或接口返回里取，不要手打**
- 读回来之后**核对数量**：传了 53 个 code，应该返回 53 条。少了就是有 code 错了。

```js
if (res.returnData.length !== codes.length) {
  // 找出缺失的
  const got = new Set(res.returnData.map(s => s.code));
  const missing = codes.filter(c => !got.has(c));
}
```

---

## 11. `cmax.json` 不含看板和废弃表

**现象**

按 `cmax.json` 的 formCode 配置，结果看板一个都没配上。

**原因**

`cmax.json` 只记录表单（`apps.<key>.forms`），不含仪表盘/看板。

**规避**

从页面首次加载的 `/v1/acl/roles/acls/children` 请求体里取完整 schemaCodes，或把看板 code 单独补上。

---

## 12. Excel 中文在控制台乱码

**现象**

Python 脚本 print 的中文全是 `�����û�`。

**原因**

Windows 控制台默认代码页 936，与 UTF-8 不兼容。

**规避**

- 命令前缀加：`chcp 65001 > $null; [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; `
- **更稳的做法**：Python 脚本里不 print 中文，写到 `.md` / `.json` 文件（`encoding='utf-8'`），再用 read 工具看
- 不要用 `python -c "..."` 传中文

---

## 13. 权限表里的「空白」和「/」含义可能不同

**现象**

同一列里既有空白格又有 `/`，不确定是否都等于「无权限」。

**规避**

**必须问用户**，不要自行统一。常见解读：

- 空白 = 未填 / 待定
- `/` = 明确不给

如果统一按无权限处理，要在报告里写明这个假设。

---

## 14. 角色名与系统角色名对不上

**现象**

权限表叫「总经理」，系统里有 `CEO`、`陈总`、岗位组「总经理」，三个候选。

**规避**

**不要推断。** 用 `question` 让用户选。实测中这类推断错了要全量返工。

同理：「研发人员 → 研发」「仓管员 → 仓库」「生产领料人员 → 生产」这些都是推断，都要确认。

---

## 15. 「所有用户」权限过宽，回收后可能影响业务

**现象**

按客户表把「所有用户」从 62 张表收到 4 张后，发现物料信息、产品分类等基础数据全员不可见了。

**后果**

下单、领料、采购时**选不到物料**，业务开不了单。

**规避**

收回前主动提示用户这个冲突：

> 客户表里「所有人员」这 3 张表是空白，但业务上全员需要看到基础数据。请确认是照表执行还是保留可看。

不要闷头照表执行。

---

## 16. 写完之后才发现没备份

**红线**

**没有备份不得写入。** 备份必须是完整的、可回滚的：

- 所有角色的所有对象的 `hasAcl` / `scopeType` / `actions`
- 落盘到项目目录，文件名带日期

回滚时按备份逐项 `saveRoleAclNodes` 还原即可。

---

## 17. 复核复用中间结果，错误被继承

**现象**

第一次复核通过，第二次复核也通过，但实际上配置是错的。

**原因**

两次复核都用了同一个中间产物（`plan.json`），错误在两处一致地出现。

**规避**

复核必须**从原始输入重新解析**：

```
原始 Excel → 重新解析 → 重新映射 → 重新翻译 → 期望矩阵 → 与线上比对
```

不要 `load(上次的 plan.json)`。

---

## 18. 页面刷新后 `window.h3Daf` 丢失

**现象**

`browser.reload` 之后，之前 hook 的 `window.__bk`、`window.__cap` 全没了。

**规避**

- 备份数据要及时落盘（生成下载文件），不要只放在 `window.__bk` 里
- hook 要在每次 reload 后重新挂
- 长时间任务分阶段做，每阶段结束就落盘

---

## 19. `browser.evaluate` 的参数名是 `script` 不是 `expression`

**错误**

```js
browser.evaluate({ tabID, expression: "..." })   // ❌ Missing key
```

**正确**

```js
browser.evaluate({ tabID, script: "..." })       // ✅
```

同理 `browser.network.get` 的参数是 `id` 不是 `requestID`。

---

## 20. 脚本里的 `setTimeout` 不可用

**现象**

```
ReferenceError: Unknown identifier 'setTimeout'
```

**原因**

`browser.evaluate` 的脚本在受限环境执行，顶层没有 `setTimeout`。

**规避**

用 Promise 包装（页面内环境有）：

```js
await new Promise(r => setTimeout(r, 1000));
```

或改用 `browser.wait({ tabID, text: "..." })` 等待特定文本出现。

---

## 21. 配完按钮后误判数据范围被改

**现象**

校验时发现「数据范围哈希变了」，以为权限被改坏。

**原因**

校验脚本把 `actions` 里**所有** `hasAcl:true` 的 code 都算进了指纹，包括新加的自定义按钮。按钮一变，指纹自然变。

**规避**

指纹只算**标准操作**，按钮单独列：

```js
const std = acts.filter(x => STD.has(x.code)).map(x => x.code).sort().join(',');
const btns = acts.filter(x => !STD.has(x.code)).map(x => x.name);
```

---

## 22. 输出时只给按钮名，用户无法定位

**现象**

清单或对话里写「订单关闭已授权给销售、销售主管」，用户反问：是哪个表单上的订单关闭？

**原因**

**同名按钮会出现在多张表单里。** 实测案例：

| 按钮 | 同时挂在这些表单 |
|---|---|
| 订单关闭 | 销售订单、销售合同 |
| 第三方送检 | 生产工单、研发工单 |

两张表上的同名按钮是**各自独立的配置项**，code 相同但必须分别授权。

**危害**

1. **漏配**：以为配了一个，实际只配了一张表，另一个表单上的按钮点不了
2. **无法核对**：用户拿着清单去系统里找不到对应位置
3. **跨应用混淆**：同一租户有多套结构相同的应用时，连表单名都不够

**规避**

输出必须写成完整定位链：

```
❌ 订单关闭
✅ 【业务应用】/ 销售订单 / 订单关闭
✅ 【业务应用】/ 销售合同 / 订单关闭
```

表格中必须同时有「应用」「表单」「按钮」三列，**同名按钮分行列出，不得合并写成「销售订单 / 销售合同」**。

详见 `SKILL.md` 的「输出定位规范」。

---

## 快速自查表

开始前：

- [ ] **已确认目标应用**（`appCode` 已锁定，排除了副本/「不用」等相似应用）
- [ ] 角色分组已读出并展示给用户
- [ ] 角色名映射已由用户逐条确认（含「名称近似」的推断项）
- [ ] 需要新建的角色已确认（名称 + 分组）

写入前：

- [ ] **已完整备份并落盘**，且角色数/对象数与统计对得上
- [ ] `schemaCodes` 是完整的（含看板，数量对得上）
- [ ] 权限值口径已由用户确认（空白 / 斜杠 / 新增含义 / 导出）
- [ ] 自定义按钮方案已确认
- [ ] 要授按钮的角色，都有对应表单权限
- [ ] 高危配置（全员角色过宽）已提示用户

写入中：

- [ ] 用 API 不用 DOM
- [ ] 每批 ≤ 12 个 code
- [ ] `actions` 基于原文映射，不自造
- [ ] 每批写完立即回读

写入后：

- [ ] 全量回读比对（从原始输入重新解析期望值）
- [ ] 按钮授权单独核对
- [ ] **同名按钮在不同表单上逐张核对**（订单关闭、第三方送检这类）
- [ ] 未配置角色保持空白
- [ ] 系统角色未被误伤
- [ ] 差异清单已输出
- [ ] 第 1 步的三个对账数字与实测吻合

输出前：

- [ ] **按钮一律写成「应用 / 表单 / 按钮」**，没有只给按钮名的地方
- [ ] **表单一律带上应用名**
- [ ] 同名按钮**分行列出**，没有合并成「表A / 表B」
- [ ] 角色带上所属分组
- [ ] 人员带上所属部门/组织
