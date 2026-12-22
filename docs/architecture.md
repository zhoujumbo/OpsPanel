# OpsPanel 架构与模块设计

面向二次开发：先建立进程边界和请求怎么走，再按模块下钻。启动命令与脚本清单见根 [README.md](../README.md)。硬约束见 [AGENTS.md](../AGENTS.md)。

## 1. 系统上下文

OpsPanel 部署在一台（社区版）或一组（商业版多节点）Linux 主机上。操作者通过浏览器使用控制台；自动化通过 API Key 调同一套 HTTP API。

```mermaid
flowchart LR
  Ops["运维人员 / 浏览器"] --> Panel["OpsPanel Core 端口"]
  Bot["自动化 / API Key"] --> Panel
  Panel --> Agent["Agent 执行面"]
  Agent --> Docker["Docker Engine"]
  Agent --> Nginx["OpenResty / Nginx"]
  Agent --> DBEng["数据库引擎"]
  Agent --> OS["Linux 主机"]
```

用户只面对 Core 端口；Core 不直接操作 Docker，Agent 才操作主机。

## 2. 进程与部署拓扑

三个构建产物，两个常驻进程：

| 产物 | 进程 | 监听 | 角色 |
|------|------|------|------|
| 前端静态资源 | 无独立进程 | 由 Core 提供 | UI |
| `1panel-core` | Core | 开发默认 `:9999`，可 HTTP/HTTPS/Mux | 唯一对外入口 |
| `1panel-agent` | Agent | Master：`unix:///etc/1panel/agent.sock`；从节点：TLS TCP | 执行面 |

```mermaid
flowchart TB
  subgraph client["客户端"]
    UI["Vue SPA"]
    CLI["API Key 客户端"]
  end

  subgraph host["Linux 主机"]
    Core["1panel-core"]
    Sock["/etc/1panel/agent.sock"]
    Agent["1panel-agent master"]
    subgraph data["/opt/1panel"]
      CDB[("core.db")]
      ADB[("agent.db")]
      TDB[("task.db")]
      LOG["log/"]
    end
    Docker["Docker"]
    NGX["Nginx/OpenResty"]
  end

  UI --> Core
  CLI --> Core
  Core --> CDB
  Core -->|"/api/v2/core"| Core
  Core -->|"其它 /api/v2"| Sock --> Agent
  Agent --> ADB
  Agent --> TDB
  Agent --> Docker
  Agent --> NGX
  Core --> LOG
  Agent --> LOG
```

前端开发时多一个 Vite 进程（`:4004`），只把 `/api/v2` 转到 Core，不改变上述拓扑。

生产由安装脚本写入 `/usr/local/bin/1pctl` 与 systemd。Core 从 `1pctl` 读取 `BASE_DIR`、端口、初始账号等；开发模式可读内嵌或 `/opt/1panel/conf/app.yaml`。本地源码打包与官方离线/在线部署流程记录在 [deploy/README.md](../deploy/README.md)。

## 3. 请求链路

### 3.1 分流规则

实现：`core/middleware/helper.go` 的 `ShouldProxyToAgent`，以及 `core/init/router/router.go`。

| 路径 | 处理者 |
|------|--------|
| `/`、`/assets/*`、安全入口 | Core 静态资源 |
| `/1panel/swagger/*` | Core（需会话） |
| `/api/v2/core/**`（不含 `/api/v2/core/xpack`） | Core 路由 |
| 其它 `/api/v2/**` | 鉴权后代理到 Agent |
| `/api/v2/internal/**` 等 | Core 拒绝从浏览器代理，仅内部调用 |

节点选择：query `operateNode` 优先，否则头 `CurrentNode`。空或 `local` 走本机 Socket；否则 `MultiNodeProvider`。社区版 Agent 将自己标为 master/local。

### 3.2 浏览器访问 Agent API

```mermaid
sequenceDiagram
  participant B as Browser
  participant V as Vite :4004
  participant C as Core :9999
  participant A as Agent sock
  participant D as Docker/Nginx/DB

  B->>V: POST /api/v2/websites/search
  Note over B,V: Cookie + CurrentNode + CSRF(写操作)
  V->>C: 反向代理 /api/v2
  C->>C: i18n / 白名单 / 域名绑定
  C->>C: Session 或 API Key
  C->>C: CSRF / RBAC / 操作日志
  C->>C: ShouldProxyToAgent = true
  C->>A: ReverseProxy unix socket
  A->>A: /api/v2/websites/search
  A->>D: 读库 / 必要时读运行时
  A-->>C: {code,message,data}
  C-->>V: 原样返回
  V-->>B: Axios 拦截器处理 code
```

Core 自有 API 把最后两跳换成 Core 的 `router → api → service → repo`，不经过 Socket。

### 3.3 登录

```mermaid
sequenceDiagram
  participant B as Browser
  participant C as Core
  B->>C: GET /api/v2/core/auth/setting
  B->>C: POST /api/v2/core/auth/login
  Note over B: EntranceCode = Base64(安全入口)
  C->>C: 校验账号 / MFA 分支
  C-->>B: Set-Cookie 会话 + pcsrftoken
  B->>C: 后续 API 带 Cookie；写操作带 X-CSRF-Token
```

开放 API：头 `1Panel-Token` 为签名，`1Panel-Timestamp` 为 Unix 秒。算法见 `core/cmd/server/main.go` 注释与 `core/app/auth/api_auth.go`（HMAC-SHA256 或兼容 MD5）。明文 API Key 不得放进 Token。

### 3.4 前端错误码

Axios（`frontend/src/api/index.ts`）按 `code` 处理：`200` 成功；`401` 登录；`407` 全局 loading；`410`/`413` 许可证；`411` 节点解绑；`412` RBAC。HTTP `313` 跳转过期页。业务失败多数仍是 HTTP 200 + 非 200 的 body.code（helper 惯例）。

## 4. 后端分层与启动

Core 与 Agent **复制同一套分层**，但是两个 module。

```mermaid
flowchart TB
  R[router/ro_*.go] --> API[app/api/v2]
  API --> SVC[app/service]
  SVC --> REPO[app/repo]
  REPO --> MODEL[app/model]
  API --> DTO[app/dto]
  SVC --> UTIL[utils]
  SVC --> TASK[app/task]
  MW[middleware] --> R
  INIT[init] --> MW
```

### 4.1 Core 启动

`core/server/server.go`：

```mermaid
flowchart LR
  A[viper] --> B[log] --> C[db] --> D[migration]
  D --> E[i18n/validator/geo] --> F[cron/session]
  F --> G[hook] --> H[proxy.Init]
  H --> I[Routers] --> J[Listen]
```

`hook` 把库里的端口、SSL、绑定地址载入 `global.CONF`。`proxy.Init` 建立到 Agent Socket 的 Transport。

### 4.2 Agent 启动

`agent/server/server.go`：先建目录与多库，再 migrate、cron、hook、防火墙、KVM。Master 创建 Socket 并 `business.Init`；非 Master 加载证书后 `ListenAndServeTLS`。

### 4.3 配置

| 模式 | Core | Agent |
|------|------|-------|
| `mode: dev` 且存在 `/opt/1panel/conf/app.yaml` | 读该文件 | 读该文件 |
| `mode: dev` 且无外部文件 | 内嵌 yaml + 默认 `/opt`、`9999` | 内嵌 yaml，目录来自节点信息 |
| 非 dev | `1pctl` | 节点信息 / `1pctl` 的 `BASE_DIR` |

## 5. 数据与目录

```mermaid
erDiagram
  CORE_DB ||--o{ SETTING : contains
  CORE_DB ||--o{ API_KEY : contains
  CORE_DB ||--o{ OPERATION_LOG : contains
  AGENT_DB ||--o{ WEBSITE : contains
  AGENT_DB ||--o{ APP_INSTALL : contains
  AGENT_DB ||--o{ DATABASE : contains
  TASK_DB ||--o{ TASK : contains
  MONITOR_DB ||--o{ MONITOR_BASE : contains
```

| 文件 | 写入方 | 典型内容 |
|------|--------|----------|
| `core.db` | Core | 面板设置、用户相关 setting、API Key、菜单、MCP 控制面 |
| `agent.db` | Agent | 网站、应用、数据库元数据、计划任务定义、告警配置等 |
| `task.db` | 两侧任务模块 | 异步任务状态 |
| `monitor.db` / `gpu_monitor.db` | Agent | 时序监控 |
| `alert.db` | Agent（Core 也会打开） | 告警投递 |

迁移：`go-gormigrate`，ID 记录在库中。只追加 `init/migration/migrate.go`。Core 列表在 `coreMigrations()`，Agent 分 `agent.db` / `task.db` / `alert.db` 三条链。

应用与运行时文件不进 SQLite：应用在 `{InstallDir}/1panel/apps`，商店资源在 `resource/apps`，任务日志在 `log/task`。

## 6. 前端设计

```mermaid
flowchart TB
  Main[main.ts] --> Pinia
  Main --> Router
  Main --> I18n
  Router --> Guard[beforeEach 登录/RBAC/许可证]
  Guard --> Layout
  Layout --> Views
  Views --> Modules[api/modules]
  Modules --> HTTP[api/index.ts]
  HTTP --> CoreAPI["/api/v2"]
```

- 路由模块：`src/routers/modules/*.ts` glob 收集，`sort` 决定菜单顺序。
- 权限：`meta.permission` + `utils/rbac`；最终以服务端为准。
- 扩展：`src/extensions/*` glob 可选目录，社区构建得到空组件或 null API。
- 构建：`outDir = ../core/cmd/server/web`，Core `//go:embed`。

## 7. 功能模块设计

### 7.1 控制面（Core）

| 模块 | 设计要点 |
|------|----------|
| Auth | 会话存服务端；支持 MFA、Passkey、联邦登录；安全入口隐藏登录路径 |
| API Key | 多 Key、过期、IP 白名单、签名时间窗；成功后请求带 `API_AUTH` 可跳过部分会话逻辑 |
| Setting | 端口/SSL/绑定/菜单/主题/代理均落 setting 表；改端口等会触发进程级行为 |
| Upgrade | 读远端版本与 release notes，本机执行升级脚本 |
| Logs | 登录日志 + 操作日志；操作日志元数据来自 API 注释生成的 x-log |
| Backup | 面板级备份账号（对象存储等），与 Agent 业务备份协同 |
| Script library | 启动与定时从资源站同步脚本 |
| Panel MCP | Core 侧 MCP 桥、审计与站点暴露；运行时任务可下沉到节点 |
| Proxy | 本机 Unix 反代；剥离/重写内部头；拦截仅内部可调的 Agent 路径 |

### 7.2 节点面（Agent）

| 模块 | 设计要点 |
|------|----------|
| Dashboard / Monitor | 采集写入 monitor DB；cron 按间隔跑；GPU 独立库 |
| Host / File | 文件管理含回收站、收藏、历史、公开分享；分享 API 在代理层有单独转发头处理 |
| Firewall | 多后端 provider：firewalld / ufw / iptables / nftables；Docker 端口防护 |
| Container | Docker SDK；Compose 项目；镜像仓库凭证 |
| Website | 元数据在 agent.db，运行时配置由 Nginx 模板渲染；HTTPS 走 ACME/DNS |
| Database | 面板记录实例与库用户；真正引擎多为容器；客户端封装在 `utils/mysql|postgresql|redis` |
| App store | 远端索引同步到本地 resource；安装即 Compose 任务；图标缓存 |
| Runtime | PHP 等运行环境与扩展 |
| Cronjob | 面板 cron 触发 shell/备份/URL；与系统 crontab 不是同一层 |
| Backup / Snapshot | 任务化；可推到云存储客户端 |
| AI | Ollama、模型账号池、GPU/NPU 指标、MCP Server、多种 Agent 运行时（本地/渠道） |
| Terminal | WebSocket + PTY；本机终端在 Core 有专门代理分支 |
| VM | 依赖 `1panel-kvm-*` helper |
| Alert | 规则评估后 webhook/邮件等投递；投递日志在 alert.db |

### 7.3 跨模块协作示例：创建网站

```mermaid
sequenceDiagram
  participant UI as views/website
  participant API as api/modules/website
  participant Core as Core Proxy
  participant S as agent website service
  participant N as Nginx
  participant DB as agent.db

  UI->>API: createWebsite(dto)
  API->>Core: POST /api/v2/websites
  Core->>S: 反代
  S->>DB: 写 Website / Domain
  S->>N: 渲染 vhost 并 reload
  S-->>UI: 成功或业务错误
```

设计含义：UI 不碰 Nginx；Core 不写 website 表；Agent 必须同时保证 DB 与运行时一致，失败走任务回滚或明确错误。

### 7.4 跨模块协作示例：安装应用

商店列表可读缓存；安装创建 `app/task`，拉镜像/起 Compose，日志给前端任务中心轮询。超时与取消走任务上下文，而不是把 HTTP 请求挂死到拉镜像结束（具体接口以现有 app API 为准，新增时跟随同域模式）。

## 8. 横切机制

| 机制 | 位置 | 说明 |
|------|------|------|
| i18n | `core/i18n`、`agent/i18n`、`frontend/src/lang` | 仅支持 zh/en，错误 key 多端对齐；ADR 见 [0001](adr/i18n/0001-i18n-zh-en-only.md)，文案维护见 TRANSLATION.md |
| 校验 | `go-playground/validator` | DTO tag |
| 操作日志 | Core middleware + Agent `OperationResolveMeta` | `@x-panel-log` JSON |
| 任务 | `app/task` | 子任务、回滚、日志文件 |
| 定时 | `robfig/cron` | Core：备份 token 等；Agent：监控、SSL、应用、镜像更新检查 |
| xpack 桩 | `utils/xpack` | 社区返回未授权/单节点/VM 上限 1 |
| 嵌入配置 | `cmd/server/conf` | `go:embed app.yaml` |

## 9. 商业扩展点（本仓库为社区树）

```mermaid
flowchart LR
  OSS[社区源码] --> Tag["go:build !xpack && !enterprise"]
  OSS --> Glob["frontend import.meta.glob xpack/enterprise"]
  X[xpack 覆盖目录 gitignore] -.-> Tag
  X -.-> Glob
```

二次开发若只做社区能力：改 OSS 路径，并保证无 xpack 时前端不崩溃。不要把商业目录提交进本仓库（已被 ignore）。

## 10. 本地联调检查单

1. Linux 或 WSL2，Docker 可用（容器/应用相关功能）。
2. 先起 Agent，确认 `/etc/1panel/agent.sock` 存在且权限正确。
3. 再起 Core，访问 `:9999` 或经 Vite `:4004`。
4. 登录后切一个 Agent 页面，Network 里业务请求应是 `/api/v2/...` 而非直连其它端口。
5. 写操作确认带 CSRF；换节点时 `CurrentNode` 变化。
6. 改了前端生产资源：重新 `build:pro` 再编 Core。

## 11. 建议阅读顺序

1. 本文第 2–3 节（拓扑与请求）
2. 根 README 的启动与编译
3. 目标模块 `README.md`
4. 对应 `router/ro_*.go` → `api/v2` → `service`
5. 前端对应 `routers/modules` + `views` + `api/modules`
6. 动手前按 AGENTS.md 写 S1 规格
