# scripts/AGENTS.md

遵守根 [AGENTS.md](../AGENTS.md)。

## 能力边界

只放可重复执行的运维/诊断脚本。不要把产品业务逻辑、迁移或一次性数据修复写进本目录而不留说明。

## 依赖规范

- 可以调用系统工具、Docker、已安装的 1Panel/OpenResty 路径。
- 不可以 import 或修改 `core/`、`agent/`、`frontend/` 源码。
- 不要在脚本里写入仓库密钥或下载未校验的任意二进制；若必须下载，固定 URL 与校验步骤并写进该脚本 README。

## 规则

- 新脚本配套 README：用途、依赖、参数、示例、风险。
- 默认非交互；需要 root 时在文档中写明。
- 失败应非 0 退出，错误信息打到 stderr。
- 不把脚本加入 Makefile 的 `build_all`，除非它是编译必需（当前仅 Agent 的 `prepare.sh` 在 agent 树内）。

## 验证

在文档声明的环境执行一遍，确认成功与典型失败路径。
