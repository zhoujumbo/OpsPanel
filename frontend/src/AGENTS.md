# frontend/src/AGENTS.md

遵守 [frontend/AGENTS.md](../AGENTS.md) 与根 [AGENTS.md](../../AGENTS.md)。

## 依赖方向

```text
views / layout  →  api/modules  →  api/index  →  backend
                 →  store
                 →  components / composables / utils
routers         →  views（懒加载）+ extensions/routes
extensions      →  glob xpack|enterprise（可空）
```

禁止：

- `api/modules` 引用 `views`
- `utils` 引用具体页面
- 页面内直接 `axios.create` 或写死后端 host
- 静态 import `@/xpack`、`@/enterprise`

## 模块职责

| 目录 | 可以 | 不可以 |
|------|------|--------|
| `views` | 组装 UI、调 modules、读 store | 拼原始 URL 绕过 modules；写通用 Axios 逻辑 |
| `api/modules` | 声明路径、超时、节点 query | 操作 DOM、弹业务表单 |
| `api/interface` | TS 类型，与后端 DTO 对齐 | 放运行时代码 |
| `routers/modules` | path、懒加载、permission、sort | 请求 API |
| `store` | 跨页状态 | 承载单页表单草稿（除非多页共享） |
| `lang` | 文案 | 业务分支 |
| `extensions` | 可选能力探测 | 假设 xpack 一定存在 |

## 实现规则

- 列表页复用现有 Table / LayoutContent，不新造一套分页协议。
- 长任务接口使用 `TimeoutEnum` 中已有超时，不要随手改全局 `TIMEOUT`。
- 密码类字段按现有模块惯例 Base64 或加密后再传（参考 website 创建）。
- 菜单标题用 i18n key（如 `menu.website`）。
- 新增文案同时改 `lang/modules/zh.ts` 与 `en.ts`，不要新增其他语言模块。
- 需要节点切换的 Agent API，沿用 `operateNode` query 或依赖拦截器 `CurrentNode`。

## 验证

类型：`npm run type-check`。  
路由：未登录应进 login/entrance；无 permission 应被 `hasRouteAccess` 拦住。
