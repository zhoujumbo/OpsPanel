# 文案与多语言维护指南

本项目只支持两种界面语言：简体中文（`zh`）与英文（`en`）。决策依据见 [adr/i18n/0001-i18n-zh-en-only.md](adr/i18n/0001-i18n-zh-en-only.md)。不再提供其他语言包、语言选择项或本地化 README。新增文案时需同步维护中英文两份内容，不要再引入新的 locale。

## 覆盖范围

| 位置 | 格式 | 文件 |
|---|---|---|
| 前端界面 | TypeScript | `frontend/src/lang/modules/zh.ts`、`en.ts` |
| 前端公共组件 | TypeScript | `frontend/src/lang/fu.ts` |
| Core 服务端 | YAML | `core/i18n/lang/zh.yaml`、`en.yaml` |
| Agent 服务端 | YAML | `agent/i18n/lang/zh.yaml`、`en.yaml` |
| 应用商店元数据 | Go / TypeScript | `agent/app/dto/app.go`、`frontend/src/api/interface/app.ts` 的 `Locale` |
| 产品介绍 | Markdown | `README.md`、`docs/README.zh-Hans.md` |

## 文案约束

- 中英文 key 集合与嵌套结构必须完全一致，不能只改一侧。
- 保留占位符、格式化标记、HTML、Markdown、URL、命令与配置键原样，例如 `{0}`、`${name}`、`{{ .detail }}`。
- 前端文案统一放在 `src/lang/modules/*`，页面不要写死中文。
- 服务端错误使用 `buserr.New("ErrXxx")`，并在 `core/i18n/lang/*.yaml`、`agent/i18n/lang/*.yaml` 同步 key。
- `getFuLocaleMessage` 只接受 `zh` / `en`，其它值回退到 `en`。

## 语言相关入口

- 前端懒加载与本地存储：`frontend/src/lang/index.ts`，仅注册 `zh`、`en`，未知或历史 locale 一律回退 `en`。
- Element Plus 组件语言：`frontend/src/App.vue`，仅引入 `zh-cn` 与 `en`。
- 登录页语言菜单：`frontend/src/views/login/components/login-form.vue`。
- 面板设置语言选项：`frontend/src/views/setting/panel/index.vue`。
- 公开分享页浏览器语言识别：`frontend/src/views/share/index.vue`，支持列表只有 `zh`、`en`。
- 操作日志详情选择：`frontend/src/views/log/operation/index.vue`，中文用 `detailZH`，其他用 `detailEN`。
- 登录请求语言校验：`core/app/dto/auth.go` 的 `Language` 字段为 `oneof=zh en`。
- Core / Agent 语言包注册：`core/i18n/i18n.go`、`agent/i18n/i18n.go` 的 `langFiles` 仅保留 `zh`、`en`。
- 设置读取与写入会通过 `i18n.NormalizeLanguage` 把历史语言值归一到 `zh` / `en`。
- 应用商店 `Locale` 只保留 `zh`、`en` 字段，模板 `core/cmd/server/app/app_config.yml` 也只保留这两个描述字段。

## 修改文案后的检查

```bash
cd frontend
npm run type-check

cd ../core
go test ./i18n ./app/dto

cd ../agent
go test ./i18n ./app/dto ./utils/files
```

手工检查至少覆盖：

- 登录页两个布局都能在中文/English 间切换并登录成功。
- 设置 -> 面板 -> 语言只显示中文(简体) 与 English，切换后刷新仍保持。
- 公开分享页中文浏览器进入中文文案，其他浏览器进入英文文案。
- 应用商店参数标签与说明在中文/英文下分别取对应字段。

## 修改 Swagger 相关 DTO 后重新生成文档

登录语言枚举或应用商店 `Locale` 字段变更后，需要重新生成 Swagger，不要手改 `core/cmd/server/docs/swagger.json` 与 `docs.go`。在 Core 模块下运行：

```bash
cd core
go test ./cmd/server/docs -run TestGenerateSwaggerDoc
```
