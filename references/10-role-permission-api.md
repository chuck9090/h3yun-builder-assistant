# 氚云权限 API 参考

所有调用都在**已登录的权限管理页**里执行，通过 `browser.evaluate` 注入。

```js
const api = window.h3Daf.Api.Permission;   // ⚠️ 不是 window.h3Daf.Api 直接下
```

## 目录

- [前置检查](#前置检查)
- [确认目标应用（第一步）](#确认目标应用第一步)
- [角色分组与角色](#角色分组与角色)
- [应用与表单](#应用与表单)
- [权限读写](#权限读写)
- [角色成员](#角色成员)
- [返回结构约定](#返回结构约定)
- [常用脚本](#常用脚本)

---

## 前置检查

进入 `https://www.h3yun.com/nx/role-management` 后，先确认上下文存在：

```js
(() => {
  const api = window.h3Daf && window.h3Daf.Api && window.h3Daf.Api.Permission;
  return {
    hasApi: !!api,
    methods: api ? Object.keys(api) : null,
    url: location.href
  };
})()
```

若 `hasApi: false`，说明页面还没渲染到角色权限区。先点击左侧任一角色（例如点「系统管理员」），再试。

可用方法（22 个）：

```
appendRoleMembers            copyRole                 createRole
createRoleGroup              deleteRole               deleteRoleGroup
deleteSubAdministrators      getCurrentSubAdministrator
getRoleAclChildren           getRoleAclNode           getRoleAppSchemas
getRoleApps                  getRoleGroups            getRolePostDepartments
getRoles                     getSystemRoles           loadRoleMembers
loadSubAdministrators        removeRoleMembers        saveRoleAclNodes
saveSubAdministrators        searchRoleMembers        sortRoleGroups
sortRoles                    synchronizeRoles         updateRole
updateRoleGroup              updateRolePostDepartments
```

---

## 确认目标应用（第一步）

**客户权限表通常只写表单名，不写应用名，更不会有 appCode。必须先确认应用。**

### 列出全部应用

```js
await api.getRoleApps({ roleId: "<任一有权限的角色>" });
// returnData: [{ appCode, appName, ... }]
```

或从页面左侧「应用列表」读（`.permission-sidebar__item`）。

### 常见陷阱

同一个租户下经常存在多个名字极像的应用：

| 应用名 | 判断 |
|---|---|
| 【业务应用】 | ✅ 目标 |
| （不用）【业务应用】 | ⚠️ 带「不用」前缀，是废弃的 |
| **副本_【业务应用】** | ⚠️ **名字几乎一样，极易配错** |
| 【业务应用_其他行业版】 | ⚠️ 同系列不同应用 |
| 【另一个业务应用】 | 完全不同的业务 |

**必须把全部应用列给用户，并用 `question` 让他明确选一个。** 确认后锁定 `appCode`，全程不再更换。

### 辅助判断

若客户权限表里的表单名只有某个应用才有，可以用此给建议：

```js
// 对比权限表表单名 & 各应用的表单列表
const schemas = await api.getRoleAppSchemas({ roleId, appCode });
```

但**仍必须用户确认**，不能自己决定。

---

## 角色分组与角色

### 读分组

```js
await api.getRoleGroups();
// returnData: [{
//   code, groupId, entryId, name, sortKey,
//   isDefault, isExternal, isFromEntry
// }]
```

常见分组：
- `isDefault: true` → 「默认分组」，自定义角色都放这里
- `isFromEntry: true` → 来自表单的分组（职务、岗位、智能合同）
- 系统角色（系统管理员/子管理员/所有用户）固定挂在默认分组

### 读系统角色

```js
await api.getSystemRoles();
// returnData: [{
//   roleId, name, displayName, code, groupId, type: 8,
//   isSystemRole: true, canManage
// }]
```

三个内置角色：

| name | code | 说明 |
|---|---|---|
| 系统管理员 | `Administrators` | 全部功能权限 |
| 子管理员 | （UUID） | 可指定应用范围 |
| 所有用户 | `Users` | **全员生效，高危** |

### 读分组下角色

```js
await api.getRoles({ groupId: "<分组ID>" });
// returnData: [{ roleId, name, displayName, ... }]
```

### 建角色

```js
await api.createRole({ name: "总经理", groupId: "<分组ID>" });
```

> 建完**必须**回读 `getRoles({groupId})` 拿 roleId，不要假设返回值里有。

### 改 / 删

```js
await api.updateRole({ roleId, name: "新名字" });
await api.deleteRole({ roleId });          // ⚠️ 危险，默认不用
await api.createRoleGroup({ name: "新分组" });
```

---

## 应用与表单

### 读角色可访问的应用

```js
await api.getRoleApps({ roleId });
```

### 读角色在应用下**已授权**的表单 code

```js
await api.getRoleAppSchemas({ roleId, appCode });
// returnData: ["<schemaCode>", ...]
```

> ⚠️ 只返回**已授权**的。要拿「全部表单」不能靠这个。

### 获取全部 schemaCodes（关键）

配置前必须拿到应用的**全部对象 code**，否则会漏表。三种方式，按优先级：

**方式 1：从 cmax.json（最稳，推荐）**

项目里有 `氚云代码/cmax.json` 时：

```python
import json, io
cmax = json.load(io.open(r"...\氚云代码\cmax.json", encoding="utf-8"))
app = cmax["apps"]["a9dd9af"]
appCode = app["appCode"]
codes = [v["formCode"] for v in app["forms"].values()]
```

> ⚠️ `cmax.json` **只含表单**，不含看板/仪表盘。看板 code 要从方式 2 补。

**方式 2：拦截页面首次加载的请求体（最全）**

页面打开时会 POST `/v1/acl/roles/acls/children`，请求体里带全部 schemaCodes：

```js
(async () => {
  const reqs = await new Promise(resolve => {
    // 先挂 hook
    const of = window.fetch;
    window.fetch = function (u, o) {
      const url = typeof u === "string" ? u : (u && u.url);
      if (url && url.includes("/acl/roles/acls/children") && o && o.body) {
        try { resolve(JSON.parse(o.body).schemaCodes); } catch (e) {}
      }
      return of.apply(this, arguments);
    };
  });
  return reqs;
})()
```

配合 `browser.network.list({ urlContains: "acls/children" })` + `browser.network.get({ includeBody: true })` 也可以直接读请求体，不用 hook。

**方式 3：从页面 DOM 逐行读表单名**

虚拟滚动只能读可见行，**不推荐**，仅作兜底。

---

## 权限读写

### 批量读权限

```js
await api.getRoleAclChildren({
  roleId,
  appCode,
  schemaCodes: [ /* 10~12 个一批 */ ]
});
```

返回：

```js
{
  returnData: [{
    code: "<schemaCode>",
    name: "某表单",
    type: 210,
    hasAcl: true,
    roleAclNode: {
      actions: [
        { code: "Create", name: "新增", hasAcl: true,  type: 0, roleAclNode: null },
        { code: "Edit",   name: "编辑", hasAcl: false, type: 0, roleAclNode: null },
        // ... 可能还有自定义按钮
        { code: "btnf1aee...", name: "订单关闭", hasAcl: false, type: 0, roleAclNode: null }
      ],
      actionsAllChecked: false,
      scopeType: 0,
      customExpression: null,
      viewPageScopeType: 0,
      viewPageIds: null,
      creatorOnlyActionCodes: null
    }
  }]
}
```

> ⚠️ **一批不要超过 12 个 code**。20 个以上回读体积会超过 browser 工具 512000 字符上限而报错。

### 单表读权限

```js
await api.getRoleAclNode({ roleId, code: "<schemaCode>", appCode });
// returnData: <roleAclNode 对象>
```

参数名是 **`code`**，不是 `schemaCode` / `schemaId`（传错会报 `acl.role.acl.param.invalid`）。

### 批量写权限

```js
await api.saveRoleAclNodes({
  aclNodes: [{
    roleId,
    code,
    hasAcl: true,
    aclNode: {
      actions: [ /* 完整列表，见下方构造规则 */ ],
      actionsAllChecked: false,
      scopeType: 2,
      customExpression: null,
      viewPageScopeType: 0,
      viewPageIds: [],
      creatorOnlyActionCodes: []
    }
  }]
});
// → { returnData: true, successful: true }
```

**`actions` 构造规则（必须遵守）**

```js
const cur = await api.getRoleAclChildren({ roleId, appCode, schemaCodes: [code] });
const s = cur.returnData.find(x => x.code === code);
const target = new Set(["Create"]);                  // 本表要开的操作
const STD = new Set([
  "Remove_Form","Remove_List","Print_Form","Print_List","Save","Submit",
  "Copy","Create","Import","Export","PrintQrCode","Edit","Remove","Print"
]);

const actions = s.roleAclNode.actions.map(a => ({
  code: a.code,
  name: a.name,
  type: a.type,
  roleAclNode: null,
  hasAcl: STD.has(a.code) ? target.has(a.code) : false   // 自定义按钮单独决定
}));
```

> ❌ **绝对不要自己拼 actions 数组**。必须基于原文映射，否则会丢掉该表单上的自定义按钮，且平台不会报错。

### 清空某表权限

```js
const actions = (s.roleAclNode.actions || []).map(a => ({
  code: a.code, name: a.name, type: a.type, roleAclNode: null, hasAcl: false
}));

await api.saveRoleAclNodes({
  aclNodes: [{
    roleId, code, hasAcl: false,
    aclNode: {
      actions,
      actionsAllChecked: false,
      scopeType: -1,                 // -1 = 无权限
      customExpression: null,
      viewPageScopeType: 0,
      viewPageIds: [],
      creatorOnlyActionCodes: []
    }
  }]
});
```

---

## 角色成员

### 读成员

```js
await api.loadRoleMembers({ roleId, pageIndex: 0, pageSize: 200 });
// returnData: {
//   total: 28,
//   members: [{
//     objectId, name, mobile, state, parentId, parentName, parentNames,
//     type: 4, entryType: "DingTalk", isAdmin, profilePhotoUrl
//   }]
// }
```

> `pageSize` 要给足（200），默认分页会漏人。

### 搜成员

```js
await api.searchRoleMembers({ roleId, keyword: "张三", pageIndex: 0, pageSize: 50 });
```

> ⚠️ 这个搜索**只搜得到同组织域内的人**。外组织人员搜不到，返回空数组。

### 加成员

```js
await api.appendRoleMembers({ roleId, memberIds: ["<objectId>"] });
// 成功 → { returnData: true, successful: true }
// 失败 → { errorCode: "acl.role.member.unit.invalid", errorTitle: "..." }
```

> ⚠️ **返回失败不抛异常**，必须检查 `successful`。

### 移除成员

```js
await api.removeRoleMembers({ roleId, memberIds: ["<objectId>"] });
```

### 部门维度

氚云也支持把**部门**配进角色。相关方法：

```js
await api.getRolePostDepartments({ roleId });
await api.updateRolePostDepartments({ roleId, ... });
```

---

## 返回结构约定

所有接口返回**两种形态之一**，都不抛异常：

```js
// 成功
{ returnData: <payload>, successful: true }

// 失败
{
  errorCode: "acl.role.member.unit.invalid",
  errorMessage: "成员集合包含不存在、已停用、类型不正确或与角色组织域不一致的成员",
  errorTitle: "...",
  errorType: "BIZ",          // BIZ = 业务错误, SYS = 系统错误
  errorUrl: "...",
  request:    { ... }        // ⚠️ 内含 Authorization Bearer token，不要打印到对话
}
```

**统一处理模板：**

```js
const call = async (fn) => {
  const r = await fn();
  if (r && r.successful) return { ok: true, data: r.returnData };
  return { ok: false, code: r && r.errorCode, msg: r && (r.errorTitle || r.errorMessage) };
};
```

> 🔒 `r.request.options.headers.Authorization` 里是完整 JWT。**任何输出都要先剥掉**，只保留 `errorCode` / `errorTitle`。

---

## 常用脚本

### 备份某个应用下全部角色权限

```js
(async () => {
  const api = window.h3Daf.Api.Permission;
  const APP = "<appCode>";   // 第 3 步已确认并锁定
  const CODES = [ /* 全部 schemaCodes */ ];
  const ROLES = [ /* [{name, roleId}] */ ];

  const bk = { exportedAt: new Date().toISOString(), appCode: APP, roles: {} };

  for (const r of ROLES) {
    const m = {};
    for (let i = 0; i < CODES.length; i += 10) {
      const batch = CODES.slice(i, i + 10);
      const res = await api.getRoleAclChildren({ roleId: r.roleId, appCode: APP, schemaCodes: batch });
      for (const s of (res.returnData || [])) {
        const a = s.roleAclNode || {};
        m[s.code] = {
          name: s.name, type: s.type, hasAcl: s.hasAcl,
          scopeType: a.scopeType,
          viewPageScopeType: a.viewPageScopeType,
          actions: (a.actions || []).filter(x => x.hasAcl).map(x => x.code),
          creatorOnly: a.creatorOnlyActionCodes || []
        };
      }
    }
    bk.roles[r.name] = { roleId: r.roleId, schemas: m };
  }
  window.__bk = bk;
  return "ok:" + Object.keys(bk.roles).length;
})()
```

落盘（生成下载文件，再用 `browser.files.get` 取回本地）：

```js
(() => {
  const payload = JSON.stringify(window.__bk, null, 1);
  const blob = new Blob([payload], { type: "application/json" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = "h3yun-acl-backup.json";
  document.body.appendChild(a); a.click(); a.remove();
  return "downloaded";
})()
```

然后 `browser.files.list({ tabID })` → `browser.files.get({ tabID, fileID })` 拿到本地路径，再用 PowerShell 复制到项目目录。

### 角色权限哈希指纹（复核用）

```js
(async () => {
  const api = window.h3Daf.Api.Permission;
  const STD = new Set([
    "Create","Edit","Remove_Form","Remove_List","Import","Export",
    "Copy","Submit","Save","Print_Form","Print_List","PrintQrCode","Remove","Print"
  ]);

  const out = [];
  for (const r of ROLES) {
    const rows = [], btns = [];
    for (let i = 0; i < CODES.length; i += 10) {
      const res = await api.getRoleAclChildren({
        roleId: r.roleId, appCode: APP, schemaCodes: CODES.slice(i, i + 10)
      });
      for (const s of (res.returnData || [])) {
        if (!s.hasAcl) continue;
        const a = s.roleAclNode || {};
        const acts = (a.actions || []).filter(x => x.hasAcl);
        const std = acts.filter(x => STD.has(x.code)).map(x => x.code).sort().join(",");
        rows.push(s.code + "|" + a.scopeType + "|" + std);
        acts.filter(x => !STD.has(x.code)).forEach(x => btns.push(s.name + "/" + x.name));
      }
    }
    rows.sort();
    const str = rows.join("\n");
    let h = 5381;
    for (let i = 0; i < str.length; i++) h = (Math.imul(h, 33) ^ str.charCodeAt(i)) >>> 0;
    out.push({ role: r.name, n: rows.length, hash: ("0000000" + h.toString(16)).slice(-8), btns: btns.sort() });
  }
  return out;
})()
```

> 指纹相同 = 授权表集合 + 数据范围 + 标准操作**完全一致**。
> 按钮单独列，避免按钮授权污染数据范围指纹。

### 拦截保存接口（诊断用）

如果一定要走页面点击，用这个确认到底有没有发请求：

```js
(() => {
  window.__cap = [];
  const of = window.fetch;
  window.fetch = function (u, o) {
    const url = typeof u === "string" ? u : (u && u.url);
    if (url && !/\.js|\.css|\.png|\.svg/.test(url)) {
      window.__cap.push({ url, method: (o && o.method) || "GET", body: o && o.body });
    }
    return of.apply(this, arguments);
  };
  return "hooked";
})()
```

点保存后 `JSON.stringify(window.__cap)` 查看。为空 = 页面没发请求（见 `12-role-permission-pitfalls.md`）。

---

## 底层 REST 等价（API 不可用时兜底）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/v1/acl/rolegroups` | 分组 |
| GET | `/v1/acl/systemroles` | 系统角色 |
| GET | `/v1/acl/roles?groupId=` | 分组下角色 |
| POST | `/v1/acl/roles` | 建角色 |
| POST | `/v1/acl/roles/update` | 改角色 |
| GET | `/v1/acl/roles/apps?roleId=` | 角色的应用 |
| GET | `/v1/acl/roles/apps/schemas?roleId=&appCode=` | 已授权表单 |
| POST | `/v1/acl/roles/acls/children` | 批量读权限 |
| GET | `/v1/acl/roles/acls/node?roleId=&code=&appCode=` | 单表读权限 |
| POST | `/v1/acl/roles/acls/nodes` | 批量写权限 |
| GET | `/v1/acl/roles/members?roleId=&pageIndex=&pageSize=` | 成员 |
| GET | `/v1/acl/roles/members/search?roleId=&keyword=` | 搜成员 |
| POST | `/v1/acl/roles/members/append` | 加成员 |
| POST | `/v1/acl/roles/members/remove` | 移除成员 |

请求需带 `authorization` 和 `enginecode` 头，页内 `fetch` 会自动带上 cookie，但**建议优先用 `window.h3Daf.Api`**，它会处理好鉴权与包装。
