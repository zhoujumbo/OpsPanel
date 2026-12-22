# agent — 节点面

Go module：`github.com/1Panel-dev/1Panel/agent`。二进制：`1panel-agent`。入口：`cmd/server/main.go` → `server.Start()`。

领域分层见 [app/README.md](app/README.md)。约束见 [AGENTS.md](AGENTS.md)。

## 职责

在节点上执行运维：仪表盘与监控、主机与文件、容器、网站与 SSL、数据库、应用商店、运行时、计划任务、备份、防火墙、终端、AI（Ollama / GPU / MCP / Agents）、告警、虚拟机等。

Master 模式只监听 Unix Socket `/etc/1panel/agent.sock`。非 Master（集群从节点）监听 `0.0.0.0:<NodePort>`，TLS + 校验客户端证书。

社区版 `LoadNodeInfo` 固定 `Scope=master`、`global.IsMaster=true`。

## 目录

```text
agent/
├── cmd/server/          main、内嵌 yaml、nginx 模板、MCP 默认 compose
├── server/              启动；master socket 权限 0700/0600
├── init/                viper / dir / db / migration / cache / firewall / kvm ...
├── router/              /api/v2 业务路由
├── middleware/          从节点证书、操作日志元数据、MCP
├── app/                 api / dto / service / repo / model / provider / task
├── cron/                监控、备份、SSL、应用同步
├── utils/               docker / nginx / firewall / db client / ssl / vm ...
├── i18n/ global/ constant/ buserr/
└── go.mod
```

## 启动

```bash
cd agent
go run ./cmd/server
```

`server.Start` 顺序：

`re → viper → dir → log → db → migration → i18n → cache → app → lang → validator → cron → hook → firewall → kvm → router → Serve`

`init/dir` 创建 `/opt/1panel` 下数据、日志、应用、运行时、MCP、防火墙等目录。

开发配置：`cmd/server/conf/app.yaml`（`mode: dev`）。安装目录还可由 `1pctl` 的 `BASE_DIR` 决定。

## 数据

- `agent.db` 业务主库
- `task.db` 任务
- `monitor.db` / `gpu_monitor.db` 监控
- `alert.db` 告警
- 若存在 `core.db` 则打开 `global.CoreDB`

缓存：Badger（`init/cache`）。

## HTTP

前缀 `/api/v2`，无 `/core`。健康检查：`GET /api/v2/health/check`。

路由组见 `router/common.go`：VM、Dashboard、Host、Container、Log、File、Toolbox、Cronjob、Backup、Setting、App、Website*、Database、Nginx、Runtime、Process、AI、Group、Alert 等。

从节点在 PrivateGroup 上启用 `middleware.Certificate()`。

## 构建注意

Makefile 编译 Agent 前执行 `utils/vm/helper/prepare.sh`，下载 `1panel-kvm-{amd64,arm64}`。无虚拟机需求时仍可能被 Makefile 触发；纯 `go build` 可不跑，但 VM 功能会缺 helper。

`go.mod` 将 `lego/v5` replace 到 `github.com/1Panel-dev/lego/v5`。

## 对其它模块

| 模块 | 关系 |
|------|------|
| `core` | 被 Core 反代；无 Go import |
| `frontend` | 不直连 |
| 主机 | Docker、OpenResty/Nginx、数据库容器、systemd、防火墙后端 |
