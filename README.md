# AuraCard — AI 动态卡片随身助理

一款**无后端、纯 Flutter 客户端、支持 BYOK（Bring Your Own Key）** 的 AI 随身助理。

通过 **OpenAI 兼容流式接口（SSE + Function Calling / DSML 工具解析）+ 原生 Flutter 动态卡片引擎**，将对话内容实时转化为可点击、可交互的原生 UI 卡片，兼顾 **Android / iOS 移动端** 与 **Windows / Web** 自适应体验。

---

## 核心特性

### 1. BYOK 模型配置中心与快捷切换
- **多配置管理**：支持保存多组 `配置名称 / Base URL / API Key / Model`，并支持一键启用/禁用工具调用（`tools`）。
- **内置常用模板**：预置 **OpenAI**、**DeepSeek**、**火山方舟**、**Ollama** 模板，支持自动拉取 `/v1/models` 列表与轻量连通性测试。
- **输入框快捷切换**：聊天页下方胶囊条可直接切换**本地演示**或已配置的在线模型。
- **密钥安全存储**：API Key 通过 `flutter_secure_storage` 写入系统级安全凭据库（Android Keystore / iOS Keychain / Windows Credential Manager），聊天记录与普通配置中不落明文密钥。

### 2. 15 种原生动态卡片引擎
在同一条 AI 回复中支持**流式正文（含 Markdown 表格美化）+ 思维链折叠 + 多张交互卡片**混排，并在工具调用参数到达时展示骨架屏过渡与弹簧入场动画：

1. **交互式清单卡（`checklist_card`）**：可勾选完成与进度联动，状态实时持久化。
2. **动态天气卡（`weather_card`）**：基于 Open-Meteo 公开接口展示实时温度与 3–16 日预报，支持切换详细天气现象。
3. **方案对比卡（`comparison_card`）**：横向/结构化展示多方案优缺点与推荐高亮。
4. **快捷引导卡（`action_card`）**：可点击选项直接继续发起上下文追问。
5. **行程时间轴卡（`timeline_card`）**：分时段日程清单，支持展开详情与标记完成。
6. **数据图表卡（`chart_card`）**：交互式柱状/折线数据可视化与点击高亮。
7. **专注计时卡（`timer_card`）**：支持 `endAtEpochMs` 墙钟时间戳持久化，切换会话或返回桌面后不丢秒，结束触发触感与完成提示。
8. **知识闪卡（`flashcard_card`）**：3D 翻转正反面卡片与记忆切换。
9. **交互试算器（`calculator_card`）**：多滑块参数实时计算预算、配速与分摊结果。
10. **偏好定制卡（`preference_card`）**：结构化多维度偏好选择并一键汇总追问。
11. **文案草稿卡（`draft_card`）**：邮件、通知、PR 描述等结构化文稿生成与一键复制。
12. **重点摘要卡（`summary_card`）**：提炼标题、核心结论、关键指标与标签。
13. **代码片段卡（`code_card`）**：带语言标签的代码与命令块展示及一键复制。
14. **联网检索卡（`search`）**：展示公开检索摘要列表，点击条目可直接基于链接抓取正文并追问。
15. **结构化表格卡（`table_card`）**：多列清单排班表、支持复制表格及按行点击继续展开。

### 3. 多模态附件、联网检索与对话增强
- **多轮联网检索 + 网页正文提取**：免外部搜索 API Key，并行聚合公开检索（Bing / 360 / DuckDuckGo / Wikipedia / GitHub），配合内置 SSRF 防护的 `web_fetch` 读取网页正文，供模型连续多轮工具推理（并兼容 DeepSeek `<||DSML||` 工具语法流式过滤与解析）。
- **图片与文档上传**：支持相册选图、拍照识图（点击大图灯箱预览），以及基于 `file_selector` 上传 `.txt / .md / .json / .dart / .py / .js / .ts / .yaml / .csv / .sql` 等代码或文本文档（支持消息内预览全文与复制）。
- **流式思考过程与消息操作**：自动捕获 `reasoning_content` / `reasoning` 字段渲染可折叠“思考过程”面板；支持单条消息的复制、重新生成与删除。
- **上下文预算裁剪**：长对话自动限制历史轮次（最多 24 条 / 约 24,000 字符），且仅保留最近 2 组含图消息的完整图片编码，防止多模态长会话溢出。

### 4. 本地持久化、会话检索与备份
- **关系型 SQLite 与外置附件**（原生端）：使用 `sqlite3` 创建 `meta`、`sessions`、`messages` 三张关系表（支持从旧版单行快照无感迁移），图片附件二进制外置保存至数据库同级 `attachments/` 目录并在删除消息后自动清理孤立文件。
- **历史全文搜索**：支持按会话标题、聊天正文、代码/文件附件及卡片内部文字关键词检索并高亮匹配片段，支持重命名与二次确认删除。
- **导入与导出**：会话历史页支持 **导出全部备份 (JSON)**、**导出为 Markdown** 及 **导入备份 (JSON)**。

### 5. 合规弹窗与视觉主题
- **首次启动隐私与使用协议**：[privacy_dialog.dart](lib/privacy_dialog.dart) 说明本地数据存储、BYOK 密钥保护、联网/天气请求范围与媒体权限用途，并在模型设置页保留随时查看入口。
- **深浅双色自适应与定制品牌图标**：内置浅色（`#F4F3F6` 基底 / `#6B5387` 主色）与深色（`#181817` 基底 / `#C1B5D4` 主色）两套完整主题，配套自定义 Android 自适应图标、启动页、iOS / Web / Windows 应用图标。

---

## 目录结构概览

```text
lib/
├── main.dart                    # 应用入口、Theme、ChatPage 主状态与流式调度
├── chat_session.dart            # 会话/消息/图片/文件模型、备份序列化与缓存管理
├── session_database_native.dart # 原生 SQLite 关系表持久化、迁移与外置附件管理
├── session_database_web.dart    # Web 端持久化接口适配
├── model_config.dart            # 模型模板、Profile 校验与安全凭据存储
├── model_client.dart            # SSE 流式解析、思考流、工具调用与 DSML 解析
├── model_settings.dart          # BYOK 模型设置页与协议回看入口
├── web_search_client.dart       # 多源公开搜索聚合与 SSRF 防护网页正文提取
├── weather_client.dart          # Open-Meteo 地理编码与 3-16 日预报客户端
├── card_data.dart               # CardType 定义、Tool Schema 与参数校验
├── card_catalog.dart            # 卡片组件分发与骨架屏
├── card_shell.dart              # 通用卡片容器与交互样式
├── checklist_card.dart          # 清单卡
├── chart_card.dart              # 图表卡
├── content_cards.dart           # 草稿卡、摘要卡、代码卡、搜索卡、表格卡
├── interactive_cards.dart       # 时间轴、专注计时、闪卡、试算器、偏好卡
├── aura_hero_showcase.dart      # 欢迎页交互式动态卡片展示组件
├── composer_bar.dart            # 底部输入栏与多模态附件上传
├── chat_widgets.dart            # 消息气泡、思考过程折叠、Markdown 与矢量品牌徽标
├── history_sheet.dart           # 历史检索、管理与 JSON/Markdown 备份面板
├── privacy_dialog.dart          # 隐私政策与使用协议弹窗
└── demo_cards.dart              # 本地免 Key 演示卡片规则
```

---

## 本地运行与验证

- **环境要求**：Flutter `3.50.3+` / Dart `3.14.3+`

```bash
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build web --no-pub
flutter run
```

- 默认无需配置 API Key 即可体验**本地演示模式**（包含 14 类演示卡片、文档/图片示例以及输入「查询杭州实时天气」体验实时天气检索）。
- 在**模型设置**中选择模板或填入兼容 `/v1/chat/completions` 的接口与 Key 后，即可切换为真实大模型对话；公开服务要求使用 HTTPS，本机 Ollama 可使用 HTTP。
