# core — 控制面

Go module：`github.com/1Panel-dev/1Panel/core`。二进制：`1panel-core`。入口：`cmd/server/main.go` → Cobra `RootCmd` → `server.Start()`。

领域分层见 [app/README.md](app/README.md)。约束见 [AGENTS.md](AGENTS.md)。

## 职责

- 托管前端静态资源与安全入口。
- 登录、MFA、Passkey、OIDC/SAML/LDAP、会话、CSRF、API Key。
- 面板设置、升级、操作/登录日志、脚本库、面板级备份、MCP 控制面。
- 将非 `/api/v2/core` 的 API 鉴权后反代到本机 Agent 或远程节点。
- 维护 `core.db` 等控制面数据。

不负责：创建网站、拉镜像、改防火墙规则等节点操作（转给 Agent）。

## 目录

```text
core/
├── cmd/server/          main、cobra 子命令、内嵌 yaml、swagger、web embed
├── server/              启动编排：viper→db→migrate→session→router→listen
├── init/                db / migration / router / session / proxy / viper ...
├── router/              /api/v2/core 下的路由组
├── middleware/          会话、CSRF、操作日志、域名绑定、MCP ...
├── app/                 api / dto / model / repo / service / auth / task
├── utils/               加密、终端、升级、xpack 社区桩
├── i18n/                后端文案
├── global/ constant/ buserr/ log/
└── go.mod
```

## 启动

开发：`core/cmd/server/conf/app.yaml` 中 `mode: dev`，默认 `9999`。

```bash
cd core
go run ./cmd/server
```

启动顺序（`server.Start`）：

`re → viper → log → db → migration → i18n → validator → geo → cron → session → hook → proxy.Init → router → listen`

监听模式由设置项 `SSL` 决定：`Disable` HTTP、`Enable` HTTPS、`Mux` 同端口分流。

生产参数来自 `/usr/local/bin/1pctl`。子命令：`version`、`user-info`、`reset`、`restore`、`update`、`listen-ip`、`app`。

## 数据

`core/init/db` 打开：

- `{InstallDir}/1panel/db/core.db` → `global.DB`
- `task.db` → `global.TaskDB`
- `agent.db` → `global.AgentDB`（协同读取）
- `alert.db` → `global.AlertDB`

## 路由分流

`middleware.ShouldProxyToAgent`：

- 非 `/api/v2`：不代理
- `/api/v2/core/**` 且非 `/api/v2/core/xpack`：Core 自己处理
- 其余 `/api/v2/**`：代理到 Agent

本机 Agent：`httputil.ReverseProxy` dial `unix:///etc/1panel/agent.sock`。  
远程节点：`xpack.MultiNodeProvider.Proxy`（社区版仅 local）。

Core 自有路由组：`Base`（auth）、`Backup`、`Log`、`Setting`、`Command`、`Group`、`Script`、`RuntimeDiagnostics`、`PanelMCP`。

## 依赖

Gin、GORM SQLite、Cobra、Viper、Gorilla WebSocket、OIDC/SAML/LDAP/WebAuthn、robfig/cron。详见 `go.mod`。

编译：`CGO_ENABLED=0 go build -o 1panel-core ./cmd/server`（需先构建前端，否则 embed 的 web 资源可能为空或旧）。

## 对其它模块

| 模块 | 关系 |
|------|------|
| `frontend` | 开发时被 Vite 代理；生产被 embed |
| `agent` | 仅 HTTP/Unix 代理，无 Go 依赖 |
| `1pctl` | 生产配置与运维入口 |
