# agent/app — 节点领域层

## 分层

| 包 | 职责 |
|----|------|
| `api/v2` | Handler；`entry.go` 注入全部 service |
| `api/v2/helper` | 响应、校验、流式输出 |
| `dto`、`dto/request`、`dto/response` | 传输对象 |
| `service` | 运维编排，大量调用 `utils/*` |
| `repo` | SQLite 访问 |
| `model` | 业务表 |
| `provider` | AI 账号/端点目录与校验 |
| `task` | 安装、备份等长任务 |

## 能力地图

| 域 | 典型路径 | 说明 |
|----|----------|------|
| 仪表盘 | `/dashboard` | 主机概况、监控卡片 |
| 主机 | `/hosts`、`/files`、`/process` | 监控、SSH、防火墙、磁盘、文件、进程 |
| 容器 | `/containers` | 容器、镜像、仓库、网络卷、Compose、Daemon 配置 |
| 网站 | `/websites` | 站点、域名、HTTPS、Nginx、WAF 相关、模板 |
| 证书 | `/websites/ssl`、ACME、DNS 账号、CA | lego 申请与续期 |
| 数据库 | `/databases` | MySQL、PostgreSQL、Redis、MongoDB |
| 应用 | `/apps` | 商店同步、安装、升级、忽略升级 |
| 运行时 | `/runtimes` | PHP 等运行环境 |
| 计划任务 | `/cronjobs` | 脚本、备份、访问 URL |
| 备份 | `/backups` | 账号、记录、恢复 |
| 工具箱 | `/toolbox` | 设备、Fail2ban、FTP、Clam、主机工具 |
| AI | `/ai` | Ollama、GPU、MCP Server、智能体（`/ai/agents`） |
| OpenResty | `/openresty` | 全局 Nginx/OpenResty 配置 |
| 终端 | `/hosts/terminal` | 本地/SSH/容器终端 |
| 虚拟机 | `/vms` | KVM（helper 二进制） |
| 告警 | `/alert` | 规则与推送 |
| 日志快照 | `/logs`、snapshot | 系统日志与快照 |

## 新增能力清单

与 Core 相同的分层步骤；路由挂 `/api/v2`；需要操作日志则写 `@x-panel-log`；耗时操作走 `task` 并写任务日志。
