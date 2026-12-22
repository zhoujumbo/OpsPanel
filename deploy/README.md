# deploy — 本地源码打包与离线/在线部署

本目录把 **1Panel 官方 v2 的安装包 / 安装脚本实现** 与 **OpsPanel 本地源码构建** 打通：从当前仓库编译前端、Core、Agent，产出与官方同布局的离线安装包，并支持本地/自建源在线安装与升级。

脚本规则见 [AGENTS.md](AGENTS.md)，根项目硬约束见 [AGENTS.md](../AGENTS.md)。

## 目录

```text
deploy/
├── VERSION                         当前打包版本（默认 v2.6.1）
├── build.sh                        本地源码 -> 离线安装包 + checksums.txt（可选生成在线 repo）
├── quick_start.sh                  在线安装器：下载/校验/解压/委托 install.sh
├── package/
│   ├── install.sh                  离线包安装脚本（基于官方 v2.6.1，扩展 --force 与离线健壮性）
│   ├── upgrade.sh                  离线包升级脚本（备份、替换、重启、失败回滚）
│   ├── 1pctl                       控制脚本模板（由 build.sh 写入 ORIGINAL_VERSION）
│   ├── 1panel-core.service         与官方包一致的根目录 systemd 单元
│   ├── 1panel-agent.service
│   ├── initscript/                 systemd / sysvinit / OpenRC / procd 四套服务脚本
│   └── lang/{zh,en}.sh             安装、1pctl、升级提示文案（项目仅支持 zh/en）
├── docs/
│   ├── online-install.md           官方在线安装资料记录 + 本地 quick_start/在线升级实现
│   └── offline-install.md          官方离线安装资料记录 + 本地打包/安装/升级实现
└── AGENTS.md                       本目录开发约束与运行时契约
```

> 官方资料抓取时间：2026-12-22。官方文档：<https://docs.fit2cloud.com/1panel/installation/online-installation>（在线）与 <https://docs.fit2cloud.com/1panel/installation/enterprise-installation>（离线）。同时对照了官方 `v2.6.1` linux-amd64 发行包内的 `install.sh`、`1pctl`、`initscript/`、`lang/` 与 `1panel-core.service`。

## 快速开始

所有脚本面向 Bash（Linux / macOS / WSL；目标运行环境为 Linux）。没有可执行权限时用 `bash <script>` 调用。

### 1. 从本地源码编译离线安装包

```bash
# 默认: 读取 deploy/VERSION，按本机架构，内嵌 mode=stable，输出 build/deploy/
bash deploy/build.sh

# 明确指定版本与架构
bash deploy/build.sh --version v2.6.1 --arch amd64

# 需要完全离线的运行配置 + 复用已构建前端 + 打包应用商店离线包
SKIP_FRONTEND=1 bash deploy/build.sh --arch amd64 --offline --appstore /path/to/appstore.tar.gz

# 生成可供 quick_start.sh 使用的在线安装目录 build/deploy/repo
bash deploy/build.sh --arch amd64 --repo
```

等价 Makefile 目标：

```bash
make deploy_package                 # deploy/build.sh
make deploy_package_no_frontend     # SKIP_FRONTEND=1 deploy/build.sh
make deploy_repo                    # PUBLISH_REPO=true deploy/build.sh
make deploy_clean                   # 删除 build/deploy
```

产物：

```text
build/deploy/
├── 1panel-<version>-linux-<arch>.tar.gz
├── checksums.txt
└── repo/                             # 仅 --repo / PUBLISH_REPO=true
    └── <channel>/
        ├── latest
        └── <version>/release/
            ├── 1panel-<version>-linux-<arch>.tar.gz
            └── checksums.txt
```

`build/cache/GeoIP.mmdb` 为构建缓存（不入库），可用 `--geoip` / `GEOIP_PATH` 指定本地文件。

### 2. 离线安装（目标 Linux 主机，root）

```bash
# 在目标机
cp build/deploy/1panel-v2.6.1-linux-amd64.tar.gz /tmp/
cd /tmp
tar zxvf 1panel-v2.6.1-linux-amd64.tar.gz
cd 1panel-v2.6.1-linux-amd64

# 交互式
/bin/bash install.sh

# 非交互式（参数与官方一致）
PANEL_NON_INTERACTIVE=true \
PANEL_LANG=zh \
PANEL_INSTALL_DIR=/opt \
PANEL_PORT=18080 \
PANEL_ENTRANCE=panelEntrance \
PANEL_USERNAME=panelAdmin \
PANEL_PASSWORD='ChangeMe_123456' \
/bin/bash install.sh
```

### 3. 在线安装（本地源码构建的在线源 / 官方源 / 本地包）

```bash
# 场景 A：本地 tarball（仍会走 quick_start 的校验、解压、edition 写入流程）
PANEL_PACKAGE_FILE=/path/to/1panel-v2.6.1-linux-amd64.tar.gz \
  bash deploy/quick_start.sh --non-interactive --lang zh --port 18080 --password 'ChangeMe_123456'

# 场景 B：自建在线源（先 bash deploy/build.sh --repo，在 build/deploy/repo 启 HTTP 服务）
cd build/deploy/repo && python3 -m http.server 8000 &
PANEL_PACKAGE_BASE_URL=http://<host>:8000 \
  bash deploy/quick_start.sh --non-interactive --lang zh --port 18080

# 场景 C：官方源（与官方 quick_start.sh 同样的下载地址结构，但强制校验 SHA-256）
INSTALL_MODE=stable bash deploy/quick_start.sh --non-interactive --lang zh
```

### 4. 离线升级（已有安装）

```bash
# 目标机解压新包后进入目录
cd /tmp/1panel-v2.6.2-linux-amd64
/bin/bash upgrade.sh          # 交互确认
/bin/bash upgrade.sh -y       # 非交互
```

升级会先停止服务、备份到 `${BASE_DIR}/1panel/tmp/upgrade/<new-version>/original`，替换二进制 / `1pctl` / `lang` / `GeoIP.mmdb` / 服务脚本后启动；任一步失败自动回滚并启动旧版本。

## 脚本参数速查

### `deploy/build.sh`

| 参数 / 环境变量 | 说明 |
|---|---|
| `--version <v>` / `PANEL_VERSION`、`VERSION` | 版本号，默认读取 `deploy/VERSION`；自动补 `v` 前缀 |
| `--arch <arch>` / `PANEL_ARCH`、`ARCH` | `amd64`、`arm64`、`armv7`、`ppc64le`、`s390x`、`riscv64`；默认按 `uname -m` |
| `--mode <stable|dev>` / `PANEL_BUILD_MODE` | 编译时写入内嵌 `conf/app.yaml` 的 `base.mode`，默认 `stable`；`dev` 保留源码默认值 |
| `--offline` / `PANEL_BUILD_OFFLINE` | 编译时写入 `base.is_offline: true`，关闭面板在线更新检查 |
| `--skip-frontend` / `SKIP_FRONTEND` | 复用 `core/cmd/server/web` 现有静态资源 |
| `--geoip <path>` / `GEOIP_PATH` | 使用本地 `GeoIP.mmdb` |
| `PANEL_GEOIP_URL` | GeoIP 下载地址，默认 `https://resource.fit2cloud.com/1panel/resource/geo/GeoIP.mmdb` |
| `--allow-missing-geoip` / `ALLOW_MISSING_GEOIP` | 允许不打入 GeoIP（首次启动 Core 会尝试在线补下载） |
| `--appstore <tar.gz>` / `APPSTORE_TAR` | 打入 `appstore.tar.gz`，安装时复制到 `${BASE_DIR}/1panel/resource/offline/` |
| `--docker-bundle <dir>` / `DOCKER_BUNDLE_DIR` | 打入官方离线 Docker 目录结构（`bin/`、`service/docker.service`、`conf/daemon.json`） |
| `--iptables-deb <dir>` / `IPTABLES_DEB_DIR` | 打入 `iptables-deb/`（Debian 11/12/13 离线 iptables） |
| `--output-dir <dir>` / `OUTPUT_DIR` | 输出目录，默认 `build/deploy` |
| `--repo` / `PUBLISH_REPO`、`--repo-channel <channel>` | 额外生成 `repo/` 在线安装布局，channel 默认 `stable`，可 `dev` |
| `--keep-work` / `KEEP_WORK` | 保留临时 staging 目录 |

### `deploy/quick_start.sh`

| 参数 / 环境变量 | 说明 |
|---|---|
| 位置参数 | 原样传给 `install.sh`，如 `--non-interactive`、`--lang zh`、`--port`、`--entrance`、`--force` |
| `INSTALL_MODE` | `stable`（默认）/ `dev`，对应 `<base>/<mode>/latest` |
| `PANEL_PACKAGE_BASE_URL` | 自建/官方源基址，默认 `https://resource.fit2cloud.com/1panel/package/v2` |
| `PANEL_VERSION` | 指定版本；缺省读 `<base>/<mode>/latest` |
| `PANEL_LATEST_URL` | 覆盖 latest 版本读取地址 |
| `PANEL_PACKAGE_URL` | 直接指定 tarball URL |
| `PANEL_CHECKSUM_URL` | 覆盖 `checksums.txt` 地址 |
| `PANEL_PACKAGE_SHA256` | 显式指定 SHA-256 |
| `PANEL_SKIP_CHECKSUM=1` | 跳过校验（不推荐） |
| `PANEL_PACKAGE_FILE` | 使用本地 tarball；若同目录有 `checksums.txt` 会自动校验 |
| `PANEL_ARCH` | 覆盖架构检测 |
| `PANEL_EDITION` | `cn`（默认）/ `intl`，写入解压目录 `.selected_edition` |
| `PANEL_WORK_DIR` | 下载/解压工作目录，默认当前目录 |

### `install.sh` / `upgrade.sh`

`install.sh` 完整参数与行为见 [docs/offline-install.md](docs/offline-install.md)；`upgrade.sh` 支持 `-y/--yes/--non-interactive`、`--help`，多出 `--force` 用于覆盖重装（保留已有数据目录并由 Core `CHANGE_USER_INFO=use_existing` 同步入口/账号参数）。

> 使用 `--force` 覆盖重装已有自定义安装目录的实例时，请同时传入 `--install-dir <原 BASE_DIR>`，否则默认 `/opt` 不会命中原数据目录；正常版本升级请优先用 `upgrade.sh`。

## SDD 规格（本目录工具链）

### 目标 / 非目标

- **目标**：从本地源码可重复编译出 Linux 安装包；离线安装、离线升级、在线安装、在线目录生成可执行；运行时契约与 Core/Agent 现有代码一致。
- **非目标**：不实现企业版 `xpack/enterprise` 能力；不修改 Core/Agent 业务代码；不接入官方遥测 `installation-log.sh`；不发布商业离线包。

### 入口

- 构建：`bash deploy/build.sh` / `make deploy_package`。
- 在线安装：`bash deploy/quick_start.sh [install.sh options]`。
- 离线安装/升级：安装包内 `/bin/bash install.sh [options]`、`/bin/bash upgrade.sh [-y]`。
- 运行入口：systemd `1panel-core.service` / `1panel-agent.service`（非 systemd 机器走 `initscript/`），Core HTTP 默认 `9999` 或安装指定端口，Agent master Unix Socket `/etc/1panel/agent.sock`。

### 请求 / 参数

- 构建与在线安装参数见上表；安装参数与官方文档对齐：
  `PANEL_NON_INTERACTIVE`、`PANEL_LANG`（仅 `en`/`zh`）、`PANEL_INSTALL_DIR`、`PANEL_PORT`、`PANEL_ENTRANCE`、`PANEL_USERNAME`、`PANEL_PASSWORD`、`PANEL_INSTALL_DOCKER`、`PANEL_DOCKER_MODE`、`PANEL_CONFIGURE_ACCELERATOR`、`PANEL_REPLACE_DAEMON_JSON`；本地扩展 `PANEL_FORCE` / `--force`。
- 校验规则与官方一致：入口/用户名为 3-30 位字母数字下划线；密码 8-30 位字母数字及 `_!@#$%*,.?`；端口 1-65535；安装目录必须绝对路径。

### 权限

- `install.sh`、`upgrade.sh` 必须 root 运行（写 `/usr/local/bin`、`/usr/bin`、`/etc/systemd/system` 或 `/etc/init.d`、`/etc/1panel`、`${BASE_DIR}`）。
- `quick_start.sh` 自身只写工作目录；`install.sh` 由它调用后才需要 root。
- 不把明文密码写入仓库；安装日志与安装完成后的 `1pctl` 会脱敏 `ORIGINAL_PASSWORD`。

### 数据与文件

- 安装后契约路径：`/usr/local/bin/{1pctl,1panel-core,1panel-agent,lang/}`、`/usr/bin/{1pctl,1panel,1panel-core,1panel-agent}`、`${BASE_DIR}/1panel/{db,geo,log,apps,resource,tmp}`、`/etc/1panel/agent.sock`。
- 备份/回滚目录：`${BASE_DIR}/1panel/tmp/upgrade/<new-version>/original`，与 `core/app/service/upgrade.go` 及 `core/cmd/server/cmd/restore.go` 的目录约定对齐。
- 构建产物只写 `build/deploy/`、`build/cache/`；编译期间临时修改的 `conf/app.yaml` 在退出时恢复（`trap`）。

### 副作用

- 安装：写系统目录、注册/启动 systemd 或 init 服务；按需打开 firewalld/ufw 端口；非交互默认不安装 Docker，显式 `PANEL_INSTALL_DOCKER=y` 才执行 Docker 安装（离线 `docker/` 或在线脚本）。
- 升级：停止 `1panel-core` / `1panel-agent`，备份，替换文件，自启服务，重启；失败回滚。
- 构建：`prepare.sh` 会下载/缓存 `1panel-kvm-{amd64,arm64}` 供 Agent 嵌入；`GeoIP.mmdb` 默认下载并缓存；`npm run build:pro` 覆盖 `core/cmd/server/web`（已 gitignore）。

### 失败与回滚

- `build.sh`：任一步失败非 0 退出；`trap cleanup` 恢复内嵌配置并清理临时目录（`--keep-work` 保留）。
- `quick_start.sh`：下载失败、SHA-256 不匹配、包结构异常均非 0 退出，不执行安装。
- `upgrade.sh`：停止服务后开始备份；任一步失败进入 `rollback()` 恢复二进制、`1pctl`、`lang`、`GeoIP.mmdb`、服务脚本、DB 与 `resource/initscript`，并启动旧服务；失败退出码非 0。
- `install.sh`：校验失败、缺文件、服务启动 5 次重试失败退出非 0；已安装且未 `--force` 时提示用 `upgrade.sh`。

### i18n 与日志

- 仅 `zh` / `en`，文案在 `deploy/package/lang/{zh,en}.sh`；新增提示 key 两侧同步。
- `install.sh` 写包目录 `install.log`，完成时脱敏密码；`quick_start.sh` 不调用官方 `installation-log.sh`，无遥测。
- 构建不使用 `.selected_language`；安装时由 `--lang` / `PANEL_LANG` 或交互写入。

### 验收步骤

1. `bash -n deploy/build.sh deploy/quick_start.sh deploy/package/install.sh deploy/package/upgrade.sh deploy/package/1pctl deploy/package/lang/*.sh` 无报错。
2. `bash deploy/build.sh --arch amd64` 产出 `build/deploy/1panel-v<version>-linux-amd64.tar.gz` 与 `checksums.txt`；`tar -tzf` 包含 `1panel-core`、`1panel-agent`、`1pctl`、`install.sh`、`upgrade.sh`、`GeoIP.mmdb`、`initscript/`、`lang/`、根 service 文件。
3. 安装后 `1pctl status` 两个服务均运行；`/etc/1panel/agent.sock` 存在；`1pctl user-info` 可返回入口/用户；浏览器登录后部分 `/api/v2/**` 请求经 Core 反代至 Agent 成功。
4. `bash deploy/quick_start.sh --help` 与 `PANEL_PACKAGE_FILE=<tar> bash deploy/quick_start.sh --non-interactive ...` 可完成安装；`checksums.txt` 不匹配时拒绝安装。
5. 解压新版本包执行 `upgrade.sh -y` 后版本变化且数据保留；人为破坏替换步骤后可观察备份回滚到旧版本。

## 与源码的契约位置

| 文件 | 读取/依赖的部署契约 |
|---|---|
| `core/init/viper/viper.go` | `mode=dev` 且存在 `/opt/1panel/conf/app.yaml` 读外部文件，否则从 `/usr/local/bin/1pctl` 读取 `BASE_DIR`、`ORIGINAL_PORT`、`ORIGINAL_VERSION`、`ORIGINAL_USERNAME`、`ORIGINAL_PASSWORD`、`ORIGINAL_ENTRANCE`、`LANGUAGE`、`PANEL_EDITION`、`CHANGE_USER_INFO` |
| `agent/init/viper/viper.go`、`agent/utils/xpack/helper/multi_node.go` | Agent 通过 `ctl_conf.Load("BASE_DIR"/"ORIGINAL_VERSION")` 获取安装目录与版本 |
| `core/init/migration/migrations/init.go` | 首次迁移写入用户/密码，并将 `1pctl` 的 `ORIGINAL_PASSWORD` 脱敏为 `**********` |
| `core/init/hook/hook.go` | `CHANGE_USER_INFO=use_existing` 时用 `ORIGINAL_*` 更新面板设置并清除该行、脱敏密码 |
| `core/utils/controller/controller.go` | 服务名识别：systemd `1panel-core.service`/`1panel-agent.service`，非 systemd `/etc/init.d/1panel-*`；`SelectInitScript` 按 systemd/openrc/sysvinit(procd/init) 选择 `initscript/` 文件名 |
| `core/app/service/upgrade.go` | 在线升级下载 `1panel-<v>-linux-<arch>.tar.gz`，读取包内 `1panel-core`、`1panel-agent`、`1pctl`、`lang/`、`GeoIP.mmdb`、`initscript/`；备份布局 `tmp/upgrade/<v>/original` |
| `core/cmd/server/cmd/restore.go` | `1pctl restore` 从 `tmp/upgrade/<v>/original` 还原二进制、`1pctl`、`lang`、`GeoIP.mmdb`、服务脚本、`db` |
| `core/init/geo/lang.go` | `/usr/local/bin/lang/zh.sh` 与 `${BASE_DIR}/1panel/geo/GeoIP.mmdb` 缺失时尝试在线补下载 |
| `core/cmd/server/web/web.go` | Core 通过 `//go:embed` 嵌入前端 `index.html`、`assets`、`favicon.png`、`static/*`；因此打包前必须构建前端 |
| `agent/utils/vm/helper/embedded_*.go` | Agent 通过 `//go:embed bin/1panel-kvm-<arch>` 嵌入 VM helper；打包前需 `agent/utils/vm/helper/prepare.sh` |

更详细的官方实现记录见：

- [docs/online-install.md](docs/online-install.md)
- [docs/offline-install.md](docs/offline-install.md)
