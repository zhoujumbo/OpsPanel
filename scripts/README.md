# scripts — 运维脚本

本目录存放安装后诊断脚本，不参与 Core/Agent/前端构建。

## 内容

| 路径 | 作用 |
|------|------|
| [openresty-modules/](openresty-modules/README.md) | 采集已安装 OpenResty 动态模块诊断信息 |

## 使用

诊断脚本面向 Linux 目标机，依赖 Bash、Docker Compose v2 以及 README 中列出的工具。在开发机编写应用功能时通常不需要跑这些脚本。

约束见 [AGENTS.md](AGENTS.md)。
