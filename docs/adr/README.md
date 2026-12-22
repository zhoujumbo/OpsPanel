# ADR

本目录保存已接受的架构决策记录（Architecture Decision Record）。全局开发必须遵守；与局部实现冲突时，以 ADR 和根 [AGENTS.md](../../AGENTS.md) 为准。

ADR 按类型分子目录，不要平铺到 `docs/adr/` 根下。

| 目录 | 类型 | 收录范围 |
|------|------|----------|
| [product/](product/README.md) | 产品 | 产品范围、能力边界、版本与发行策略 |
| [architecture/](architecture/README.md) | 架构 | 进程边界、模块划分、跨进程契约、数据与迁移 |
| [frontend/](frontend/README.md) | 前端 | UI、路由、状态、前端构建与交互约定 |
| [backend/](backend/README.md) | 后端 | Core / Agent 分层、API、任务、存储 |
| [i18n/](i18n/README.md) | 文案与语言 | locale、语言包、用户可见文案 |
| [security/](security/README.md) | 安全 | 认证、授权、会话、密钥、代理边界 |
| [ops/](ops/README.md) | 运维与交付 | 安装、升级、打包、运行目录、诊断 |

| ID | 类型 | 状态 | 决策 |
|----|------|------|------|
| [0001](i18n/0001-i18n-zh-en-only.md) | i18n | 已接受 | 界面与服务端文案只保留简体中文 `zh` 与英文 `en` |

## 写法

新增 ADR 时：

1. 使用全仓库连续编号，文件名 `NNNN-简短英文或拼音标题.md`。编号不按子目录重新从 1 开始。
2. 放入上表对应类型目录；跨类型时放入主影响面最大的目录，并在总表标注类型。
3. 写清背景、决策、硬约束、影响面、禁止事项、验收。
4. 同步更新本表、对应类型目录的 README、[docs/README.md](../README.md)、根 [AGENTS.md](../../AGENTS.md)。
5. 旧 ADR 被替换时，把原文件标为已废弃，并写明替代 ID，不要直接删除，也不要挪出原类型目录。
