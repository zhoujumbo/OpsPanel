# deploy/AGENTS.md

遵守根 [AGENTS.md](../AGENTS.md)。

## 能力边界

- `deploy/` 只放本地源码打包、离线/在线安装、升级脚本与官方部署资料记录。
- 安装/升级脚本面向 Linux 目标机（systemd / OpenRC / sysvinit / procd），需 root 执行。
- 构建入口 `deploy/build.sh` 可在 Linux / macOS / WSL 的 Bash 中运行，产物写入 `build/deploy/`（不入库）。
- 不修改 `core/`、`agent/`、`frontend/` 的业务语义；构建脚本仅允许在编译期间临时调整内嵌 `conf/app.yaml` 的 `base.mode` / `base.is_offline`，退出时必须恢复原文件。

## 运行时契约

脚本必须保持以下目录与契约，供 Core/Agent 读取：

- `/usr/local/bin/1pctl`：至少包含 `BASE_DIR`、`ORIGINAL_PORT`、`ORIGINAL_VERSION`、`ORIGINAL_USERNAME`、`ORIGINAL_PASSWORD`、`ORIGINAL_ENTRANCE`、`LANGUAGE`、`PANEL_EDITION`，可选 `CHANGE_USER_INFO`。
- `/usr/local/bin/1panel-core`、`/usr/local/bin/1panel-agent`、`/usr/local/bin/lang/{zh,en}.sh`。
- `${BASE_DIR}/1panel/geo/GeoIP.mmdb`、`${BASE_DIR}/1panel/db/`、`${BASE_DIR}/1panel/resource/initscript/`。
- systemd 单元名 `1panel-core.service` / `1panel-agent.service`，`/usr/bin/1panel` 指向 `1panel-core`。

修改 `deploy/package/1pctl` 变量名或 `deploy/package/install.sh` 的写入逻辑前，先检查 `core/init/viper`、`agent/init/viper`、`core/utils/ctl_conf`、`agent/utils/ctl_conf`、`core/init/migration`、`core/init/hook`、`core/app/service/upgrade.go`、`core/cmd/server/cmd/restore.go`。

## 规则

- 不向仓库写入密钥、生产口令或本机路径；安装日志与 `1pctl` 中的密码必须脱敏。
- 安装包下载必须校验 SHA-256；本地 `quick_start.sh` 默认不发送任何遥测请求（不使用官方 `installation-log.sh`）。
- 文案只维护 `zh` / `en` 两套，新增提示 key 时同步 `deploy/package/lang/zh.sh` 与 `en.sh`。
- 不改已发布版本 `deploy/VERSION` 的语义；升级包仍走追加式版本目录。
- 文档变更同步 `deploy/README.md`、`deploy/docs/offline-install.md`、`deploy/docs/online-install.md` 与根 `README.md`。

## 验证

- `bash -n deploy/build.sh deploy/quick_start.sh deploy/package/install.sh deploy/package/upgrade.sh deploy/package/1pctl deploy/package/lang/*.sh`
- 条件允许时，在 Linux 上用本地构建产物执行 `install.sh -y`、`upgrade.sh -y`，验证 `1pctl status`、`1pctl user-info`、页面登录与回滚。
