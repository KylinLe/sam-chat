<div align="center">
  <img src="assets/app-icon.svg" width="180" alt="SAM Chat 应用图标">
  <h1>SAM Chat</h1>
  <p><strong>SAM</strong> 是 <em>smarter ai-agent for Mac</em> 的简写。</p>
  <p>一款常驻菜单栏、即开即用的轻量 AI 聊天应用。</p>
</div>

## 关于

SAM Chat 为 macOS 打造。点击菜单栏里的图标，一块带有原生 Liquid Glass 质感的聊天面板会从状态栏下方展开——不需要切换窗口，也不用离开手头的工作。

它无意成为功能繁多的 AI 工作台，只想把「随手问一句」这件事做得足够快、足够顺手。

## 计划中的能力

- **菜单栏常驻**：不占 Dock，不显示传统标题栏，像一块贴着状态栏的临时面板。
- **快速呼出**：点击图标展开，按 `Esc` 或点击外部收起；后续提供全局快捷键。
- **AI 对话**：流式回复、停止生成、重试、复制，支持 Markdown 和代码块。
- **API Key 导入**：支持粘贴或导入 `.env` / JSON 配置，验证后拉取可用模型。
- **安全的本地存储**：API Key 仅保存在 macOS Keychain，对话记录留在本机。
- **Liquid Glass 设计**：采用 macOS 原生液态玻璃 API，并适配浅色、深色及「降低透明度」等辅助功能。

## 技术方向

- SwiftUI + AppKit（`NSStatusItem` + `NSPanel`）
- 第一版优先支持 OpenAI 兼容接口，并允许自定义 Base URL
- 客户端直连模型服务商，不经过自建服务器

## 设计

应用图标是一枚磨砂玻璃对话气泡，内部嵌着一颗简洁的星芒；蓝紫渐变与柔和的高光呼应 Liquid Glass 的通透质感。SVG 原稿位于 [`assets/app-icon.svg`](assets/app-icon.svg)。

## 开发状态

- [x] 项目命名、GitHub 仓库与 SVG 图标原稿
- [ ] 菜单栏外壳与浮动面板
- [ ] 流式对话
- [ ] API Key 导入、验证与 Keychain 存储
- [ ] 打包、签名与发布

