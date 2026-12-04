# 列表列顺序调整

> 本文件由原配置手册按「页面 → 操作」拆分，入口与界面名称保留原文。


### 5.1 列表设计：列顺序调整（接口，比拖拽稳）

- 入口 URL：`/nx/designer/view/{appId}/{schemaCode}`，右上 `保存`。
- `GET /v1/view/designer/load?schemaCode={schemaCode}` → `returnData[0]` 是视图对象；**列顺序就是 `list.columns` 数组顺序**，元素含 `propertyName / displayName / visible / width / fixed`。
- 调整数组顺序后 `POST /v1/view/designer/save`，body `{ "schemaCode": "...", "viewSettings": [ 视图对象 ] }`，返回 `successful:true`。
- 提交前先备份整个视图对象；**在「显示字段」里点删除会真正移除列**，重排时如需保留要手动补回：
  `{ childColumns:null, isChild:false, propertyName:"BatchNumber", displayName:null, visible:true, width:0, fixed:false }`。
- 无改动时点「保存」**不会发请求**（前端判空），不要靠"无改动保存"抓包；要抓格式就先做一个可逆改动（删一列/加一列）。
- 验证（A 级）：刷新列表设计读 `.tg-header-name` 的 x 顺序；或再 GET `view/designer/load` 核对 `list.columns`。
