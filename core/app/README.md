# core/app — 控制面领域层

## 分层

| 包 | 职责 |
|----|------|
| `api/v2` | Gin Handler：绑参、调 service、写统一响应 |
| `api/v2/helper` | 成功/失败 JSON、校验 |
| `dto` | 请求响应结构 |
| `service` | 业务编排、调 repo / 本机 Agent 客户端 / 升级 |
| `repo` | GORM 访问，接口 + `NewI*Repo` |
| `model` | 表结构，嵌入 `BaseModel` |
| `auth` | 会话辅助、API Key 签名校验 |
| `task` | 异步任务与日志 |

`api/v2/entry.go` 集中声明 `ApiGroupApp` 与各 service 单例。

## 已有能力

- 认证：登录、MFA、Passkey、LDAP/OIDC/SAML、API Key
- 设置：端口、SSL、菜单、代理、升级、应用商店配置
- 日志：登录日志、操作日志
- 备份账号（面板级）
- 快捷命令、分组、脚本库
- 面板 MCP、运行时诊断

HTTP 前缀一律 `/api/v2/core/...`。

## 新增接口清单

1. `model`（若有新表）+ migration
2. `repo` 接口与实现
3. `dto`
4. `service`
5. `api/v2` handler + Swagger + `@x-panel-log`
6. `router/ro_*.go` 注册
7. `i18n/lang` 错误与文案
8. 前端 `api/modules`（若有 UI）
