# frontend/src — 控制台源码

## 分层

```text
views/          页面（按业务域分目录）
layout/         壳、菜单、顶栏
routers/        路由表；modules/*.ts 被 glob 自动收集
api/            Axios 实例、interface 类型、modules 请求函数
store/          Pinia：global / menu / tabs / terminal / process
lang/           vue-i18n，按语言懒加载
components/     全局业务组件（表格、抽屉、对话框等）
composables/    组合式函数
extensions/     xpack / enterprise 可选加载
utils/          请求辅助、节点、权限、缓存
styles/         全局 SCSS / Tailwind
directives/     自定义指令
```

## 请求路径

`views` → `@/api/modules/<domain>` → `@/api/index.ts` → `/api/v2/...`

- Core API 以 `/core/` 开头，例如 `/core/auth/login`、`/core/settings/search`。
- Agent API 无 `/core`，例如 `/websites/search`、`/containers/search`。
- 拦截器写入 `CurrentNode`、`Accept-Language`、CSRF。

## 路由与菜单

`routers/router.ts` 用 `import.meta.glob('./modules/*.ts')` 收集模块路由，按 `sort` 排序。  
`hidden: true` 的子路由不进菜单。`meta.permission` 供 RBAC 使用。

现有模块：`ai`、`app-store`、`container`、`cronjob`、`database`、`host`、`log`、`setting`、`terminal`、`toolbox`、`vm`、`website`、`error`。

## 页面域

| views 目录 | 对应能力 | 主要 API 前缀 |
|------------|----------|----------------|
| `home` | 概览 | `/dashboard` |
| `host` | 文件、防火墙、SSH、进程、监控 | `/files`、`/hosts`、`/process` |
| `container` | 容器、镜像、仓库、编排、Daemon | `/containers` |
| `website` | 站点、SSL、DNS、模板、OpenResty | `/websites`、`/openresty` |
| `database` | MySQL / PG / Redis / Mongo | `/databases` |
| `app-store` | 应用商店与已安装应用 | `/apps` |
| `ai` | 模型、GPU、MCP、智能体 | `/ai`（含 `/ai/agents`） |
| `terminal` | 主机/容器终端 | `/hosts/terminal` |
| `cronjob` | 计划任务 | `/cronjobs` |
| `toolbox` | 设备、Fail2ban、FTP、Clam 等 | `/toolbox` |
| `log` | 操作/登录日志、系统日志、任务 | `/core/logs`、`/logs` |
| `setting` | 面板设置 | `/core/settings` |
| `vm` | 虚拟机 | `/vms` |
| `login` / `share` | 登录、文件分享 | `/core/auth`、`/files/share` |

## 状态

`GlobalStore` 持有登录态、语言、当前节点、菜单、主题、许可证标志。终端会话有独立 store，登出时关闭。

## 新增页面最小集

1. `views/<domain>/...`
2. `api/interface/<domain>.ts` + `api/modules/<domain>.ts`
3. `routers/modules/<domain>.ts`
4. `lang/modules/zh.ts` 与 `en.ts` 同步维护文案；语言约定见 `docs/adr/i18n/0001-i18n-zh-en-only.md`
