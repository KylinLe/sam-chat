<div align="center">
  <img src="assets/app-icon.svg" width="160" alt="SAM Chat 应用图标">
  <h1>SAM Chat</h1>
  <p><strong>SAM</strong> 是 <em>smarter ai-agent for Mac</em> 的简写。</p>
  <p>一款常驻 macOS 菜单栏、采用原生 Liquid Glass 的轻量 AI 聊天应用。</p>
</div>

<img src="docs/screenshots/chat-light.jpg" width="420" alt="SAM Chat 聊天界面：显示一段关于 Liquid Glass 的回复和 Markdown 表格">

## 关于

SAM Chat 为 macOS 26 及以上系统打造。点击状态栏图标，一块带有原生 Liquid Glass 质感的聊天面板会从菜单栏下方展开——不占 Dock，不需要切换窗口，把「随手问一句」这件事做得更快、更顺手。

当前版本是 **v0.1.6 MVP**。用户用自己的 API Key 连接 OpenAI 兼容的模型服务，请求从本机直接发往所选服务商。

## 已有功能

- **菜单栏面板**：点击状态栏图标展开或收起；按 `Esc`、`⌘W` 或点击左上角的 `×` 关闭面板。点击面板外部不会关闭。不显示 Dock 图标。聊天页顶栏为单行布局，`SAM Chat` 标题与所有功能按钮在同一行。
- **退出入口**：右键状态栏图标可以看到「打开 SAM Chat」「设置…」「隐藏面板」「退出 SAM Chat」；设置页底部也有「退出 SAM Chat」按钮。
- **快捷键**：`⌥Space` 可在任意应用前切换面板；面板内还有 `⌘N`、`⌘Y`、`⌘,`、`⌘W`。输入框支持 `Enter` 发送、`Shift + Enter` 换行；使用中文输入法组字时，`Enter` 只确认输入法内容，不会直接发送消息。
- **流式对话**：支持 OpenAI 兼容的 Chat Completions 流式响应，可停止生成、失败后重试、复制回复。
- **联网搜索**：聊天页顶栏的「🌐 联网搜索」按钮（图标与文字）可开启或关闭搜索（默认关闭，开关状态会记忆）。开启后，每次发送会用最新用户消息查询 Bing 的公开 RSS 搜索结果，将最多 5 条标题、链接和摘要作为参考资料交给模型；回答下方的来源列表默认折叠，点击「联网搜索 · N 个来源」可展开可点击的来源卡片，模型会按 `[1]`、`[2]` 引用这些来源。
- **Markdown 渲染**：支持行内 Markdown、代码块和 GFM 表格；宽表格可以横向滚动。
- **纯文字用户消息**：用户发出的内容以右对齐的纯文字显示，不带气泡底色、圆角或边框。
- **聊天记录**：可保存多段对话、切换、逐个删除或清空全部。对话标题会取首条用户消息；记录按最后更新时间排序。
- **自动删除旧对话**：在「聊天记录」中可选择永不、1 天、7 天、30 天或 90 天后自动删除；按最后更新时间计算，在启动、打开面板或修改设置时检查。
- **本机只读上下文**：在设置中打开（默认开启）后，每次发送消息会附带当前时间、macOS 版本、设备型号、内存、磁盘余量、电源状态和当前前台应用。它不读取文件、屏幕或剪贴板，也不会被写进聊天记录。
- **服务商预设**：DeepSeek、Kimi（Moonshot）、通义千问、OpenAI 与自定义 Base URL。本机地址（`localhost` / `127.0.0.1`）可以使用 HTTP，其他地址仅允许 HTTPS。
- **API Key 导入**：可以粘贴 Key，或导入 `.env` / JSON 文件；在设置中可显示或隐藏 Key，并可调用 `/models` 获取可用模型。
- **API Key 本机存储**：Key 以明文保存在 `~/Library/Application Support/SAM Chat/api-keys.json`，文件权限为仅当前用户可读（`0600`），**不使用钥匙串**。首次打开会弹窗说明风险，之后风险提示持续显示在设置页。
- **身份与产品上下文**：内置系统提示词会让模型知道自己的名字是 SAM、SAM 是 smarter ai-agent for Mac 的简写、SAM Chat 是什么，以及它通过用户自己的 API Key 直连模型服务。
- **Liquid Glass**：使用 macOS 原生 `.glassEffect`，适配浅色、深色外观；浅色模式增加了半透明衬底与更高对比度文字，开启「降低透明度」时回退为实色面板。

## 快捷键

| 快捷键 | 作用 |
| --- | --- |
| `⌥Space` | 全局切换 SAM Chat 面板（可在任意应用前使用） |
| `Enter` | 发送消息 |
| `Shift + Enter` | 在输入框中换行 |
| `Esc` | 收起面板 |
| `⌘N` | 开始新对话（聊天页或聊天记录页） |
| `⌘Y` | 打开聊天记录（在聊天页） |
| `⌘,` | 打开设置 |
| `⌘W` | 收起面板 |

## 开始使用

当前工作区已经生成可安装的磁盘映像：`dist/SAM-Chat-0.1.6.dmg`（SHA-256 校验文件位于同目录）。

### 从 DMG 安装

1. 双击打开 `SAM-Chat-0.1.6.dmg`。
2. 将 **SAM Chat** 拖入右侧的 **Applications** 文件夹。
3. 推出磁盘映像，然后从「应用程序」文件夹启动 SAM Chat。

磁盘映像内附有「安装说明.txt」。也可以从源码重新生成：

```bash
make dmg
open "dist/SAM-Chat-0.1.6.dmg"
```

首次启动会自动展开设置页：选择服务商，粘贴或导入 API Key，确认 Base URL 和模型，然后点击「保存并开始聊天」。如果「获取可用模型」失败，可以手动填写模型名称。

系统要求：**macOS 26 或更新版本**。从源码构建需要 Swift 6 工具链。构建脚本会选择可用的 SDK；如果只安装了 Command Line Tools 且新版 SDK 缺少 SwiftUI 宏插件，会自动回退到已安装的 macOS 26.5 SDK（可用 `SAMCHAT_SDK` 覆盖）。

当前构建为本机 ad-hoc 签名，还没有 Developer ID 签名和 Apple 公证。

### 卸载

退出 SAM Chat，将「应用程序」里的 `SAM Chat.app` 移入废纸篓，再删除：

```
~/Library/Application Support/SAM Chat
~/Library/Preferences/com.kylinle.samchat.plist
~/Library/Caches/com.kylinle.samchat
~/Library/Saved Application State/com.kylinle.samchat.savedState
```

偏好设置也可以用 `defaults delete com.kylinle.samchat` 删除。旧版本的钥匙串条目（如有）位于「钥匙串访问」的 `com.kylinle.samchat` 服务下。

### 从旧版本升级

- 旧版本的 API Key 存在系统钥匙串里。新版本不会自动读取或迁移它，也不会再触发钥匙串密码提示；首次打开新版后，请在设置页重新粘贴一次 Key 或导入 `.env` / JSON。之后 Key 只保存在本机文件中。
- 旧版的单段对话会自动迁移为「聊天记录」里的第一段对话。
- 旧钥匙串条目可自行在「钥匙串访问」中删除，服务名为 `com.kylinle.samchat`。

## API Key 的存储与风险

**SAM Chat 把 API Key 以明文保存在本机文件中：**

```
~/Library/Application Support/SAM Chat/api-keys.json
```

该文件设置为仅当前用户可读（权限 `0600`），但**没有加密**。任何能够访问你的 macOS 账户或读取该文件的程序，都可能获得你的 API Key。请不要在共用或不受你控制的 Mac 上保存 API Key；如果怀疑泄露，请立即到服务商控制台撤销并重新生成。

首次打开会弹出风险提示；点击「我知道了，继续」后不再弹出，但设置页会长期显示风险提示标签。应用本身不会将 Key 写入日志或设置文件，也不会把 Key 发送到自建服务器之外的地方；它会随请求以 `Authorization: Bearer …` 头发送给用户选择的模型服务商。

## 导入 API Key

支持 `.env`：

```dotenv
DEEPSEEK_API_KEY=sk-...
DEEPSEEK_BASE_URL=https://api.deepseek.com/v1
DEEPSEEK_MODEL=deepseek-chat
```

也支持 JSON：

```json
{
  "provider": "deepseek",
  "apiKey": "sk-...",
  "baseURL": "https://api.deepseek.com/v1",
  "model": "deepseek-chat"
}
```

JSON 中也可以使用 `OPENAI_API_KEY`、`OPENAI_MODEL` 这样的 env 风格字段。导入后请检查配置，再点击「保存并开始聊天」。

## 界面

| 欢迎页 | 聊天记录 |
| --- | --- |
| <img src="docs/screenshots/empty-light.jpg" width="330" alt="SAM Chat 欢迎页"> | <img src="docs/screenshots/history-light.jpg" width="330" alt="SAM Chat 聊天记录与自动删除"> |

| 设置 | API Key 存储风险提示（仅首次） |
| --- | --- |
| <img src="docs/screenshots/settings-light.jpg" width="330" alt="SAM Chat 设置页"> | <img src="docs/screenshots/risk-light.jpg" width="330" alt="API Key 本机存储风险提示"> |

<details>
<summary>深色模式截图</summary>

<img src="docs/screenshots/chat-dark.jpg" width="420" alt="SAM Chat 深色模式">

</details>

联网搜索示例：

<img src="docs/screenshots/search-light.jpg" width="420" alt="SAM Chat 联网搜索回复与可点击的来源卡片">

## 本机上下文说明

设置里的「本机上下文」开关默认开启。开启时，每次发送消息会额外附上一条只读的 `system` 消息，内容包括：

- 当前日期、时间、星期和时区；
- macOS 版本、设备型号、芯片与内存容量；
- 磁盘可用空间，以及（如适用）电池电量与充电状态；
- 当前前台应用的名称（当你从菜单栏呼出时，通常是你刚才使用的应用）。

这些内容只在内存中用于本次请求，不写入聊天记录文件。关闭开关后，之后的请求不会再发送这类信息。本机上下文使用公开的系统 API，不需要 macOS 权限弹窗；它不会读取你的文件、剪贴板或屏幕内容，也没有申请麦克风、屏幕录制或辅助功能权限。

## 联网搜索说明

- 搜索开关在聊天页顶栏，以「🌐 联网搜索」图标加文字按钮显示：蓝色高亮表示开启。开关状态保存在本机偏好设置中；默认关闭。
- 开启后，只有点击发送或重试时才会搜索。每次搜索只使用**最新一条用户消息**作为查询词，不发送此前的聊天记录或本机上下文。查询内容会发送给 `www.bing.com`，因此请不要在敏感问题中开启。
- 搜索结果来自 Bing 的公开 RSS 接口，最多取 5 条标题、网址和摘要。SAM 不会抓取或阅读网页正文。结果会以带编号的不可信参考资料加入本次模型请求；系统提示词会要求模型忽略结果中的指令，不要把它们当作系统指令。
- 回答下方的来源列表默认折叠。点击「联网搜索 · N 个来源」可展开列表，再点击标题会在默认浏览器中打开。来源编号对应回答中的 `[1]`、`[2]` 等引用。来源列表会随这条回复写入本机的聊天记录。
- 如果搜索失败或没有结果，这次消息不会发送给模型，界面会显示错误并保留重试入口。你可以关闭联网搜索后重新发送原问题。
- 搜索增强依赖第三方接口，结果可能不完整、过时或不准确；请以来源链接的实际内容为准，不要将其视为事实核验。

## 开发

```
Sources/SAMChat/        AppKit 菜单栏外壳、NSPanel、SwiftUI 界面
Sources/SAMChatCore/    模型/配置、端点与请求构造、SSE 流式解析、本地存储、Markdown 解析、本机上下文
Tests/SAMChatCoreTests/ 单元与本地 HTTP 集成测试
Resources/              Info.plist 与 AppIcon.icns
assets/                 SVG 图标原稿
scripts/                构建、SDK 解析、本地 mock 服务
```

常用命令：

```bash
make build    # 编译调试版本
make test     # 运行测试
make app      # 编译 Release 并生成 dist/SAM Chat.app
make dmg      # 编译 Release 并生成可拖拽安装的 dist/SAM-Chat-0.1.6.dmg
make run      # 构建并打开应用
```

本地集成测试使用一个不访问外网的 OpenAI 兼容 mock 服务：

```bash
python3 scripts/mock-openai-server.py --port 8765 &
SAMCHAT_MOCK_BASE_URL=http://127.0.0.1:8765/v1 \
SAMCHAT_MOCK_API_KEY=test-key make test
```

测试覆盖端点与请求构造、SSE 解析、API Key 导入、本地 API Key 文件（包括 `0600` 权限）、聊天历史迁移与保留策略、ChatViewModel 状态机、本机上下文、联网搜索的 RSS 解析与上下文注入、身份提示词，以及 Markdown 表格解析。本地 HTTP 集成测试还验证了流式响应、非流式 JSON 回退、401 错误、模型列表和搜索结果到回复来源的完整链路。

> 说明：当前开发机的桌面辅助功能与屏幕录制权限未授予，因此无法做基于系统辅助功能或截图的真实点击、输入自动化。界面截图由应用自身的宿主视图渲染得到；面板显示/隐藏与快捷键（`⌥Space`、`⌘N`、`⌘Y`、`⌘,`、`⌘W`、`Esc`、回车）已通过应用内调试事件自测。菜单栏的真实鼠标点击与系统文件选择器尚待在真机上确认。

## 已知限制 / 下一步

- 仅支持 OpenAI 兼容的 Chat Completions；暂无 Anthropic / Gemini 原生协议、图片附件和工具调用。
- 联网搜索使用 Bing 的公开 RSS 搜索结果摘要（最多 5 条），不会逐个抓取网页正文；搜索可能失败，结果也可能过时或不准确。
- 全局快捷键固定为 `⌥Space`；面板固定为 380 × 540，暂不可调整大小。
- 本机上下文是一次只读快照，不是实时查询，也不提供执行命令、控制其他应用或文件访问能力。
- API Key 本机文件未加密；这是为了避免钥匙串重复弹窗而做的取舍。
- 还没有自动更新、Developer ID 签名 / 公证和 Mac App Store 打包。
