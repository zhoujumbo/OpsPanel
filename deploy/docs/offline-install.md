# 离线安装（官方资料记录与本地源码打包实现）

> 官方来源：<https://docs.fit2cloud.com/1panel/installation/enterprise-installation>（页面标题《1Panel 离线安装》）  
> 同时对照了官方 `v2.6.1` linux-amd64 离线发行包（`1panel-v2.6.1-linux-amd64.tar.gz`）的实际文件内容与包内 `install.sh` / `1pctl` / `initscript/` / `lang/`。  
> 记录时间：2026-12-22。

## 1. 官方离线安装说明（文档原文要点）

- 官方离线安装包已集成**企业版核心功能**；安装完成后可免费体验 7 天企业版全功能，试用期结束后需在登录页手动恢复社区版。
- 环境要求：
  - 操作系统：主流 Linux 发行版（基于 Debian / RedHat，包括国产操作系统）。
  - 架构：`x86_64`、`aarch64`、`armv7l`、`ppc64le`、`s390x`、`riscv64`。
  - 内存：建议可用内存 1GB 以上。
  - 浏览器：Chrome、Firefox、IE 10+、Edge 等现代浏览器。
- 下载：官方企业版离线包提供 `x86_64`（amd64）架构，从 FIT2CLOUD 开源社区下载页（`https://community.fit2cloud.com/#/products/1panel/downloads`）获取；该包用于首次安装和后续升级。
- 安装步骤（官方原文）：

  ```bash
  cd /tmp
  # 解压离线包（1panel-v2.5.1-linux-amd64.tar.gz 为示例文件名，请替换为实际名称）
  tar zxvf 1panel-v2.5.1-linux-amd64.tar.gz
  # 进入解压目录（请按实际包名替换目录名）
  cd 1panel-v2.5.1-linux-amd64
  # 执行安装脚本
  /bin/bash install.sh
  ```

- 升级步骤（官方原文）：

  ```bash
  cd /tmp
  tar zxvf 1panel-v2.5.1-linux-amd64.tar.gz
  cd 1panel-v2.5.1-linux-amd64
  /bin/bash upgrade.sh
  ```

  > 实测 `v2.6.1` 社区 linux-amd64 离线包内只有 `install.sh`，没有 `upgrade.sh`；升级可由面板内【检查更新】或 `1pctl restore`/替换二进制完成。本仓库 `deploy/package/upgrade.sh` 按官方文档口径补齐了离线包内 `upgrade.sh`。

- 恢复社区版（官方文档说明）：
  1. 打开 1Panel 登录页，点击右上角「恢复社区版」，选择在线恢复或离线恢复。
  2. 离线恢复需准备**社区版官方安装包**（版本不低于当前企业版），在弹窗中复制下载链接下载。
  3. 上传到服务器 `/opt/1panel/tmp/community-restore`（目录不存在先创建），点确认。
  4. 切换完成后使用切换前的企业版超级管理员账号登录；切换会清除企业版专属数据，基础功能可继续使用。
  5. 警告：**不要放入企业版离线包**；放错后切换仍会执行完成，但面板仍是企业版，再次登录回到许可证页面，账号可能被改成 `username`、密码 `password`。如已被改，执行 `1pctl update username` 与 `1pctl update password` 重新设置。

> 当前仓库为社区基线源码（内嵌 `is_enterprise: false`），`deploy/build.sh` 只编译社区能力，不包含 `xpack/`、`enterprise/` 与 7 天试用逻辑。官方离线包的“企业版试用”仅作为资料记录。

## 2. 官方离线包结构（`v2.6.1` linux-amd64 实测）

```text
1panel-v2.6.1-linux-amd64/
├── 1panel-core                      # 控制面二进制（前端 embed），约 86MB
├── 1panel-agent                     # 节点面二进制（内嵌 KVM helper），约 102MB
├── 1pctl                            # 控制脚本 + 安装参数变量
├── install.sh                       # 安装脚本，约 45KB
├── GeoIP.mmdb                       # IP 归属地库，约 19MB
├── 1panel-core.service              # 根目录 service 文件（与 initscript 内相同）
├── 1panel-agent.service
├── lang/
│   ├── en.sh / zh.sh / fa.sh / pt-BR.sh / ru.sh
└── initscript/
    ├── 1panel-core.service / .init / .openrc / .procd
    └── 1panel-agent.service / .init / .openrc / .procd
```

`install.sh` 额外支持但社区离线包默认未包含的可选目录/文件：

| 路径 | 作用 |
|---|---|
| `appstore.tar.gz` | 离线应用商店包，安装时复制到 `${BASE_DIR}/1panel/resource/offline/` |
| `docker/bin/*`、`docker/service/docker.service`、`docker/conf/daemon.json` | 离线 Docker 二进制、systemd 单元、默认 daemon.json；`PANEL_DOCKER_MODE=builtin` 或 `auto` 时使用 |
| `iptables-deb/debian{11,12,13}/*.deb` | Debian 11/12/13 离线 iptables 包（安装离线 Docker 前执行） |

## 3. 安装后运行时布局

默认 `BASE_DIR=/opt`：

| 路径 | 来源 / 用途 |
|---|---|
| `/usr/local/bin/1panel-core`、`/usr/local/bin/1panel-agent`、`/usr/local/bin/1pctl` | 安装脚本复制自安装包并 `chmod +x` |
| `/usr/bin/1panel` | 指向 `/usr/local/bin/1panel-core`（Core 的 Cobra 命令入口） |
| `/usr/bin/1panel-core`、`/usr/bin/1panel-agent`、`/usr/bin/1pctl` | 符号链接（systemd unit 的 `ExecStart` 使用 `/usr/bin/1panel-*`） |
| `/usr/local/bin/lang/<lang>.sh` | 安装、`1pctl` 的文案与提示变量 |
| `/etc/systemd/system/1panel-core.service`、`1panel-agent.service` | systemd 下注册的服务；非 systemd 机器为 `/etc/init.d/1panel-{core,agent}` |
| `/etc/1panel/agent.sock` | Agent master Unix Socket（目录 `0700`、socket `0600`，由 Agent 启动时创建） |
| `${BASE_DIR}/1panel/geo/GeoIP.mmdb` | GeoIP 数据库 |
| `${BASE_DIR}/1panel/db/{core,agent,task,monitor,gpu_monitor,alert}.db` | SQLite 数据库（首次启动由 Core/Agent 创建并迁移） |
| `${BASE_DIR}/1panel/{log,apps,resource,tmp}` 等 | 日志、应用、应用商店资源、临时目录；`resource/initscript/` 保存服务脚本供升级/恢复使用 |
| `${BASE_DIR}/1panel/resource/offline/` | 离线应用商店包落地目录 |

### 3.1 `1pctl` 变量契约

安装脚本会把模板中的变量替换为实际值：

| 变量 | 默认模板值 | 运行时读取方 | 说明 |
|---|---|---|---|
| `BASE_DIR` | `directory` | Core `init/viper`、Agent `utils/ctl_conf`/`xpack` | 安装根，数据目录 `${BASE_DIR}/1panel` |
| `ORIGINAL_PORT` | `port` | Core `init/viper`、`hook` | 面板端口（实际运行端口还会被 `core.db` 的 `ServerPort` 设置覆盖） |
| `ORIGINAL_VERSION` | 发行包版本 | Core `init/viper`/`hook`/`version`、Agent `viper` | 包版本；Core 启动时用它同步 `SystemVersion` |
| `ORIGINAL_ENTRANCE` | `entrance` | Core `init/viper`、`hook` | 安全入口 |
| `ORIGINAL_USERNAME` | `username` | Core `init/viper`、`hook` | 面板用户名 |
| `ORIGINAL_PASSWORD` | `password` | Core `init/viper`、`hook`、迁移 | 首次迁移后会被 Core 脱敏为 `**********` |
| `LANGUAGE` | `en` | Core `init/viper`、`1pctl` | 语言（本项目仅 `zh`/`en`） |
| `PANEL_EDITION` | `cn` | Core `init/viper` | `cn` 或 `intl` |
| `CHANGE_USER_INFO`（可选） | 无 | Core `init/hook` | 安装覆盖已有库时写 `use_existing`，启动时用 `ORIGINAL_*` 覆盖面板设置后删除该行 |

关键源码位置：`core/init/viper/viper.go`、`agent/init/viper/viper.go`、`core/utils/ctl_conf/ctl_conf.go`、`agent/utils/ctl_conf/ctl_conf.go`、`core/init/migration/migrations/init.go`、`core/init/hook/hook.go`、`core/cmd/server/cmd/*`、`core/app/service/upgrade.go`。

## 4. `install.sh` 行为记录

以下按官方 `v2.6.1` 包内 `install.sh` 整理；本仓库 `deploy/package/install.sh` 保留该流程并做了标注的本地增强。

### 4.1 参数、语言与日志

- 支持环境变量 + 命令行参数（两套同名映射）：`--non-interactive|-y`、`--lang`、`--install-dir`、`--port`、`--entrance`、`--username`、`--password`、`--install-docker`、`--docker-mode`、`--configure-accelerator`、`--replace-daemon-json`、`-h|--help`。支持 `--key value` 与 `--key=value` 两种写法。
- 布尔值归一：`true/TRUE/1/y/yes...` 与 `n/no/false/0`；非法的 y/n 直接报错退出。
- 语言：优先 `PANEL_LANG` / `--lang`（写 `.selected_language`）；否则读 `.selected_language`；非交互未指定时按 edition 选 `zh`（cn）或 `en`（非 cn）；交互式从 `lang/*.sh` 加载文案并写入选择。
- 版本标识：读包目录 `.selected_edition`，缺省 `cn`。
- 日志：`install.log` 写入包目录；`log()` 按文案包含「运行 root / 成功 / 忽略跳过」等关键字着色；最终输出密码处把 `install.log` 中密码脱敏为 `**********`。
- **本地增强**：仅支持 `en`、`zh`；`--force`/`-f`/`PANEL_FORCE` 允许覆盖重装（否则与官方一致提示已安装；本地版提示改用 `upgrade.sh`）。

### 4.2 主流程（`main`）

```text
Check_Root -> Prepare_System -> Set_Dir -> Install_Docker -> Set_Port
-> Set_Firewall -> Set_Entrance -> Set_Username -> Set_Password
-> Init_Panel -> Install_AppStore -> Get_Ip -> Check_Ready -> Show_Result
```

1. **Check_Root**：`EUID != 0` 退出。
2. **Prepare_System**：检查 `which 1panel`；本地版同时检查 `/usr/local/bin/1panel-core`、`/usr/local/bin/1pctl`。
3. **Set_Dir**：
   - 指定 `PANEL_INSTALL_DIR`/`--install-dir` 时必须为绝对路径且不含换行，不存在则 `mkdir -p`；
   - 非交互默认 `/opt`；交互式 `read -t 120 -p` 超时或空使用 `/opt`；
   - 如果 `${PANEL_BASE_DIR}/1panel/db/core.db` 已存在，设置 `USE_EXISTING=true`。
4. **Install_Docker**：
   - 已安装 Docker：执行 `systemctl start docker && systemctl status docker`（或 `service dockerd start && status`）判断运行状态；低于 20.x 提示升级；主版本 `<20` 提示；非交互仅在显式传了 `--configure-accelerator` 时配置加速；交互式且 `ipinfo.io/country == CN` 时询问配置加速。
   - 未安装 Docker：询问/按 `PANEL_INSTALL_DOCKER` 决定是否安装（非交互默认 `n`）。
     - 若包内存在 `docker/` 且模式 `builtin` 或 `auto`（非交互/显式配置时默认用内置）调用 `Install_Docker_Offline`：按需先装 `iptables-deb`（Debian 11/12/13），复制 `docker/bin/*` 到 `/usr/bin/`、`docker/service/docker.service` 到 `/etc/systemd/system/`、`docker/conf/daemon.json` 到 `/etc/docker/daemon.json`，`systemctl enable/daemon-reload/start docker` 并校验 `docker version`。
     - 若模式 `builtin` 但包里没有 `docker/`：安装失败退出。
     - 否则在线安装：OpenWrt 用 `opkg`；中国 IP 选择阿里云/腾讯/网易/教育网 docker-ce 源 + 多个 `get.docker.com` 镜像脚本（含 jsdelivr/raw.githubusercontent），失败后提示 `linuxmirrors.cn`；非中国 IP 用 `https://download.docker.com` + `get.docker.com`。安装后 `systemctl enable/start docker`、按需配置加速。
   - 镜像加速：默认列表 `https://docker.1panel.live`、`https://hub.1panel.dev`、`https://docker.1ms.run`；若可 ping 通腾讯内网镜像则改用 `mirror.ccs.tencentyun.com`；`/etc/docker/daemon.json` 已存在时备份为 `/etc/docker/daemon.json.1panel_bak`，询问是否替换（非交互默认 `n`）；写入后提示/重启 Docker。
5. **Set_Port**：默认随机 `expr $RANDOM % 55535 + 10000`；校验 `^[1-9][0-9]{0,4}$` 且 `<=65535`；通过 `netstat -tlun` / `ss -tlun` / `lsof -i` 检查占用；非交互被占用最多重试 10 次随机端口（显式传端口被占用则退出）。
6. **Set_Entrance / Set_Username / Set_Password**：
   - 默认值均取 `/dev/urandom | head -n 16 | md5sum | head -c 10`（10 位）；
   - 安全入口/用户名：`^[a-zA-Z0-9_]{3,30}$`；
   - 密码：`^[a-zA-Z0-9_!@#$%*,.?]{8,30}$`，交互式支持 `stty cbreak -echo` 隐藏输入；
   - 非法值：显式传参或非交互直接退出，交互式重新输入。
7. **Set_Firewall**：检测到 `firewall-cmd`（firewalld active 或能启动成功）则 `firewall-cmd --zone=public --add-port=<port>/tcp --permanent && --reload`；检测到 `ufw`（active 或能启动成功）则 `ufw allow <port>/tcp && ufw reload`；否则跳过。
8. **Init_Panel / install_and_configure / init_configure**：
   - `init_configure`：复制 `1panel-core`、`1panel-agent`、`1pctl` 到 `/usr/local/bin` 并 `chmod +x`；在 `/usr/bin` 建立 `1panel`、`1panel-core`、`1panel-agent`、`1pctl` 链接；用 `sed` 将 `BASE_DIR`、`ORIGINAL_PORT`、`ORIGINAL_USERNAME`、`ORIGINAL_PASSWORD`、`ORIGINAL_ENTRANCE`、`LANGUAGE`、`PANEL_EDITION` 写入 `/usr/local/bin/1pctl`；若 `USE_EXISTING=true` 追加/更新 `CHANGE_USER_INFO=use_existing`；替换 `${RUN_BASE_DIR}/geo/GeoIP.mmdb`；`cp -r ./lang /usr/local/bin`。
   - `install_and_configure`：
     - `systemctl` 可用：复制 `initscript/1panel-core.service`、`1panel-agent.service` 到 `/etc/systemd/system`，`systemctl enable` 两个服务，`daemon-reload`，启动 `1panel-core`、`1panel-agent`；
     - 否则按 `/etc/rc.common`（procd）、`/sbin/openrc-run`（OpenRC）、其他（sysvinit）复制对应 `initscript/*` 到 `/etc/init.d/1panel-{core,agent}`，`chmod +x`，enable（`/etc/init.d/... enable` 或 `rc-update add ... default`），启动。
   - 若 `USE_EXISTING=false`，安装前 `rm -rf ${RUN_BASE_DIR}/*` 清空数据目录；`USE_EXISTING=true` 则保留数据。
   - 最多尝试 5 次检查服务状态（systemd `systemctl status` 含 Active running；opkg/init 用 `/etc/init.d`；其他 `service status`），失败退出，成功则创建 `${RUN_BASE_DIR}/resource` 并 `cp -r ./initscript` 到 `resource/`。
9. **Install_AppStore**：存在 `appstore.tar.gz` 则创建 `${RUN_BASE_DIR}/resource/offline/` 并复制。
10. **Get_Ip**：`ip route get 8.8.8.8` 取出口网卡；`curl -s https://api64.ipify.org` 取公网 IP；pppoe/opkg 分支特殊处理；无公网 IP 显示 `N/A`；公网 IPv6 加 `[]` 并执行 `1pctl listen-ip ipv6`。
11. **Check_Ready**：最多 30 次、每 2 秒等 `ss`/`netstat` 检查端口监听；若 `/etc/1panel/agent.sock` 不存在则 `/usr/local/bin/1pctl restart`；首次安装（`USE_EXISTING=false`）把 `1pctl` 中 `ORIGINAL_PASSWORD` 脱敏为 `**********`。
12. **Show_Result**：输出内外网访问地址、用户名、密码、官网/文档/仓库/社区、云安全组提示，并脱敏 `install.log` 中密码。

### 4.3 `install.sh` 本地版增强

- `--force` 覆盖重装：跳过“已安装”退出；若目标数据目录已有 `core.db` 则保留数据并通过 `CHANGE_USER_INFO=use_existing` 在 Core 启动时同步新的入口/账号/端口/语言到数据库（与官方 `USE_EXISTING` 语义一致）。已有实例使用自定义目录时需同时传 `--install-dir <原 BASE_DIR>`。
- 安装前校验包内必需文件 `./1panel-core`、`./1panel-agent`、`./1pctl`、`./initscript`、`./lang` 存在。
- 使用 `cp -f` + `chmod` 与 `ln -sf`，兼容精简系统，重复覆盖安装/升级时链接更可靠；`lang` 复制改为先建目录再 `cp -f`，避免嵌套目录残留。
- `GeoIP.mmdb` 可选：包内缺失时警告而不中断（Core 启动时若在线会尝试补下载）。
- `Get_Ip` 所有 `ip`/`curl` 调用加超时/错误处理与 `hostname -I` 回退，内网离线环境不会卡住。
- `Check_Ready` 增加 `lsof` 回退；`clear` 仅在交互终端执行；语言仅保留 `zh`/`en`，与项目 `docs/TRANSLATION.md` 一致。

## 5. 本地源码离线打包：`deploy/build.sh`

### 5.1 前置条件

- Linux / macOS / WSL 的 Bash 3.2+（脚本按 POSIX 风格编写，避免 bash 4 专属语法）。
- Go：版本满足 `core/go.mod`、`agent/go.mod`（当前声明 `go 1.27.3`），`CGO_ENABLED=0` 可交叉编译。
- Node.js 20+ 与 npm（构建前端；`--skip-frontend` 可跳过，但需已有 `core/cmd/server/web/index.html` 与 `assets/`）。
- `curl`、`tar`、`sha256sum` 或 `shasum`；Agent `prepare.sh` 需要 `curl` 下载 `1panel-kvm-{amd64,arm64}`（缺文件时编译 `//go:embed` 会失败）。

### 5.2 构建步骤

1. **前端**：在 `frontend/` 中 `node_modules` 不存在时先 `npm install`，再 `npm run build:pro`；输出到 `core/cmd/server/web/`（Vite `outDir: '../core/cmd/server/web'`，Core 通过 `//go:embed` 打包）。
2. **Agent VM helper**：执行 `agent/utils/vm/helper/prepare.sh`，为 `amd64`/`arm64` 准备 `agent/utils/vm/helper/bin/1panel-kvm-*` 供 Agent `//go:embed`（已存在则跳过下载）。
3. **内嵌配置临时调整**：
   - 默认把 `core/cmd/server/conf/app.yaml` 与 `agent/cmd/server/conf/app.yaml` 的 `base.mode` 改为 `stable`（官方发行二进制内嵌即 `mode: stable`；源码默认 `dev`）；
   - `--offline` / `PANEL_BUILD_OFFLINE=true` 同时把 `base.is_offline` 改为 `true`；
   - 使用 `awk` 临时改写并备份原文件，`trap cleanup EXIT` 在成功、失败或中断时恢复；`--keep-work` 可保留 staging 目录排查。
4. **编译**：
   ```bash
   CGO_ENABLED=0 GOOS=linux GOARCH=<goarch> [GOARM=7] \
     go build -buildvcs=false -trimpath -ldflags '-s -w' -o <stage>/1panel-core ./cmd/server
   CGO_ENABLED=0 GOOS=linux GOARCH=<goarch> [GOARM=7] \
     go build -buildvcs=false -trimpath -ldflags '-s -w' -o <stage>/1panel-agent ./cmd/server
   ```
   架构映射：`amd64` -> `amd64`；`arm64` -> `arm64`；`armv7` -> `arm` + `GOARM=7`；`ppc64le` -> `ppc64le`；`s390x` -> `s390x`；`riscv64` -> `riscv64`。
5. **组装包目录** `1panel-<version>-linux-<arch>/`：
   - 复制 `deploy/package/` 下 `install.sh`、`upgrade.sh`、`1pctl`、根 service 文件、`initscript/`、`lang/`；
   - `1pctl` 中 `ORIGINAL_VERSION` 替换为 `--version` / `deploy/VERSION`；
   - GeoIP：优先 `--geoip`/`GEOIP_PATH`；否则使用 `build/cache/GeoIP.mmdb`；缓存缺失时从 `PANEL_GEOIP_URL`（默认 `https://resource.fit2cloud.com/1panel/resource/geo/GeoIP.mmdb`）下载；失败则要求传入本地文件或显式 `ALLOW_MISSING_GEOIP=true`；
   - 可选复制 `APPSTORE_TAR` -> `appstore.tar.gz`；`DOCKER_BUNDLE_DIR` -> `docker/`；`IPTABLES_DEB_DIR` -> `iptables-deb/`。
6. **归档与校验**：`tar -C <stage> -czf build/deploy/1panel-<version>-linux-<arch>.tar.gz 1panel-<version>-linux-<arch>`；将 `<sha256>  <filename>` 写入/更新 `build/deploy/checksums.txt`（同目录其他架构行保留）。
7. **可选在线仓库布局**（`--repo` / `PUBLISH_REPO=true`）：
   ```text
   build/deploy/repo/<channel>/latest
   build/deploy/repo/<channel>/<version>/release/1panel-<version>-linux-<arch>.tar.gz
   build/deploy/repo/<channel>/<version>/release/checksums.txt   # 仅当前 tarball 一行
   ```
   默认 `channel=stable`，可用 `--repo-channel dev`。

### 5.3 与官方离线包的关系

- 文件名、顶层目录、关键文件与官方保持一致，便于复用 `quick_start.sh`、Core 在线升级逻辑与 `1pctl restore` 备份布局。
- 差异：
  - 社区版源码构建，无企业版代码与 7 天试用；
  - 仅 `zh`/`en` 语言脚本；
  - 默认内嵌 `mode=stable`（源码开发态为 `dev`），可用 `--mode dev` 保留；
  - 默认不包含 `docker/`、`iptables-deb/`、`appstore.tar.gz`，需通过参数注入；
  - 默认不打 UPX，若需要可对 `1panel-core`/`1panel-agent` 自行 `upx`（如根 Makefile `upx_bin`）；
  - 不发送任何遥测。
- 注意：`build.sh` 编译期间会暂时改写两个 `conf/app.yaml` 并在退出时恢复，请勿并发运行多个构建；`npm run build:pro` 会覆盖 `core/cmd/server/web`（已被 `.gitignore` 忽略）。

## 6. 本地源码离线安装与升级

### 6.1 安装

```bash
# 1) 在构建机编译
bash deploy/build.sh --arch amd64
# 产物: build/deploy/1panel-v2.6.1-linux-amd64.tar.gz

# 2) 上传到目标 Linux 主机 /tmp，root 执行
cd /tmp
tar zxvf 1panel-v2.6.1-linux-amd64.tar.gz
cd 1panel-v2.6.1-linux-amd64
/bin/bash install.sh
```

非交互安装（与官方参数一致；本项目新增 `--force`）：

```bash
PANEL_NON_INTERACTIVE=true \
PANEL_LANG=zh \
PANEL_INSTALL_DIR=/opt \
PANEL_PORT=18080 \
PANEL_ENTRANCE=panelEntrance \
PANEL_USERNAME=panelAdmin \
PANEL_PASSWORD='ChangeMe_123456' \
PANEL_INSTALL_DOCKER=n \
/bin/bash install.sh
```

安装后验证：

```bash
1pctl status
1pctl user-info
# 浏览器访问控制台
# 可执行 systemctl status 1panel-core 1panel-agent
```

卸载（来自 `1pctl`）：`1pctl uninstall`，可交互选择是否删除 `${BASE_DIR}/1panel` 数据目录。

### 6.2 离线升级 `upgrade.sh`

脚本位于包根（`deploy/package/upgrade.sh`，构建时打入 tarball）：

```bash
cd /tmp/1panel-v2.6.2-linux-amd64
/bin/bash upgrade.sh        # 交互确认
/bin/bash upgrade.sh -y     # 非交互，等价 PANEL_NON_INTERACTIVE=true
```

实现行为：

1. 从已安装 `/usr/local/bin/1pctl` 读取 `BASE_DIR`、`LANGUAGE`、`ORIGINAL_*`；升级包必须包含 `1panel-core`、`1panel-agent`、`1pctl`、`initscript/`、`lang/`。
2. 检测当前服务管理器：`systemctl` -> systemd；`/etc/rc.common` -> procd；`/sbin/openrc-run` -> OpenRC；其他 -> sysvinit。
3. 提示确认（`-y` 跳过），先停止 `1panel-core`、`1panel-agent`。
4. 备份到 `${BASE_DIR}/1panel/tmp/upgrade/<new-version>/original/`：
   - `1panel-core`、`1panel-agent`、`1pctl`、`lang/`、`db/`、`GeoIP.mmdb`；
   - `resource/initscript/` -> `resource-initscript/`；
   - systemd：`1panel-core.service`、`1panel-agent.service`；其他：`services/1panel-core`、`services/1panel-agent`（避免与二进制备份同名冲突）。
   - 该目录布局同时兼容 Core `UpgradeService` / `1pctl restore`（systemd 环境下）。
5. 替换：
   - 二进制复制并 `chmod 0755` 到 `/usr/local/bin`，刷新 `/usr/bin/{1panel,1panel-core,1panel-agent,1pctl}` 符号链接；
   - 以新包 `1pctl` 为模板，保留旧 `BASE_DIR`、`ORIGINAL_PORT`、`ORIGINAL_USERNAME`、`ORIGINAL_PASSWORD`、`ORIGINAL_ENTRANCE`、`LANGUAGE`、`PANEL_EDITION`，替换 `ORIGINAL_VERSION` 为新版本，并删除遗留 `CHANGE_USER_INFO` 行；
   - 复制 `lang/*.sh` 到 `/usr/local/bin/lang/`；复制 `GeoIP.mmdb`（包内存在时）；
   - 按服务管理器安装新的 `initscript` 脚本并重载/enable（systemd `daemon-reload`；OpenRC `rc-update add`；procd/sysvinit `enable`）；
   - 更新 `${BASE_DIR}/1panel/resource/initscript/`；若包含 `appstore.tar.gz` 复制到 `${BASE_DIR}/1panel/resource/offline/`。
6. 启动顺序：先 `1panel-agent` 再 `1panel-core`；最多 30 秒轮询 `服务 active + /etc/1panel/agent.sock 存在`；未就绪仅警告，由 `1pctl status` 复核。
7. **失败回滚**：任何受控步骤失败（含启动失败）调用 `rollback()`：停止服务、还原备份的二进制/`1pctl`/`lang`/DB/GeoIP/`resource/initscript`/服务脚本，重新启动旧服务，非 0 退出。备份阶段失败则直接重启旧服务。

### 6.3 回滚与恢复

- `upgrade.sh` 自动回滚见上。
- 面板在线升级后如需手动恢复：`1pctl restore`（读取 `core/cmd/server/cmd/restore.go` 的升级备份目录；仅备份存在时）。
- 升级前备份目录与 `core/app/service/upgrade.go` 的 `UpgradeBackupCopies` 清理逻辑兼容：保留份数由设置项 `UpgradeBackupCopies` 控制。

## 7. 失败与边界情况

| 场景 | 表现 |
|---|---|
| 非 root 执行 `install.sh` / `upgrade.sh` | 报错并非 0 退出 |
| 重复执行 `install.sh` 且无 `--force` | 输出已安装提示 + 使用 `upgrade.sh` 的提示，退出 1 |
| `--force` 覆盖安装且目标目录已有 `core.db` | 保留数据，写 `CHANGE_USER_INFO=use_existing` 同步新入口/账号/端口/版本/语言（Core 启动后该项被移除，`ORIGINAL_PASSWORD` 被脱敏） |
| 端口被占用且显式指定端口 | 退出 1；非交互随机端口最多重试 10 次 |
| 包内缺 `GeoIP.mmdb` | 安装继续但警告；Core 启动时如果不在离线环境会尝试从资源站下载 |
| `build.sh` 缺 Go / npm / tar | 立即报错非 0 退出 |
| `build.sh` 无网络下载 `GeoIP.mmdb` | 失败退出并提示 `--geoip` / `GEOIP_PATH` 或 `ALLOW_MISSING_GEOIP=true` |
| `quick_start.sh` 校验不通过 | 拒绝/删除下载包并退出非 0 |
| `upgrade.sh` 中途失败 | 自动回滚并启动旧版本，退出非 0 |
| 无 systemd 的旧发行版 | 使用 `initscript/*.init`（sysvinit）、`*.procd`（OpenWrt 系）或 `*.openrc`（Alpine/OpenRC） |

## 8. 验收清单（离线部署）

1. 构建机：`bash deploy/build.sh --arch amd64` 成功；`tar -tzf build/deploy/1panel-v2.6.1-linux-amd64.tar.gz` 顶层目录为 `1panel-v2.6.1-linux-amd64/`，包含 `1panel-core`、`1panel-agent`、`1pctl`、`install.sh`、`upgrade.sh`、`GeoIP.mmdb`、`lang/en.sh`、`lang/zh.sh`、`initscript/1panel-{core,agent}.{service,init,openrc,procd}`、根 `1panel-core.service`/`1panel-agent.service`；`build.sh` 退出后 `core/cmd/server/conf/app.yaml` 与 `agent/cmd/server/conf/app.yaml` 与构建前一致（`mode: dev` 未被保留修改）。
2. 目标机（root，无外网可运行）：解压后 `/bin/bash install.sh --non-interactive` 成功；`1pctl status` 两个服务均 `running`；`/etc/1panel/agent.sock` 存在；`/usr/local/bin/1pctl` 中 `ORIGINAL_PASSWORD` 为 `**********`。
3. 浏览器访问 `http://<IP>:<port>/<entrance>` 登录成功；面板内业务请求经 Core 正常代理到 Agent。
4. 使用更高版本包执行 `/bin/bash upgrade.sh -y`：备份目录生成、版本更新、数据表与登录账号保留、服务自动重启；故意替换失败时可自动回滚。
5. `bash deploy/quick_start.sh --help`、`PANEL_SKIP_CHECKSUM=1` 行为符合文档；`--offline` 构建产物中内嵌配置 `is_offline=true`（可用 `1pctl version`/源码检查确认）。
