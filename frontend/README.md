# frontend — 控制台

Vue 3 + Vite 单页应用。开发时独立跑在 `VITE_PORT`（默认 4004），生产构建产物写入 `../core/cmd/server/web/`，由 Core embed 提供。

源码分层与约束见 [src/README.md](src/README.md)、[AGENTS.md](AGENTS.md)。

## 职责

- 登录、安全入口、会话保持、CSRF。
- 按模块渲染运维界面：概览、主机、容器、网站、数据库、应用商店、AI、终端、计划任务、工具箱、日志、设置、虚拟机。
- 通过 Axios 调用 `/api/v2`，自动附加 `CurrentNode`、语言、CSRF。
- 用 `import.meta.glob` 加载可选的 `src/xpack`、`src/enterprise` 扩展。

不负责：业务持久化、Docker/Nginx 操作、会话签发（均在后端）。

## 目录

```text
frontend/
├── src/                 应用源码
├── public/              静态公共资源
├── build/               Vite 辅助插件
├── tests/               前端测试
├── index.html
├── vite.config.ts       别名 @、代理 /api/v2 → localhost:9999、输出到 core/cmd/server/web
├── package.json
├── .env / .env.development / .env.production
└── eslint.config.js / .prettierrc.js
```

## 依赖

运行时：`vue`、`vue-router`、`pinia`、`element-plus`、`axios`、`vue-i18n`、`echarts`、`monaco-editor`、`@xterm/xterm`、`@novnc/novnc`。

开发：Vite 8、TypeScript 6、ESLint 10、Prettier 3、`vue-tsc`。

安装与脚本：

```bash
npm install
npm run dev          # 开发
npm run build:pro    # 生产，输出到 Core web 目录
npm run type-check
npm run lint:eslint
npm run lint:prettier
```

## 与后端的契约

- `VITE_API_URL=/api/v2`
- 开发代理目标：`http://localhost:9999/`（必须先起 Core，Core 再转到 Agent）
- 成功：`data.code === 200`
- 登录相关路径会带 `EntranceCode`；非安全方法带 `X-CSRF-Token`

环境变量见 `.env*`：`PANEL_XPACK` 控制是否尝试加载商业扩展。

## 依赖的其它模块

| 依赖 | 方式 |
|------|------|
| `core` | 唯一 HTTP 入口；静态资源最终由 Core 托管 |
| `agent` | 不直连；业务 API 由 Core 反代 |
| `core/cmd/server/web` | 构建输出目录，勿把源码写进该目录 |
