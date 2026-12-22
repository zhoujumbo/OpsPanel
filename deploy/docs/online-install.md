# 在线安装（官方资料记录与本地实现）

> 官方来源：<https://docs.fit2cloud.com/1panel/installation/online-installation>  
> 同时抓取了官方在线安装入口脚本：`https://resource.fit2cloud.com/1panel/package/v2/quick_start.sh`，并对照官方 `v2.6.1` linux-amd64 发行包内的 `install.sh`、`1pctl`、`initscript/`、`lang/` 检查落地行为。  
> 记录时间：2026-12-22。

## 1. 官方环境要求

- 操作系统：主流 Linux 发行版（基于 Debian / RedHat，包括国产操作系统）。
- 服务器架构：`x86_64`（amd64）、`aarch64`（arm64）、`armv7l`（armv7）、`ppc64le`、`s390x`、`riscv64`。
- 内存：建议可用内存 1GB 以上。
- 浏览器：Chrome、Firefox、IE 10+、Edge 等现代浏览器。
- **可访问互联网**；内网环境推荐离线安装。

## 2. 官方安装命令

### 2.1 交互式安装

```bash
bash -c "$(curl -sSL https://resource.fit2cloud.com/1panel/package/v2/quick_start.sh)"
```

按命令行提示输入语言、安装目录、端口、安全入口、用户名、密码，按需决定是否安装 Docker / 配置镜像加速。

### 2.2 非交互式安装

```bash
# 如需由安装脚本自动安装 Docker，请显式开启
PANEL_NON_INTERACTIVE=true \
PANEL_LANG=zh \
PANEL_INSTALL_DIR=/opt \
PANEL_PORT=18080 \
PANEL_ENTRANCE=panelEntrance \
PANEL_USERNAME=panelAdmin \
PANEL_PASSWORD='ChangeMe_123456' \
PANEL_INSTALL_DOCKER=y \
PANEL_DOCKER_MODE=auto \
PANEL_CONFIGURE_ACCELERATOR=n \
PANEL_REPLACE_DAEMON_JSON=n \
bash -c "$(curl -sSL https://resource.fit2cloud.com/1panel/package/v2/quick_start.sh)"
```

也可以使用命令行参数（参数传给 `install.sh`）：

```bash
bash -c "$(curl -sSL https://resource.fit2cloud.com/1panel/package/v2/quick_start.sh)" -- \
  --non-interactive \
  --lang zh \
  --install-dir /opt \
  --port 18080 \
  --entrance panelEntrance \
  --username panelAdmin \
  --password 'ChangeMe_123456' \
  --install-docker y \
  --docker-mode auto \
  --configure-accelerator n \
  --replace-daemon-json n
```

> 注意：`bash -c "$(curl ...)" -- ...` 中的 `--` 是 `bash -c` 的 `$0` 占位参数，不会传入脚本；直接执行本地脚本文件时不要加这个 `--`。

### 2.3 官方非交互参数表

| 环境变量 | 命令行参数 | 说明 |
|---|---|---|
| `PANEL_NON_INTERACTIVE` | `--non-interactive`、`-y` | 启用非交互模式，可设为 `true`、`1`、`y`、`yes` |
| `PANEL_LANG` | `--lang` | 安装语言，官方支持 `en`、`zh`、`fa`、`pt-BR`、`ru`；本项目只保留 `en`、`zh` |
| `PANEL_INSTALL_DIR` | `--install-dir` | 安装目录，需绝对路径，默认 `/opt` |
| `PANEL_PORT` | `--port` | 面板端口，未设置时随机生成可用端口 |
| `PANEL_ENTRANCE` | `--entrance` | 安全入口，3-30 位字母、数字、下划线 |
| `PANEL_USERNAME` | `--username` | 面板用户名，3-30 位字母、数字、下划线 |
| `PANEL_PASSWORD` | `--password` | 面板密码，8-30 位字母、数字及 `_!@#$%*,.?` |
| `PANEL_INSTALL_DOCKER` | `--install-docker` | 是否安装 Docker，`y`/`n`；非交互默认 `n` |
| `PANEL_DOCKER_MODE` | `--docker-mode` | Docker 安装方式：`auto`、`builtin`、`online` |
| `PANEL_CONFIGURE_ACCELERATOR` | `--configure-accelerator` | 是否配置 Docker 镜像加速，`y`/`n`；非交互默认 `n` |
| `PANEL_REPLACE_DAEMON_JSON` | `--replace-daemon-json` | `/etc/docker/daemon.json` 已存在时是否替换，`y`/`n`；非交互默认 `n` |

官方说明要点：

- 生产环境必须替换示例端口、安全入口、用户名、密码。
- 非交互模式下未配置的参数使用默认值（安装目录 `/opt`、端口随机、安全入口/用户名/密码随机 10 位、Docker 与镜像加速默认不启用）。
- 环境变量只对当前命令生效，不写入系统环境。
- 建议优先用 `PANEL_PASSWORD` 传密码，避免出现在命令参数中。
- 安装成功后浏览器访问 `http://<IP>:<端口>/<安全入口>`；可执行 `1pctl user-info` 查看安全入口；云服务器需在安全组开放端口。
- 在线升级：登录 Web 控制台，页面右下角【检查更新】。

## 3. 官方 `quick_start.sh` 实现拆解

官方 `quick_start.sh` 逻辑固定如下（`v2` 包路径）：

1. **设置版本/通道变量**
   - `PANEL_EDITION="cn"`（默认）；
   - `EDITION_FILE=".selected_edition"`；
   - `INSTALL_MODE` 默认 `stable`，只允许 `dev` / `stable`。
2. **架构检测**：`uname -a` 匹配映射：

   | 系统输出 | 包架构名 | 对应 Go 架构 |
   |---|---|---|
   | `x86_64` | `amd64` | `GOARCH=amd64` |
   | `arm64` / `aarch64` | `arm64` | `GOARCH=arm64` |
   | `armv7l` | `armv7` | `GOARCH=arm` + `GOARM=7` |
   | `ppc64le` | `ppc64le` | `GOARCH=ppc64le` |
   | `s390x` | `s390x` | `GOARCH=s390x` |
   | `riscv64` | `riscv64` | `GOARCH=riscv64` |

3. **解析版本与下载地址**
   - 版本：`VERSION=$(curl -s https://resource.fit2cloud.com/1panel/package/v2/${INSTALL_MODE}/latest)`
   - 校验文件：`.../${INSTALL_MODE}/${VERSION}/release/checksums.txt`
   - 包文件名：`1panel-${VERSION}-linux-${architecture}.tar.gz`
   - 下载地址：`.../${INSTALL_MODE}/${VERSION}/release/${PACKAGE_FILE_NAME}`
4. **本地缓存命中**：若当前目录已有同名包且 `sha256sum` 与 `checksums.txt` 中对应行一致，跳过下载，清理并解压后直接调用 `install.sh "$@"`。
5. **下载**：`curl -LOk ${PACKAGE_DOWNLOAD_URL}`；随后调用官方统计 `curl -sfL https://resource.fit2cloud.com/installation-log.sh | sh -s 1p install ${VERSION}`。若文件不存在或解压失败则报错退出。
6. **解压与落地**：
   ```bash
   tar zxf 1panel-${VERSION}-linux-${architecture}.tar.gz
   cd 1panel-${VERSION}-linux-${architecture}
   echo "${PANEL_EDITION}" > .selected_edition
   /bin/bash install.sh "$@"
   ```
7. **观察到的细节**：官方脚本对“已存在本地包”做了校验，但新下载的包没有再单独 `sha256sum` 校验；且会调用官方 `installation-log.sh` 上报安装事件。本地 `deploy/quick_start.sh` 已修正这两点：**下载后强制校验 SHA-256**，并**不发送遥测**。

## 4. 安装包内容（在线下载的 `1panel-v2.6.1-linux-amd64.tar.gz` 实测）

```text
1panel-v2.6.1-linux-amd64/
├── 1panel-core                       # Linux 二进制（前端已 embed），安装到 /usr/local/bin
├── 1panel-agent                      # Linux 二进制（含内嵌 KVM helper），安装到 /usr/local/bin
├── 1pctl                             # 运维脚本 + 安装参数（BASE_DIR/ORIGINAL_* 等）
├── install.sh                        # 安装逻辑
├── GeoIP.mmdb                        # 复制到 ${BASE_DIR}/1panel/geo/GeoIP.mmdb
├── lang/
│   ├── en.sh / zh.sh / fa.sh / pt-BR.sh / ru.sh
├── initscript/
│   ├── 1panel-core.{service,init,openrc,procd}
│   └── 1panel-agent.{service,init,openrc,procd}
├── 1panel-core.service               # 与 initscript/1panel-core.service 相同
└── 1panel-agent.service
```

在线包同样可以直接用于离线安装（参见 [offline-install.md](offline-install.md)）。`install.sh` 还会识别两个可选内容：`appstore.tar.gz`（离线应用商店包）与 `docker/`（离线 Docker：`bin/`、`service/docker.service`、`conf/daemon.json`），以及 Debian 离线 `iptables-deb/`。

## 5. `install.sh` 共用安装流程（摘要）

在线安装和离线安装最终都执行包内 `install.sh`，详细逐段说明见 [offline-install.md](offline-install.md#4-installsh-行为记录)，关键步骤：

1. 解析环境变量/参数 -> 选择语言（写 `.selected_language`，再读取 `lang/<lang>.sh`）。
2. root 检查（`EUID != 0` 退出）。
3. 已安装检查：`which 1panel` 命中则拒绝重复安装（本地版新增 `--force` 覆盖安装）。
4. 选择安装目录（默认 `/opt`），如果 `${BASE_DIR}/1panel/db/core.db` 已存在则 `USE_EXISTING=true`。
5. 按需安装 Docker：已有 Docker 则检查运行状态/版本并按配置镜像加速；未安装则按交互/非交互决定在线安装（`get.docker.com`、国内镜像源、选延迟）或内置离线 Docker（`PANEL_DOCKER_MODE=builtin` 或 `auto` 且非交互/显式参数）或 OpenWrt `opkg`。
6. 设置端口、安全入口、用户名、密码（随机默认值：`/dev/urandom | head -n 16 | md5sum | head -c 10`），必要时打开 firewalld / ufw 端口。
7. 安装文件：
   - `/usr/local/bin/1panel-core`、`/usr/local/bin/1panel-agent`、`/usr/local/bin/1pctl`（`chmod +x`），并在 `/usr/bin` 建立 `1panel`、`1panel-core`、`1panel-agent`、`1pctl` 符号链接；
   - 把 `BASE_DIR`、`ORIGINAL_PORT`、`ORIGINAL_USERNAME`、`ORIGINAL_PASSWORD`、`ORIGINAL_ENTRANCE`、`LANGUAGE`、`PANEL_EDITION` 写入 `1pctl`；
   - 若 `USE_EXISTING=true`，在 `1pctl` 追加 `CHANGE_USER_INFO=use_existing`；
   - 复制 `GeoIP.mmdb` 到 `${BASE_DIR}/1panel/geo/`，复制 `lang/` 到 `/usr/local/bin/lang/`。
8. 服务注册：
   - 有 `systemctl`：复制 `initscript/1panel-{core,agent}.service` 到 `/etc/systemd/system/`，`systemctl enable ...`、`daemon-reload`、启动两个服务。
   - 否则按 `/etc/rc.common`（procd）、`/sbin/openrc-run`（OpenRC）、其他（sysvinit）复制 `initscript/` 对应脚本到 `/etc/init.d/1panel-{core,agent}`，`chmod +x` 并 enable/start。
9. 最多重试 5 次检查服务运行状态；复制 `initscript/` 到 `${BASE_DIR}/1panel/resource/initscript/`；若存在 `appstore.tar.gz` 复制到 `${BASE_DIR}/1panel/resource/offline/`。
10. 探测公网/内网 IP（`ip route`、`api64.ipify.org`，IPv6 时执行 `1pctl listen-ip ipv6`）；等待端口监听；若 `/etc/1panel/agent.sock` 不存在则 `1pctl restart`；首次安装后将 `1pctl` 中 `ORIGINAL_PASSWORD` 与 `install.log` 中密码脱敏为 `**********`；打印访问地址与账号。

> `export PATH` 里的 `1panel` 是 Core 可执行文件（`main.go` 的 Cobra 根命令），`1pctl` 是包装它的运维脚本，实际生产参数放在 `/usr/local/bin/1pctl` 变量区。

## 6. 源码中的在线升级实现

官方文档的“在线升级：右下角【检查更新】”在当前源码中对应：

| 位置 | 行为 |
|---|---|
| `core/app/service/upgrade.go` `SearchUpgrade()` | 读取 `SystemVersion` / `DeveloperMode`；若 `global.CONF.Base.IsOffline` 为真直接返回空。版本查询地址：`core/global/global.go` `RepoURL()`：社区非 intl 为 `https://resource.fit2cloud.com/1panel/package/v2`；intl 为 `https://resource.1panel.pro/v2`；企业版为 `.../package/enterprise`。请求 `${RepoURL()}/${stable|dev|beta}/latest` 与 `latest.current`，并读取 release notes。 |
| `Upgrade(req)` | 校验 500MB 剩余空间与架构（`uname -a` 映射同上）；创建 `${InstallDir}/1panel/tmp/upgrade/<version>/{downloads,original}`；下载 `1panel-<version>-linux-<arch>.tar.gz` 到 `downloads/`；设置 `SystemStatus=Upgrading` 后台执行。 |
| 备份 | `handleBackup` 备份 `/usr/local/bin/{1panel-core,1panel-agent,1pctl,lang}`、当前服务文件（`controller.GetServicePath` + `LoadServiceName`）、`${InstallDir}/1panel/db`、`${InstallDir}/1panel/geo/GeoIP.mmdb` 到 `original/`。 |
| 替换 | 依次复制 `1panel-core`、`1panel-agent` -> `/usr/local/bin/`；`1pctl` -> `/usr/local/bin/1pctl` 并写回 `BASE_DIR`、`LANGUAGE`；`initscript/<selCoreName|selAgentName>` -> 服务配置目录；`lang` -> `/usr/local/bin`；`GeoIP.mmdb` -> `${InstallDir}/1panel/geo/`。 |
| 版本与重启 | 更新 `SystemVersion`（Core + AgentDB Setting）、清 `SystemStatus=Free`，调用 `controller.RestartPanel(true, true, true)`（`daemon-reload`、重启 `1panel-agent`、`1panel-core`）。 |
| 失败回滚 | 任一步失败调用 `handleRollback(originalDir, errStep, svcInfo)`，恢复 db/二进制/`1pctl`/服务脚本/`lang`/GeoIP。 |
| `1pctl restore` | `core/cmd/server/cmd/restore.go` 也可从 `${BASE_DIR}/1panel/tmp/upgrade/<version>/original` 手动恢复数据。 |

注意：仓库开发态内嵌配置 `core/cmd/server/conf/app.yaml` 为 `mode: dev`。若直接用 `go build` 而不改内嵌配置，面板会走 dev 通道/调试模式；`deploy/build.sh` 默认在编译期间把内嵌 `mode` 临时改成 `stable`（`--mode dev` 可关闭），退出时恢复源文件。需要完全离线禁用在线检查时用 `--offline`（写入 `base.is_offline: true`）。

## 7. 本地 `deploy/quick_start.sh` 实现

入口：`bash deploy/quick_start.sh [install.sh 参数...]`。

### 7.1 与官方版本一致的布局

支持官方/镜像地址结构：

```text
<base>/<mode>/latest
<base>/<mode>/<version>/release/1panel-<version>-linux-<arch>.tar.gz
<base>/<mode>/<version>/release/checksums.txt
```

`base` 默认 `https://resource.fit2cloud.com/1panel/package/v2`，可用 `PANEL_PACKAGE_BASE_URL` 指向自建源；`mode` 为 `stable`（默认）或 `dev`。

### 7.2 本地增强

- **强制 SHA-256 校验**：下载前从 `checksums.txt` 或 `PANEL_PACKAGE_SHA256` 获取期望值；下载后必校验，不匹配删除包并退出。已有本地缓存也先校验，通过即跳过下载。无法获取校验值时除非显式 `PANEL_SKIP_CHECKSUM=1`，否则拒绝执行。
- **本地包直接安装**：`PANEL_PACKAGE_FILE=/path/1panel-v2.6.1-linux-amd64.tar.gz`；同目录 `checksums.txt` 存在时自动校验。解压顶层目录从 `tar -tzf` 读取，不依赖文件名推断版本。
- **直链安装**：`PANEL_PACKAGE_URL=https://.../1panel-v2.6.1-linux-amd64.tar.gz`，默认校验同目录 `checksums.txt`，可用 `PANEL_CHECKSUM_URL` 覆盖。
- **无遥测**：不调用 `installation-log.sh`，不向官方上报安装事件。
- **解压安全**：校验顶层目录名只包含 `[A-Za-z0-9._-]`，防止异常归档路径。
- 环境变量透传：`PANEL_NON_INTERACTIVE`、`PANEL_LANG`、`PANEL_PASSWORD` 等仍由子进程 `install.sh` 读取；`--...` 参数原样传给 `install.sh`。

### 7.3 使用示例

```bash
# 1) 直接使用本地源码构建出的离线包走在线安装流程
PANEL_PACKAGE_FILE=$PWD/build/deploy/1panel-v2.6.1-linux-amd64.tar.gz \
  bash deploy/quick_start.sh \
  --non-interactive --lang zh --port 18080 \
  --entrance panelEntrance --username panelAdmin --password 'ChangeMe_123456'

# 2) 自建在线源：构建时 --repo，然后任意静态 HTTP 服务暴露 build/deploy/repo
bash deploy/build.sh --arch amd64 --repo
cd build/deploy/repo && python3 -m http.server 8000 &
PANEL_PACKAGE_BASE_URL=http://<host>:8000 \
  bash deploy/quick_start.sh --non-interactive --lang zh --port 18080

# 3) 官方源 / 自定义镜像 + 固定版本
PANEL_PACKAGE_BASE_URL=https://resource.fit2cloud.com/1panel/package/v2 \
PANEL_VERSION=v2.6.1 INSTALL_MODE=stable \
  bash deploy/quick_start.sh --non-interactive --lang zh

# 4) 无参数查看帮助
bash deploy/quick_start.sh --help
```

> 若面板端口非默认、且目标机启用了防火墙，`install.sh` 会尝试用 `firewall-cmd` 或 `ufw` 放开端口；云服务器仍需在安全组放行。

## 8. 在线部署验收清单

1. `bash -n deploy/quick_start.sh deploy/package/install.sh` 通过。
2. `bash deploy/quick_start.sh --help` 显示环境变量与参数说明。
3. 使用 `PANEL_PACKAGE_FILE` + 错误 `PANEL_PACKAGE_SHA256` 执行时，脚本报 checksum mismatch 并非 0 退出；正确校验值时解压并调用 `install.sh`。
4. `bash deploy/build.sh --arch amd64 --repo` 后 `repo/stable/latest` 内容为版本号，`repo/stable/<v>/release/` 下存在 tarball 与单行 `checksums.txt`；用 HTTP 服务 + `PANEL_PACKAGE_BASE_URL` 可完成安装。
5. `install.sh` 非交互安装后 `1pctl status` 两个服务运行，`/etc/1panel/agent.sock` 存在，`1pctl user-info` 可查看入口与账号。
6. 目标机有外网时，登录面板确认（若 `base.is_offline=false`）在线升级入口仍走源码 `UpgradeService`；使用 `--offline` 构建的内嵌 `is_offline=true` 时 `SearchUpgrade` 返回空。
