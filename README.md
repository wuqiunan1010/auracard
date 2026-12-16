# AuraCard — AI 动态卡片随身助理

一款**无后端、纯 Flutter 客户端、支持 BYOK（Bring Your Own Key）** 的高颜值 AI 随身助理。

打破传统 AI 聊天「纯文字气泡刷屏」的形态，通过 **大模型 Tool Calling / 结构化输出 + 原生 Flutter 动态卡片引擎**，将用户的对话需求实时渲染为**可点击、可交互、带物理动效的原生 UI 卡片**，重点面向 **iOS 与 Android 移动端**（同时兼容 Windows 与 Web）。

---

## 1. 技术栈与环境要求

- **核心框架**：Flutter `3.50.3+` / Dart `3.14.3+`（`material_ui` + Impeller 渲染引擎）
- **支持平台**：**iOS**、**Android**（主目标平台），兼顾 Windows、Web
- **规划核心依赖**：
  - 网络与流式通信：`dio`（对接 OpenAI 兼容协议 `/v1/chat/completions`，支持 SSE 流式输出与 Tool Calling）
  - 安全存储：`flutter_secure_storage`（加密存储用户配置的 API Key：iOS 走 Keychain、Android 走 Keystore、Windows 走凭据管理器）
  - 本地持久化：`drift` / `sqflite` + `shared_preferences`（保存多轮会话、卡片 JSON 快照与交互状态）
  - 视觉与动效：`CustomPainter`（声波/图表）、`FragmentProgram`（可选 GLSL 流体背景）、弹簧阻尼 / Hero / Shimmer 骨架屏过渡动画

---

## 2. 核心功能规划

### 2.1 BYOK 模型配置中心（设置页）
- **多配置管理**：支持配置 `配置名称`、`Base URL`、`API Key`、`Model`。
- **内置快捷模板**：预置常见 OpenAI 兼容服务商默认模板（如火山方舟、DeepSeek、OpenAI、本地 Ollama），一键填入默认接口地址。
- **连通性测试**：支持发送轻量测试请求，快速验证接口与密钥可用性。
- **零门槛演示模式**：未填 API Key 时提供本地演示模式，内置示例指令可直接触发全套动态卡片与交互动效。

### 2.2 AI 对话与动态卡片引擎
- **混合消息流**：同一条 AI 回复支持「流式文本 + 一张或多张动态卡片」混排。
- **Widget Catalog（卡片积木注册表）**：
  - 定义标准化卡片 Schema（`card_type` + `payload` JSON），注册为大模型的 Tools/Functions。
  - 通过 `CardRegistry` 将模型返回的结构化指令映射为对应原生 Flutter Widget。
- **流式过渡动画**：模型返回卡片参数期间先展示 Shimmer 微光骨架屏，数据就绪后以弹簧阻尼动效平滑展开。
- **双向交互闭环**：用户在卡片内的操作（如勾选待办、切换标签、点击确认/快捷按钮）会更新本地持久化状态，并可将结果回传给 AI 触发下一轮对话。

### 2.3 首批 MVP 动态卡片库
1. **动态天气卡（`weather_card`）**：展示实时温度、多日趋势与出行建议，支持对接公开免 Key 接口（如 Open-Meteo），背景随天气状态呈现动效。
2. **交互式任务 / 清单卡（`checklist_card`）**：支持勾选完成与进度条联动，重启 App 后保留勾选状态。
3. **对比 / 决策卡（`comparison_card`）**：用于方案对比与优缺点分析，支持横向滑动与推荐高亮。
4. **快捷确认 / 引导卡（`action_card`）**：提供可点击的快捷选项按钮，点击即自动发送对应上下文继续对话。

### 2.4 会话与历史管理
- 多会话管理（新建、重命名、删除）。
- 完整保存文本与卡片 JSON 快照，重开 App 后可还原历史卡片及交互状态。

---

## 3. 非功能与安全设计

- **无服务端依赖**：模型请求与公开数据查询由客户端直连，不将任何 API Key 打包进发布产物。
- **容错降级**：若模型未返回合法卡片结构，自动平滑降级为普通富文本/Markdown 气泡展示。
- **多端自适应**：优先保障 **iOS 与 Android 移动端**竖屏触控及安全区体验（注：iOS 真机编译与打包需在 macOS + Xcode 环境下进行），同时兼顾 Windows 桌面与 Web 宽屏布局。

---

## 4. 开发里程碑

- **M1：UI 原型与卡片动效** — 搭建目录结构、深色/毛玻璃主题、对话流框架、本地演示模式与 4 张交互卡片原型。
- **M2：BYOK 设置页与大模型接入** — 完成 `flutter_secure_storage` 密钥存储、设置页模板与测活、SSE 流式对话 + Tool Calling 动态出卡。
- **M3：持久化与真实能力增强** — 接入本地数据库保存历史卡片状态、接入真实公开天气 API，打磨 Shimmer 与语音波形动效。

---

## 5. 本地运行

```bash
flutter pub get
flutter analyze
flutter run
```
