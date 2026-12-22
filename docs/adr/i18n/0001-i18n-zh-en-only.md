# 0001. 界面与服务端文案只保留中英文

- 状态：已接受
- 日期：2026-12-22
- 类型：i18n
- 范围：全仓库二次开发（`frontend` / `core` / `agent` / 文档）

## 背景

上游 1Panel 曾同时维护多种运行时 locale、Element Plus 语言包、应用商店 `Locale` 字段和多语言 README。本仓库作为 OpsPanel 二次开发基线，需要稳定、可维护的中英文文案面，避免每次新增功能都同步扩展第三语言。

## 决策

产品界面、服务端错误文案、登录语言、面板设置、公开页识别、应用商店元数据，**只支持**：

| 语言 | 运行时 locale |
|------|----------------|
| 简体中文 | `zh` |
| English | `en` |

繁体中文 `zh-Hant`、日文、韩文、俄文、马来文、土耳其文、巴西葡萄牙文、西班牙文、波斯文、老挝文，以及任何尚未存在的新 locale，一律视为不支持。

未知、空值、历史 locale（含浏览器 `zh-TW` / `zh-HK`）必须归一到 `zh` 或 `en`，默认回退 `en`。浏览器语言以 `zh` 开头时视为中文，其余视为英文。

## 硬约束

后续功能、缺陷、重构只要碰到文案或 locale，必须同时满足：

1. **双语文案**：新增或修改用户可见文案时，同步改 `zh` 与 `en`，key、嵌套、占位符保持一致。
2. **禁止新增 locale**：不得增加语言包、语言菜单项、校验枚举、DTO 字段、Element Plus 语言包、本地化 README。
3. **入口收口**：语言选择只出现 `zh` / `en`。登录 DTO `Language` 仅 `oneof=zh en`。
4. **历史值归一**：读写设置、`Accept-Language`、localStorage 中的旧语言值，统一映射为 `zh` 或 `en`，不得按原值查找已删除语言包。
5. **文案落点**：前端进 `frontend/src/lang/modules/zh.ts` 与 `en.ts`（公共组件可进 `fu.ts`）；服务端进对应 module 的 `i18n/lang/zh.yaml` 与 `en.yaml`。页面禁止写死中文（调试除外）。
6. **应用商店 `Locale`**：只保留 `zh`、`en` 字段；本地应用模板 `core/cmd/server/app/app_config.yml` 同样只写这两个描述字段。

## 影响面

实现与检查以这些文件为准，改语言相关能力时不要只改其中一处：

| 位置 | 约定 |
|------|------|
| `frontend/src/lang/index.ts` | 仅懒加载 `zh`、`en` |
| `frontend/src/lang/fu.ts` | 仅 `zh`、`en` |
| `frontend/src/App.vue` | Element Plus 仅 `zh-cn`、`en` |
| `frontend/src/views/login/components/login-form.vue` | 登录语言菜单 |
| `frontend/src/views/setting/panel/index.vue` | 面板语言选项 |
| `frontend/src/views/share/index.vue` | 公开页仅识别 `zh` / `en` |
| `frontend/src/utils/app-store.ts` | 应用商店标签只取 `zh` / `en` |
| `frontend/src/views/log/operation/index.vue` | 中文 `detailZH`，其余 `detailEN` |
| `core/app/dto/auth.go` | 登录语言 `oneof=zh en` |
| `core/i18n/i18n.go`、`agent/i18n/i18n.go` | `langFiles` 仅注册 `zh`、`en` |
| `core/app/service/setting.go` | 语言读写归一 |
| `agent/app/dto/app.go`、`frontend/src/api/interface/app.ts` | `Locale` 仅 `zh`、`en` |
| `core/cmd/server/app/app_config.yml` | 应用描述模板仅 `zh`、`en` |
| `docs/README.zh-Hans.md`、`README.md` | 产品介绍只保留中英文 |

文案维护步骤见 [TRANSLATION.md](../../TRANSLATION.md)。

## 禁止事项

- 从上游或其他分支回灌 `ja`、`zh-Hant` 等语言包。
- 为“兼容旧用户”重新暴露已删除语言选项。
- 只补中文或只补英文后合入。
- 手改 `core/cmd/server/docs/swagger.json`、`docs.go` 来绕过语言枚举变更；应重新生成 Swagger。

## 验收

- 语言包目录只有 `zh` / `en` 两份。
- 登录页、面板设置只出现中文(简体) 与 English。
- 登录接口拒绝非 `zh` / `en` 的语言字段。
- 新功能规格的 i18n 小节写明中英文 key 已同步，且未引入新 locale。

## 变更

本 ADR 生效后，若要重新开放第三种语言，必须新增 ADR 替换本文件，并同步改 AGENTS、TRANSLATION 与上表全部入口。未完成这些步骤前，不得在业务代码中先做局部适配。
