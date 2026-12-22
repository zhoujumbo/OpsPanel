# agent/AGENTS.md

遵守根 [AGENTS.md](../AGENTS.md)。领域代码另见 [app/AGENTS.md](app/AGENTS.md)。语言只保留 `zh`/`en`，见 [docs/adr/i18n/0001-i18n-zh-en-only.md](../docs/adr/i18n/0001-i18n-zh-en-only.md)。

## 能力边界

Agent 是节点执行面。所有对 Docker、文件系统、数据库引擎、Nginx、防火墙、GPU、libvirt 的操作放这里。

禁止：

- 实现面板登录会话或 CSRF（Core 已做；Master Socket 视为受信通道）
- 注册 `/api/v2/core` 路由
- import Core module

## 依赖规范

- 仅 `github.com/1Panel-dev/1Panel/agent/...`
- 与 Core 的契约是 HTTP 路径、JSON DTO、以及 Core 注入的头；改路径等于改公开 API
- 商业能力走 `utils/xpack`；社区 `community.go` 必须可编译
- 主机命令走现有 `utils/cmd`、`utils/docker`、`utils/nginx` 等，避免在 service 里散落 `exec.Command`

## Master Socket

- 目录 `/etc/1panel` 权限必须 `0700`，socket `0600`，属主为当前 euid（见 `server.prepareMasterSocketDir` / `secureMasterSocket`）
- 不要把 Master 改成对外 TCP，除非同步改 Core 代理与威胁模型（L3）

## 启动

- 新的开机初始化放入对应 `init/*`，并在 `server.Start` 中按依赖顺序调用
- 目录一律经 `global.Dir`，不要在业务里拼另一套根路径
- 防火墙 `firewall.Init` 为 goroutine，失败不得假设已就绪

## 路由与中间件

- 新 `router/ro_*.go` 加入 `commonGroups()`
- 从节点证书逻辑不可在 `IsMaster` 时误开，也不可在非 Master 时关掉
- `/api/v2/internal/**` 仅供 Core 内部调用，并与 Core 的 `isInternalOnlyAgentEndpoint` 保持同步

## 安全

- 文件 API 必须做路径穿越校验（沿用 `utils/files`）
- 网站、数据库、备份涉及的密钥入库前走现有 `utils/encrypt`
- 终端 WebSocket 校验来源与租约头，沿用现有 terminal 能力探测

## 验证

```bash
cd agent && go test ./...
go run ./cmd/server
# 另开 Core 后：curl 需经 Core :9999，不要假设 Agent 有 TCP 端口
```
