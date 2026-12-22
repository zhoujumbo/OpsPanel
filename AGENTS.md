# AGENTS.md — OpsPanel 全局开发规约

本文件约束人类与 Agent 对本仓库的二次开发。模块细节以各目录 `AGENTS.md` 为准；冲突时：**全局安全与模块边界优先于局部便利**。

架构事实见 [README.md](README.md) 与 [docs/architecture.md](docs/architecture.md)。已接受的产品决策见 [docs/adr/](docs/adr/README.md)，按类型分子目录。

## 1. 项目身份

- 产品基线：1Panel v2 三进程面板（`frontend` + `core` + `agent`）。
- Go module：`github.com/1Panel-dev/1Panel/core`、`github.com/1Panel-dev/1Panel/agent`。禁止把二者合成一个 module，禁止交叉 import。
- 运行目标：Linux。不要假设 Windows 能跑 Agent Socket / Docker / 防火墙。
- 社区版源码不含 `xpack/`、`enterprise/` 实现；这些路径被 gitignore。通过 build tag 与前端 `import.meta.glob` 扩展。

## 2. SDD：开发前统一规约

任何功能、缺陷、重构，在改业务代码前按 Specification-Driven Development 走完下列产物。缺规格不得开工。

### 2.1 阶段

| 阶段 | 产出 | 通过条件 |
|------|------|----------|
| S0 定位 | 改动落在 frontend / core / agent 哪一侧，是否跨进程 | 写清 API 前缀：`/api/v2/core` 或其它 `/api/v2` |
| S1 规格 | 目标、非目标、角色、接口、数据、权限、i18n、验收 | 评审通过；接口字段与现有 DTO 风格一致；文案仅 `zh`/`en` |
| S2 设计 | 分层落点、迁移、任务、操作日志、兼容性 | 不破坏 Socket 代理、会话、CSRF、迁移只追加 |
| S3 任务拆分 | 可独立验证的步骤，标明模块 AGENTS | 每步有完成定义 |
| S4 实现 | 最小 diff，遵守分层与命名 | 无跨 module 引用，无手改生成文件 |
| S5 验证 | 单测 / type-check / 手工路径 / 回归 | 规格中的验收全部可演示 |
| S6 收口 | 更新模块 README（若能力或依赖变了） | 文档与代码一致 |

### 2.2 规格模板（S1 必须覆盖）

```markdown
## 目标 / 非目标
## 入口（UI 路由、HTTP 方法与路径、是否异步任务）
## 请求 / 响应 DTO（字段、校验、分页）
## 权限（Session、API Key、RBAC permission、是否公开）
## 数据（新表/字段、migration ID、落哪个 db 文件）
## 副作用（Docker/Nginx/主机命令、备份、告警）
## 失败与回滚
## i18n 与操作日志（@x-panel-log）
## 验收步骤
```

i18n 只支持 `zh` 与 `en`，见 [docs/adr/i18n/0001-i18n-zh-en-only.md](docs/adr/i18n/0001-i18n-zh-en-only.md)。

### 2.3 变更分级

- **L0 文案 / 样式**：规格可缩成 5 行，但仍要写验收。
- **L1 单模块 API**：完整 S1–S5，改对应模块。
- **L2 跨 frontend+core 或 frontend+agent**：规格写清代理路径与前端 `CurrentNode`。
- **L3 认证、代理、迁移框架、Socket、嵌入静态资源**：必须先改设计说明，禁止顺手重构。

## 3. 全局硬约束

1. **分层**：`router → api/v2 → service → repo → model`。API 不写 SQL，Repo 不写 HTTP，Service 不直接 `c.JSON`。
2. **DTO**：入参出参走 `app/dto`（Agent 还可 `dto/request`、`dto/response`）。校验用 `validate` tag + `helper.CheckBindAndValidate`。
3. **响应**：经 `helper.Success*` / `helper.Error*` / `buserr`。用户可见错误走 i18n key，禁止把内部栈直接回给前端（日志可以）。
4. **迁移**：新 `gormigrate.Migration`，新 ID（建议 `YYYYMMDD-描述`），只追加到 `init/migration/migrate.go` 列表末尾。禁止改已发布 migration 的 ID 或语义。
5. **配置**：密钥、生产口令不得写入仓库。开发默认账号仅存在于 `mode: dev` 的内嵌 yaml。
6. **代理边界**：Core 的 `ShouldProxyToAgent` 以路径为准。Agent 业务禁止挂 `/api/v2/core`。内部端点（`/api/v2/internal/**` 等）不得对浏览器开放。
7. **认证**：浏览器会话 + CSRF（非安全方法带 `X-CSRF-Token`）。开放 API 用 `1Panel-Token` + `1Panel-Timestamp`，签名逻辑只放 `core/app/auth`。
8. **多节点**：前端请求带 `CurrentNode`。社区版 Agent `IsMaster=true` 且只服务 local。不要在社区代码里假装集群已实现。
9. **商业扩展**：改 OSS 行为时保持 `community.go` / `helper` 可编译。前端用 `@/extensions/*` 探测 xpack/enterprise，禁止静态 import 被 ignore 的目录。
10. **生成物**：`swagger.json`、`docs.go`、`x-log.json`、`frontend/auto-imports.d.ts` 等按既有生成流程更新，不手改。
11. **依赖**：新增 Go/npm 依赖要有理由；Go 保持 `CGO_ENABLED=0` 可编。
12. **许可证**：衍生代码按 GPL-3.0 分发。不要移除 LICENSE / 版权声明。
13. **范围**：只改任务需要的文件。不顺手格式化无关代码，不提交密钥、调试日志、本机路径。
14. **测试**：能单测的纯逻辑（解析、校验、compose、nginx）补测试。UI 改动至少 `npm run type-check`。
15. **文档**：能力边界或启动方式变化时，同步根 README、模块 README、`docs/architecture.md`、`docs/adr/`。
16. **语言**：界面与服务端文案只保留简体中文 `zh` 与英文 `en`。禁止新增 locale、语言包、语言菜单、应用商店多语言字段。历史或未知 locale 归一到 `zh`/`en`。详见 [docs/adr/i18n/0001-i18n-zh-en-only.md](docs/adr/i18n/0001-i18n-zh-en-only.md)。

## 4. 跨模块依赖方向

```text
frontend  --HTTP /api/v2-->  core  --unix/http-->  agent  -->  host
                |                                  |
                +-- embed web                      +-- docker/nginx/db/fs
core 不得 import agent
agent 不得 import core
frontend 不得直连 agent
```

允许：

- Core 读本机 `agent.db` 等文件（`core/init/db` 已打开 `AgentDB`），仅用于控制面需要的只读/同步场景，业务写入仍走 Agent API。
- Agent 在 master 上读 `core.db`（若存在）做有限协同。

禁止：

- 前端绕过 Core 调 Agent 端口。
- 在 Agent 实现登录会话。
- 在 Core 实现 Docker/Nginx 业务（控制面调用除外）。

## 5. 编码约定

### Go

- `gofmt`。包名小写。导出符号有必要注释即可，不写废话注释。
- 错误：业务用 `buserr.New("ErrXxx")`，key 同步 `i18n/lang/zh.yaml` 与 `en.yaml`。
- 日志用 `global.LOG`。
- 新路由：`router/ro_*.go` 注册，并加入 `commonGroups()`。
- 新 API 方法挂在 `v2.BaseApi` 上，Swagger 注释齐全；写操作补 `@x-panel-log`。
- 长任务用 `app/task`，日志落到任务目录，支持取消时登记 `global.TaskCtxMap`（Agent）。

### 前端

- Prettier：120 宽、4 空格、单引号、分号、尾逗号。见 `frontend/.prettierrc.js`。
- 路径别名 `@/`。
- HTTP 只通过 `@/api` 与 `@/api/modules/*`。
- 文案进 `src/lang/modules/zh.ts` 与 `en.ts`，禁止页面写死中文（调试除外），禁止新增其他语言模块。
- 路由模块 `src/routers/modules/*.ts` 默认导出，带 `sort` 与 `meta.permission`。

## 6. 启动与验证（Agent 执行任务时）

本机 Git 使用 `D:\Program Files\Git`（可执行文件 `D:\Program Files\Git\cmd\git.exe`）。不要另行安装其他 Git 发行版或第三方 Git 工具。

本地完整链路：先 `agent`，再 `core`，再 `frontend npm run dev`。  
改 Go：在对应 module 下 `go test` 受影响包。  
改前端：`npm run type-check`，必要时 `lint:eslint`。  
改迁移：用空库或旧库启动进程，确认 migrate 成功。  
改代理/认证：用浏览器会话与 API Key 各打一条。

## 7. 模块 AGENTS 索引

| 路径 | 内容 |
|------|------|
| [frontend/AGENTS.md](frontend/AGENTS.md) | 前端工程与构建 |
| [frontend/src/AGENTS.md](frontend/src/AGENTS.md) | UI / API 封装 / 路由 |
| [core/AGENTS.md](core/AGENTS.md) | 控制面进程 |
| [core/app/AGENTS.md](core/app/AGENTS.md) | Core 领域分层 |
| [agent/AGENTS.md](agent/AGENTS.md) | 节点面进程 |
| [agent/app/AGENTS.md](agent/app/AGENTS.md) | Agent 领域分层 |
| [scripts/AGENTS.md](scripts/AGENTS.md) | 诊断脚本 |
| [deploy/AGENTS.md](deploy/AGENTS.md) | 本地源码打包、离线/在线安装与升级脚本 |

未列出的子目录遵守其上级 AGENTS，不得另立与全局冲突的规则。
