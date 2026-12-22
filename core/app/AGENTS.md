# core/app/AGENTS.md

遵守 [core/AGENTS.md](../AGENTS.md)。

## 依赖方向

```text
api/v2  →  service  →  repo  →  model
   ↓          ↓
  dto       auth / task / utils / 本机 proxy_local
```

- `model` 不依赖 service/api。
- `repo` 不依赖 gin。
- `service` 不依赖 gin.Context（已有历史代码不要扩散）。
- `api` 不直接使用 `global.DB`。

## 规则

- Handler 模式：`CheckBindAndValidate` → service → `SuccessWithData` / `InternalServer`。
- Repo 用 `global.DBOption` 拼条件，参考 `repo/common.go`。
- 读 Agent 数据：优先调本机 Agent HTTP（`utils/req_helper/proxy_local`），避免 Core 直接改 `agent.db`。
- 新错误 key 先加 i18n（仅 `zh.yaml` 与 `en.yaml`），再用 `buserr`。
- 操作日志依赖 handler 注释 `@x-panel-log`，改完按项目流程重生 `x-log.json`。

## 禁止

- 在 service 里 `Listen` 端口或注册路由。
- 为图省事把 Agent 的 website/container 逻辑复制进 Core。
