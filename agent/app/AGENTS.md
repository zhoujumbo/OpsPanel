# agent/app/AGENTS.md

遵守 [agent/AGENTS.md](../AGENTS.md)。

## 依赖方向

```text
api/v2  →  service  →  repo  →  model
              ↓
         utils/docker|nginx|files|ssl|mysql|...
              ↓
            task / cron
```

- API 不直接调 Docker SDK。
- Repo 不执行主机命令。
- `provider` 只服务 AI 账号目录，不被 website 等域反向绑死。

## 规则

- 创建类接口保持与现有模块一致的 POST 风格。
- 分页用 `page`/`pageSize`，返回 `dto.PageResult`。
- Agent DTO 已拆 `request`/`response` 的域，新代码跟随该域现状，不要混用两套还不统一的风格。
- 调用外部引擎失败时返回可 i18n 的业务错误，并写 `global.LOG`。错误文案只维护 `zh.yaml` 与 `en.yaml`。
- 修改 Nginx/Compose 后走现有 reload/up 路径，避免只改库不改运行时。
- 单测优先覆盖纯函数与解析（参考现有 `*_test.go`）。

## 禁止

- 在 Agent service 里实现用户密码登录。
- 把监控原始点写入 `agent.db`（监控有独立 DB）。
- 绕过 `task` 在 HTTP 请求里做无超时的镜像拉取/备份，除非该接口本来就是同步且已有超时约定。
