# frontend/AGENTS.md

遵守仓库根 [AGENTS.md](../AGENTS.md)。本文件只约束前端工程。

## 能力边界

- 只实现 UI、客户端状态、路由、i18n、对 `/api/v2` 的调用。
- 界面语言只支持 `zh` / `en`，约定见 [docs/adr/i18n/0001-i18n-zh-en-only.md](../docs/adr/i18n/0001-i18n-zh-en-only.md)。
- 禁止在前端实现鉴权判定的最终逻辑（可做展示隐藏，服务端必须再鉴权）。
- 禁止直连 `agent` 或 Unix Socket。

## 依赖规范

- 可以依赖：`frontend/` 自身、浏览器 API。
- 不可以依赖：`core/`、`agent/` 的 Go 代码；不要把前端构建写进 `agent/`。
- 构建输出只能是 `core/cmd/server/web/`（`vite.config.ts` 已固定）。
- 商业 UI 通过 `@/extensions/*` 探测，禁止 `import ... from '@/xpack/...'` 写死路径。

## SDD 落点

改 UI 前规格需写明：路由 path/name、`meta.permission`、调用的 API 模块、空态/错误态、i18n key。

## 工程约束

- 使用现有 `npm` scripts，不要另起打包器。
- 格式化遵守 `.prettierrc.js`（120 / 4 空格 / 单引号 / 分号）。
- 新增依赖必须改 `package.json` 并更新 lockfile。
- `PANEL_XPACK` 与 `.env.development` 中的开关不要在业务代码里复制一份。
- 开发代理只改 `vite.config.ts` 的 `/api/v2`，保持 WebSocket `ws: true`。

## 验证

- `npm run type-check`
- 涉及交互：`npm run dev`，确认请求打到 Core 且 `CurrentNode` 正确
- 生产相关：`npm run build:pro` 后确认 `core/cmd/server/web/index.html` 更新

源码级规则见 [src/AGENTS.md](src/AGENTS.md)。
