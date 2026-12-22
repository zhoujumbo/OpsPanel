# core/AGENTS.md

遵守根 [AGENTS.md](../AGENTS.md)。领域代码另见 [app/AGENTS.md](app/AGENTS.md)。语言只保留 `zh`/`en`，见 [docs/adr/i18n/0001-i18n-zh-en-only.md](../docs/adr/i18n/0001-i18n-zh-en-only.md)。

## 能力边界

Core 只做控制面：认证授权、面板配置、静态资源、审计、把已认证请求转到 Agent。

禁止在 Core 实现：

- 网站 / 容器 / 数据库实例 / 主机文件的业务写操作
- 对 Docker Engine、Nginx、firewalld 的直接编排（已有的 hook 初始化除外）

## 依赖规范

- Go import 仅限 `github.com/1Panel-dev/1Panel/core/...` 与第三方库。
- 禁止 `import "github.com/1Panel-dev/1Panel/agent/..."`。
- 与 Agent 的唯一运行时耦合：`init/proxy` 的 Socket、以及代理中间件注入的头（如 `X-Panel-User`、`CurrentNode`）。
- 商业能力走 `utils/xpack` 接口；社区实现必须保持 `//go:build !xpack && !enterprise` 可编译。

## 启动与配置

- 不要打乱 `server.Start` 的 init 顺序；新初始化挂到现有 `init/*` 包。
- 开发依赖 `mode: dev`；不要把生产路径写死进业务逻辑（用 `global.CONF` / settings）。
- `proxy.Init` 必须在对外服务前执行，否则本机 Agent 代理为空。

## 安全

- 新的 `/api/v2/core` 路由默认加 `middleware.SessionAuth()`，匿名接口显式列入白名单。
- 改 CSRF、Session、API Key、安全入口、IP/域名绑定属于 L3，先写规格。
- 内部同步接口用 `LocalReqCheck` 或等价限制，禁止对公网匿名开放。
- 代理前清除并按策略重写 MCP / 终端 / VM 相关转发头，沿用 `init/router/proxy.go` 现有模式。

## 路由

- 新路由文件 `router/ro_<name>.go`，实现 `InitRouter`，并加入 `router/common.go` 的 `commonGroups()`。
- `entry.go` 的 build tag 不要删；xpack 入口靠替换该文件扩展。

## 验证

```bash
cd core && go test ./...
go run ./cmd/server    # 需 Agent 已监听 socket 才能测业务 API
```

改 embed 静态资源后需重新 `frontend npm run build:pro`。
