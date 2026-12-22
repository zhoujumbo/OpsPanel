# OpsPanel 2.6.1

OpsPanel 是基于 [1Panel](https://github.com/1Panel-dev/1Panel) v2 架构的 Linux 服务器运维管理面板。本仓库是二次开发基线：Web UI、控制面 Core、节点面 Agent 三进程协作，覆盖主机、容器、网站、数据库、应用商店、备份、终端与 AI 运维。

源码、二进制名、Go module 与运行目录仍沿用 1Panel 命名（`1panel-core`、`1panel-agent`、`/opt/1panel`）。许可证为 [GPL-3.0](LICENSE)。

快速熟悉架构与模块逻辑，见 [docs/architecture.md](docs/architecture.md)。二次开发硬约束见 [AGENTS.md](AGENTS.md)。

## 仓库结构

```text
OpsPanel-2.6.1/
├── frontend/          Vue 3 + Vite 控制台，构建产物嵌入 Core
├── core/              控制面：静态资源、认证、RBAC、设置、把业务 API 反代到 Agent
├── agent/             节点面：Docker / 网站 / 数据库 / 文件 / AI / 监控等实际运维能力
├── docs/              架构说明、ADR、中英文文案指南、历史 README
├── scripts/           运维诊断脚本
├── deploy/            本地源码打包、离线/在线安装与升级脚本、官方部署资料
├── Makefile           前端构建 + 交叉编译 Core/Agent + 打包
├── CONTRIBUTING.md
├── SECURITY.md
└── LICENSE
```

| 目录 | 职责 | 模块文档 |
|------|------|----------|
| `frontend/` | 浏览器控制台，只通过 `/api/v2` 访问后端 | [frontend/README.md](frontend/README.md) |
| `core/` | HTTP 入口、会话/API Key、面板级配置、Agent 代理 | [core/README.md](core/README.md) |
| `agent/` | 本机（及集群从节点）运维执行 | [agent/README.md](agent/README.md) |
| `core/app/` | Core 领域分层 | [core/app/README.md](core/app/README.md) |
| `agent/app/` | Agent 领域分层 | [agent/app/README.md](agent/app/README.md) |
| `frontend/src/` | 前端源码分层 | [frontend/src/README.md](frontend/src/README.md) |
| `scripts/` | 安装后诊断 | [scripts/README.md](scripts/README.md) |
| `deploy/` | 本地源码打包与离线/在线部署 | [deploy/README.md](deploy/README.md) |

`.gitignore` 排除了商业版覆盖目录：`core/xpack`、`core/enterprise`、`agent/xpack`、`agent/enterprise`、`frontend/src/xpack`、`frontend/src/enterprise`。社区版通过 `//go:build !xpack && !enterprise` 与 `import.meta.glob` 走空实现或本地扩展点。

## 架构原理

三进程、一入口：

1. 浏览器只连 **Core**（开发默认 `http://localhost:9999`，前端 Vite 为 `4004` 并把 `/api/v2` 反代到 Core）。
2. Core 自己处理 `/api/v2/core/**`（登录、设置、备份账号、API Key、升级、MCP 控制面等）。
3. 其余 `/api/v2/**` 由 Core 鉴权后，经 Unix Socket `/etc/1panel/agent.sock` 反代到本机 **Agent**；`CurrentNode` / `operateNode` 指向远程节点时走多节点代理（社区版仅 `local`）。
4. Agent 在 master 上只听 Unix Socket，不对外暴露端口；从节点（商业版）听 TLS + 客户端证书。
5. 前端生产构建输出到 `core/cmd/server/web/`，由 Core `embed` 进二进制。

```mermaid
flowchart LR
  Browser["Browser / CLI / API Key"] --> Core["1panel-core :9999"]
  Core -->|"/api/v2/core/**"| CoreAPI["Core API"]
  Core -->|"other /api/v2/**"| Sock["/etc/1panel/agent.sock"]
  Sock --> Agent["1panel-agent"]
  Agent --> Host["Docker / Nginx / DB / FS / AI"]
  Core --> CoreDB[("core.db task.db")]
  Agent --> AgentDB[("agent.db monitor.db ...")]
```

后端统一分层（Core 与 Agent 各自独立 Go module，禁止互相 import）：

```text
router  →  app/api/v2  →  app/service  →  app/repo  →  app/model
                ↓
              app/dto
utils / middleware / init 为横切能力
```

HTTP 约定：业务响应体 `{ code, message, data }`，成功 `code=200`。多数写操作用 POST。分页请求带 `page` / `pageSize`，结果为 `{ total, items }`。

更细的时序、数据目录、功能模块表见 [docs/architecture.md](docs/architecture.md)。

## 技术栈与依赖

| 组件 | 版本 / 关键依赖 |
|------|-----------------|
| Go | `go.mod` 声明 **1.27.3**；Core / Agent 各一份 module |
| Node | 建议 **20+**；Vite 8、Vue 3.5、TypeScript 6、Pinia 3、Element Plus |
| HTTP | Gin |
| ORM | GORM + SQLite（`glebarez/sqlite`，无 CGO） |
| 迁移 | `go-gormigrate/gormigrate/v2`，只追加、不改历史 ID |
| 配置 | Viper + 内嵌 `conf/app.yaml`；生产从 `1pctl` 读安装参数 |
| 前端代理 | Vite `server.proxy['/api/v2'] → http://localhost:9999` |

Core 额外：OIDC / SAML / LDAP / WebAuthn、会话、Swagger。  
Agent 额外：Docker SDK、Compose、lego ACME、MySQL/PostgreSQL/Redis 客户端、Nginx 解析、对象存储 SDK、终端 PTY。

完整依赖以各目录 `go.mod`、`frontend/package.json` 为准。

## 环境要求

- **运行**：Linux（Agent 依赖 Unix Socket、Docker、主机防火墙与包管理）。完整联调建议在 Linux 或 WSL2 上进行。
- **编译后端**：`CGO_ENABLED=0`，可在 Linux / macOS 上交叉编译 `GOOS=linux`。
- **仅改前端**：任意系统，Vite 把 API 转到已启动的 Core。
- 需要：`go`、`make`、`npm`、（Agent VM 能力）`curl`；生产还需 Docker Engine。

## 本地开发启动

开发配置内嵌在：

- Core：`core/cmd/server/conf/app.yaml`（`mode: dev`，端口 `9999`，安装目录 `/opt`，默认账号 `admin` / `admin123`）
- Agent：`agent/cmd/server/conf/app.yaml`（`mode: dev`，安装目录 `/opt`）

若存在 `/opt/1panel/conf/app.yaml` 且 `mode=dev`，Viper 改读该文件。否则生产环境从 `/usr/local/bin/1pctl` 读取 `BASE_DIR` 等参数。

**顺序：先 Agent，再 Core，最后前端。** Agent 未监听 Socket 时，业务 API 会 502。

```bash
# 1. Agent（master，Unix Socket）
cd agent
go run ./cmd/server

# 2. Core（HTTP :9999，embed 前端或空静态资源）
cd core
go run ./cmd/server

# 3. 前端
cd frontend
npm install
npm run dev
```

浏览器打开 `http://localhost:4004`。登录走 `/api/v2/core/auth/login`。

Core 子命令（Cobra，挂在 `1panel-core` 上，生产由 `1pctl` 包装）：

| 命令 | 作用 |
|------|------|
| （无参数） | 启动 HTTP 服务 |
| `version` | 读 `core.db` 中的 `SystemVersion` |
| `user-info` / `user` | 查看或重置面板账号 |
| `listen-ip` | 监听地址 |
| `reset` / `restore` / `update` / `app` | 重置、恢复、升级、应用相关运维 |

## 编译与产物

根目录 Makefile：

| 目标 | 作用 |
|------|------|
| `make build_frontend` | `frontend` 下 `npm install && npm run build:pro`，输出到 `core/cmd/server/web/` |
| `make build_core_on_linux` | 当前 `GOOS/GOARCH` 编译 `build/1panel-core` |
| `make build_agent_on_linux` | 先 `agent/utils/vm/helper/prepare.sh` 拉 KVM helper，再编 `build/1panel-agent` |
| `make build_all` | 前端 + 两个 Linux 二进制 |
| `make build_on_local` | macOS 上交叉编译 linux/amd64 |
| `make deploy_package` | 本地源码打包离线安装包到 `build/deploy/`（详见 [deploy/README.md](deploy/README.md)） |
| `make deploy_package_no_frontend` | 复用已构建前端，仅重编后端并打包 |
| `make deploy_repo` | 额外生成 `deploy/quick_start.sh` 可用的在线安装目录 |
| `make deploy_clean` | 删除 `build/deploy` |
| `make clean_assets` | 清空 `core/cmd/server/web/assets` |
| `make upx_bin` | UPX 压缩二进制 |

### 本地源码打包与部署

`deploy/` 记录并实现了官方 v2 的离线/在线安装流程，后续可直接从本仓库源码产出安装包：

```bash
# 构建与打包（Linux / macOS / WSL 的 Bash；默认内嵌 mode=stable，产物在 build/deploy/）
bash deploy/build.sh --arch amd64

# 离线安装（目标机 root）：解压后执行 /bin/bash install.sh
# 离线升级：解压新包后执行 /bin/bash upgrade.sh

# 在线安装（使用本地包 / 自建 repo / 官方或镜像源）
PANEL_PACKAGE_FILE=build/deploy/1panel-v2.6.1-linux-amd64.tar.gz bash deploy/quick_start.sh -y
```

官方离线安装资料与本地打包实现见 [deploy/docs/offline-install.md](deploy/docs/offline-install.md)，在线安装与升级见 [deploy/docs/online-install.md](deploy/docs/online-install.md)。

手工编译示例：

```bash
cd frontend && npm install && npm run build:pro

cd ../core
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags '-s -w' -o ../build/1panel-core ./cmd/server

cd ../agent
bash utils/vm/helper/prepare.sh
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags '-s -w' -o ../build/1panel-agent ./cmd/server
```

前端脚本（`frontend/package.json`）：

| 脚本 | 作用 |
|------|------|
| `npm run dev` | Vite 开发服，端口见 `.env` 的 `VITE_PORT`（默认 4004） |
| `npm run build:pro` | 生产构建 |
| `npm run build:dev` / `build:test` | 开发 / 带类型检查的测试构建 |
| `npm run type-check` | `vue-tsc --noEmit` |
| `npm run lint:eslint` / `lint:prettier` | 前端静态检查与格式化 |

Go 检查：

```bash
cd core  && go test ./...
cd agent && go test ./...
gofmt -w <changed.go>
```

Agent 现有单测集中在应用商店、Nginx、网站、Docker 端口等包；Core 测试很少。改 API 注释后需重生 Swagger（见 [docs/TRANSLATION.md](docs/TRANSLATION.md)），不要手改 `core/cmd/server/docs/swagger.json`。

## 运行时目录

默认安装根 `/opt`，数据根 `/opt/1panel`：

| 路径 | 内容 |
|------|------|
| `/opt/1panel/db/core.db` | Core 设置、日志、API Key、MCP |
| `/opt/1panel/db/agent.db` | 网站、应用、数据库元数据等 |
| `/opt/1panel/db/task.db` | 异步任务 |
| `/opt/1panel/db/monitor.db` / `gpu_monitor.db` / `alert.db` | 监控与告警 |
| `/opt/1panel/log/` | 进程日志与任务日志 |
| `/opt/1panel/apps/` | 已安装应用 |
| `/opt/1panel/resource/` | 应用商店资源 |
| `/opt/1panel/conf/app.yaml` | 可选外部配置 |
| `/etc/1panel/agent.sock` | Core ↔ 本机 Agent |
| `/usr/local/bin/1pctl` | 生产安装参数与运维入口 |

## 二次开发入口

新增一条业务能力，按模块边界改，不要跨 Go module 引用：

1. **面板级**（登录、设置、API Key、升级、面板备份）→ `core/`
2. **主机运维**（容器、网站、库、文件、AI、监控）→ `agent/`
3. **UI** → `frontend/src/views` + `frontend/src/api/modules` + `frontend/src/routers/modules`

Agent API 路径不要加 `/core` 前缀，否则 Core 不会反代。Core API 必须挂在 `/api/v2/core` 下。

推荐阅读顺序：

1. [docs/architecture.md](docs/architecture.md)
2. [AGENTS.md](AGENTS.md)（SDD 流程与全局约束）
3. 目标模块的 `README.md` / `AGENTS.md`
4. [docs/adr/i18n/0001-i18n-zh-en-only.md](docs/adr/i18n/0001-i18n-zh-en-only.md)（语言只保留 zh/en）
5. [docs/TRANSLATION.md](docs/TRANSLATION.md)（改文案时）

## 相关文件

- [CONTRIBUTING.md](CONTRIBUTING.md) — 上游贡献约定
- [SECURITY.md](SECURITY.md) — 漏洞披露
- [docs/README.zh-Hans.md](docs/README.zh-Hans.md) — 上游产品介绍（中文）
- [LICENSE](LICENSE) — GPL-3.0
