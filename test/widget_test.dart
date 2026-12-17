import 'package:auracard/chat_session.dart';
import 'package:auracard/chat_widgets.dart';
import 'package:auracard/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  final send = find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == '发送',
  );

  testWidgets('appearance follows the system and can be overridden in chat', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final chat = find.byType(ChatPage);
    Brightness brightness() => Theme.of(tester.element(chat)).brightness;
    expect(brightness(), Brightness.dark);
    expect(find.bySemanticsLabel('AuraCard 动态卡片交互展示'), findsOneWidget);

    await tester.tap(find.text('聊聊天气'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    await tester.tap(find.byTooltip('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
    expect(find.text('下雨前觉得闷，通常和湿度有关。'), findsOneWidget);

    await tester.tap(find.byTooltip('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
  });

  testWidgets('demo chat streams text and can reset the conversation', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('聊聊天气'));
    await tester.pump();
    expect(find.text('为什么下雨前会觉得闷热？'), findsOneWidget);
    expect(find.text('正在准备回复'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.textContaining('下雨'), findsWidgets);
    expect(find.byTooltip('停止生成'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('下雨前觉得闷'), findsOneWidget);
    expect(send, findsOneWidget);

    await tester.tap(find.text('新对话'));
    await tester.pump();
    expect(find.text('今天想聊点什么？'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), '你好');
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.tap(find.byTooltip('停止生成'));
    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('我们从'), findsOneWidget);
    expect(find.text('已停止生成'), findsOneWidget);
    expect(find.textContaining('从一个具体的小细节说起'), findsNothing);
    expect(send, findsOneWidget);
  });

  testWidgets('reopens the saved chat and continues with the saved checklist', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('做个清单'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('周末徒步装备'), findsOneWidget);
    expect(find.text('已完成 0 / 4'), findsOneWidget);

    final firstTask = find.text('确认路线和返程时间');
    await tester.tap(firstTask);
    await tester.pumpAndSettle();
    expect(find.text('已完成 1 / 4'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.25,
    );

    await tester.tap(find.byTooltip('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(find.text('已完成 1 / 4'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('帮我列一份周末徒步装备清单。'), findsOneWidget);
    expect(find.text('周末徒步装备'), findsOneWidget);
    expect(find.text('已完成 1 / 4'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.ancestor(
              of: firstTask,
              matching: find.byType(CheckboxListTile),
            ),
          )
          .value,
      isTrue,
    );

    await tester.tap(find.text('帮我看看剩下的'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      find.text('还有 3 项待完成：查看天气并下载离线地图、准备饮用水和补给、带上薄外套和简易急救包。'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('新对话'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('今天想聊点什么？'), findsOneWidget);
    expect(find.text('周末徒步装备'), findsNothing);

    await tester.tap(find.text('聊聊天气'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('会话历史'));
    await tester.pumpAndSettle();

    final checklistSession = find.widgetWithText(ListTile, '帮我列一份周末徒步装备清单。');
    final weatherSession = find.widgetWithText(ListTile, '为什么下雨前会觉得闷热？');
    expect(tester.widget<ListTile>(weatherSession).selected, isTrue);
    expect(
      tester.getTopLeft(weatherSession).dy,
      lessThan(tester.getTopLeft(checklistSession).dy),
    );
    await tester.tap(checklistSession);
    await tester.pumpAndSettle();
    expect(find.text('已完成 1 / 4'), findsOneWidget);
    expect(find.text('下雨前觉得闷，通常和湿度有关。'), findsNothing);
    expect(find.textContaining('还有 3 项待完成'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.textContaining('还有 3 项待完成'), findsOneWidget);
    await tester.tap(find.byTooltip('会话历史'));
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(checklistSession).selected, isTrue);
    await tester.tap(weatherSession);
    await tester.pumpAndSettle();
    expect(find.text('下雨前觉得闷，通常和湿度有关。'), findsOneWidget);
    expect(find.text('周末徒步装备'), findsNothing);
  });

  testWidgets(
    'legacy saved conversation remains in history after starting fresh',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'auracard.active_chat.v1':
                '[{"text":"以前的问题","fromUser":true,"stopped":false},'
                '{"text":"以前的回复","fromUser":false,"stopped":false}]',
          });
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.text('以前的回复'), findsOneWidget);

      await tester.tap(find.text('新对话'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.text('今天想聊点什么？'), findsOneWidget);
      await tester.tap(find.byTooltip('会话历史'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '以前的问题'));
      await tester.pumpAndSettle();
      expect(find.text('以前的回复'), findsOneWidget);
    },
  );

  testWidgets('renames and deletes a session with confirmation', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'auracard.active_chat.v1':
              '[{"text":"原会话","fromUser":true,"stopped":false},'
              '{"text":"历史正文","fromUser":false,"stopped":false}]',
        });
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('会话历史'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('管理会话'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重命名'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '会话名称'), '旅行安排');
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, '旅行安排'), findsOneWidget);

    await tester.tap(find.byTooltip('管理会话'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, '旅行安排'), findsOneWidget);

    await tester.tap(find.byTooltip('管理会话'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('发出第一条消息后，会话会保存在这里。'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('历史正文'), findsNothing);
  });

  testWidgets('the four demo card types can render in one reply', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '请给我徒步清单、天气卡、出行对比和快捷选项。');
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('周末徒步装备'), findsOneWidget);
    expect(find.text('本地演示天气'), findsOneWidget);
    expect(find.text('高铁'), findsOneWidget);
    expect(find.text('规划路线'), findsOneWidget);

    await tester.ensureVisible(find.text('高铁'));
    await tester.tap(find.text('高铁'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('关于「周末出行方式」，我选择「高铁」。请帮我按这个方案继续安排。'), findsOneWidget);
    expect(find.text('已选择'), findsOneWidget);

    await tester.ensureVisible(find.text('规划路线'));
    await tester.tap(find.text('规划路线'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('关于「想从哪里开始？」，我选择「规划路线」。请继续。'), findsOneWidget);
    expect(find.textContaining('好，我们从「规划路线」开始。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all six new interactive cards render and respond to actions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      '给我行程时间轴、预算图表和25分钟番茄计时。',
    );
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('周末杭州轻松日程'), findsOneWidget);
    expect(find.text('周末旅行预算分布'), findsOneWidget);
    expect(find.text('25 分钟专注计时'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      '给我英语闪卡、预算试算和偏好定制。',
    );
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('实用英语短语速记'), findsOneWidget);
    expect(find.text('出行预算实时试算'), findsOneWidget);
    expect(find.text('定制你的周末玩法偏好'), findsOneWidget);
    expect(find.text('2700元'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 520));
    await tester.pumpAndSettle();
    await tester.tap(find.text('play it by ear'));
    await tester.pumpAndSettle();
    expect(find.text('见机行事；到时候再看情况决定。'), findsOneWidget);

    await tester.tap(find.byTooltip('回到最新消息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自然风光'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('提交偏好'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.textContaining('自然风光'), findsWidgets);

    final list = tester.widget<ListView>(find.byType(ListView));
    final beforeScroll = list.controller!.offset;
    await tester.drag(find.byType(ListView), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(list.controller!.offset, lessThan(beforeScroll));
    expect(find.byTooltip('回到最新消息'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('draft, summary, and code cards render and support actions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      '帮我写周报草稿、总结需求要点，再给一段Git命令代码。',
    );
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('工作周报精简草稿'), findsOneWidget);
    expect(find.text('需求评审核心摘要'), findsOneWidget);
    expect(find.text('Git 交互式清理与提交回溯'), findsOneWidget);
    expect(find.text('BASH'), findsOneWidget);

    await tester.tap(find.text('复制代码'));
    await tester.pump();
    expect(find.text('已复制'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('复制代码'), findsOneWidget);

    await tester.tap(find.text('解释原理'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      find.text('针对上面的「Git 交互式清理与提交回溯」（bash），请帮我解释原理。'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('attaches and sends images, toggles web search, and switches models', (
    tester,
  ) async {
    const pixelPng =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'auracard.models.v1':
              '{"activeId":null,"profiles":[{"id":"p1","name":"测试视觉","base":"https://example.test/v1","model":"gpt-4.1-mini","tools":true}]}',
        });

    await tester.pumpWidget(
      AuraCardApp(
        sessionStore: ChatSessionStore.inPreferences(),
        loopHero: false,
        requirePrivacyConsent: false,
        pickImage: (_) async =>
            const ChatImage(mimeType: 'image/png', dataBase64: pixelPng),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('联网搜索'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('本地演示').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('测试视觉'));
    await tester.pumpAndSettle();
    expect(find.text('测试视觉'), findsWidgets);

    await tester.tap(find.text('测试视觉').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('本地演示').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('添加图片或文件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('从相册选择图片'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('移除图片'), findsOneWidget);

    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('图片识图分析示例'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 520));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsWidgets);

    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('关闭预览'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭预览'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('table card renders cleanly and triggers row follow-up', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '给我一个排班表格明细');
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('本周重点任务排期表'), findsOneWidget);
    expect(find.text('表格卡片引擎'), findsOneWidget);

    await tester.tap(find.text('复制表格'));
    await tester.pump();
    expect(find.text('已复制'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('表格卡片引擎'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      find.text('围绕「本周重点任务排期表」里的「周四 · 表格卡片引擎 · 已完成 · 支持多列与复制」，帮我展开说明一下。'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('searches conversation history by title, message, and card text', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'auracard.chat_history.v2':
              '{"activeId":2,"sessions":['
              '{"id":2,"title":"日常闲聊","messages":[{"text":"你好呀","fromUser":true,"stopped":false},{"text":"今天想聊点什么","fromUser":false,"stopped":false}]},'
              '{"id":1,"title":"户外计划","messages":[{"text":"周末去爬山","fromUser":true,"stopped":false},{"text":"给你整理好了","fromUser":false,"stopped":false,"cards":[{"card_type":"checklist","payload":{"title":"徒步装备","items":["冲锋衣","离线地图"],"completed":[]}}]}]}'
              ']}',
        });

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('会话历史'));
    await tester.pumpAndSettle();

    final searchField = find.widgetWithText(TextField, '搜索标题、聊天内容或卡片关键词');
    expect(searchField, findsOneWidget);

    await tester.enterText(searchField, '冲锋衣');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('户外计划'), findsOneWidget);
    expect(find.text('日常闲聊'), findsNothing);

    await tester.enterText(searchField, '不存在的词');
    await tester.pumpAndSettle();
    expect(find.text('没有找到包含「不存在的词」的会话。'), findsOneWidget);

    await tester.tap(find.byTooltip('清除搜索'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(2));

    await tester.enterText(searchField, '爬山');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('周末去爬山'), findsOneWidget);
    expect(find.text('徒步装备'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animated hero showcase loops smoothly and triggers demo cards', (
    tester,
  ) async {
    await tester.pumpWidget(
      AuraCardApp(
        sessionStore: ChatSessionStore.inPreferences(),
        requirePrivacyConsent: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('对话即卡片 · 点击试玩'), findsOneWidget);

    await tester.tap(find.text('行程时间轴'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('周末杭州轻松日程'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets(
      'mobile chat keeps a full-width reading column at ${size.width}',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(_app());
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('今天想聊点什么？')).dx, closeTo(20, 1));

        final prompts = ['聊聊天气', '写个故事', '做个清单'];
        final promptCenters = [
          for (final prompt in prompts) tester.getCenter(find.text(prompt)).dy,
        ];
        expect(promptCenters.toSet(), hasLength(1));
        expect(tester.widget<IconButton>(send).onPressed, isNull);

        await tester.tap(find.text(prompts.first));
        await tester.pump();
        await tester.pump(const Duration(seconds: 4));
        await tester.pump();
        final paragraph = find.text('下雨前觉得闷，通常和湿度有关。');
        expect(tester.getSize(paragraph).width, closeTo(size.width - 40, 1));

        for (var turn = 0; turn < 3; turn++) {
          await tester.enterText(find.byType(TextField), '写个故事');
          await tester.pump();
          await tester.tap(send);
          await tester.pump();
          await tester.pump(const Duration(seconds: 4));
          await tester.pump();
        }
        final timeline = find.byType(ListView);
        await tester.drag(timeline, const Offset(0, 360));
        await tester.pumpAndSettle();
        expect(find.byTooltip('回到最新消息'), findsOneWidget);
        await tester.tap(find.byTooltip('回到最新消息'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('回到最新消息'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'first-launch privacy consent dialog persists acceptance and can be reviewed in settings',
    (tester) async {
      await tester.pumpWidget(
        AuraCardApp(
          sessionStore: ChatSessionStore.inPreferences(),
          loopHero: false,
          requirePrivacyConsent: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('隐私政策与使用协议'), findsOneWidget);
      expect(find.text('同意并继续'), findsOneWidget);

      await tester.tap(find.text('同意并继续'));
      await tester.pumpAndSettle();
      expect(find.text('隐私政策与使用协议'), findsNothing);

      // Re-open app: dialog stays dismissed once accepted.
      await tester.pumpWidget(
        AuraCardApp(
          sessionStore: ChatSessionStore.inPreferences(),
          loopHero: false,
          requirePrivacyConsent: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('隐私政策与使用协议'), findsNothing);

      // Can still review it inside Model Settings.
      await tester.tap(find.byTooltip('模型设置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('隐私政策与使用协议'));
      await tester.pumpAndSettle();
      expect(find.text('我知道了'), findsOneWidget);
      await tester.tap(find.text('我知道了'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders collapsible reasoning panel and supports regenerate and delete actions',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'auracard.chat_history.v2':
                '{"activeId":1,"sessions":[{"id":1,"messages":['
                '{"text":"你好呀","fromUser":true,"stopped":false},'
                '{"text":"这是原始回答","fromUser":false,"stopped":false,"reasoning":"先梳理核心逻辑。"}'
                ']}]}',
          });

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.textContaining('思考过程'), findsOneWidget);
      expect(find.text('先梳理核心逻辑。'), findsNothing);

      await tester.tap(find.textContaining('思考过程'));
      await tester.pumpAndSettle();
      expect(find.text('先梳理核心逻辑。'), findsOneWidget);

      await tester.tap(find.byTooltip('重新生成'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('这是原始回答'), findsNothing);
      expect(find.textContaining('我们从「你好呀」聊起吧'), findsOneWidget);

      await tester.tap(find.byTooltip('删除回复'));
      await tester.pumpAndSettle();
      expect(find.textContaining('我们从「你好呀」聊起吧'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'attaches a code file, triggers summary card, and previews file content',
    (tester) async {
      await tester.pumpWidget(
        AuraCardApp(
          sessionStore: ChatSessionStore.inPreferences(),
          loopHero: false,
          requirePrivacyConsent: false,
          pickFile: () async => const ChatAttachment(
            name: 'counter.dart',
            textContent: 'int increment(int n) => n + 1;',
            sizeBytes: 30,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('添加图片或文件'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加代码或文档'));
      await tester.pumpAndSettle();
      expect(find.text('counter.dart'), findsOneWidget);

      await tester.tap(send);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('文档概览：counter.dart'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, 520));
      await tester.pumpAndSettle();

      final userFileChip = find.descendant(
        of: find.byType(UserMessageBubble),
        matching: find.text('counter.dart'),
      );
      await tester.tap(userFileChip);
      await tester.pumpAndSettle();
      expect(find.text('int increment(int n) => n + 1;'), findsOneWidget);
      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'timer card resumes countdown accurately from saved endAtEpochMs',
    (tester) async {
      final futureEnd =
          DateTime.now().millisecondsSinceEpoch + const Duration(seconds: 120).inMilliseconds;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'auracard.chat_history.v2':
                '{"activeId":1,"sessions":[{"id":1,"messages":['
                '{"text":"开始专注","fromUser":true,"stopped":false},'
                '{"text":"好的","fromUser":false,"stopped":false,"cards":[{"card_type":"timer","payload":{"title":"番茄专注","minutes":25,"remainingSeconds":900,"endAtEpochMs":$futureEnd}}]}'
                ']}]}',
          });

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('番茄专注'), findsOneWidget);
      expect(find.text('进行中'), findsOneWidget);
      // Should reflect ~02:00 remaining rather than the stale 15:00 snapshot.
      expect(find.text('15:00'), findsNothing);
      await tester.tap(find.text('暂停'));
      await tester.pumpAndSettle();
      expect(find.text('已暂停'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'exports JSON/Markdown and imports backup sessions via history sheet',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'auracard.chat_history.v2':
                '{"activeId":1,"sessions":[{"id":1,"title":"现有对话","messages":['
                '{"text":"第一条","fromUser":true,"stopped":false},'
                '{"text":"收到","fromUser":false,"stopped":false}'
                ']}]}',
          });

      const importedJson =
          '{"format":"auracard.backup.v1","activeId":9,'
          '"sessions":[{"id":9,"title":"导入的备份会话","messages":['
          '{"text":"备份提问","fromUser":true,"stopped":false},'
          '{"text":"备份回答","fromUser":false,"stopped":false}'
          ']}]}';

      await tester.pumpWidget(
        AuraCardApp(
          sessionStore: ChatSessionStore.inPreferences(),
          loopHero: false,
          requirePrivacyConsent: false,
          pickBackupJson: () async => importedJson,
        ),
      );
      await tester.pumpAndSettle();

      // Export JSON
      await tester.tap(find.byTooltip('会话历史'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('备份与导出'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出全部备份 (JSON)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('已复制完整 JSON 备份'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      // Export Markdown
      await tester.tap(find.byTooltip('会话历史'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('备份与导出'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出为 Markdown'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('已复制 Markdown'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      // Import JSON
      await tester.tap(find.byTooltip('会话历史'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('备份与导出'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入备份 (JSON)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('已导入 1 个历史会话'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      await tester.tap(find.byTooltip('会话历史'));
      await tester.pumpAndSettle();
      expect(find.text('导入的备份会话'), findsOneWidget);
      expect(find.text('现有对话'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

AuraCardApp _app() => AuraCardApp(
  sessionStore: ChatSessionStore.inPreferences(),
  loopHero: false,
  requirePrivacyConsent: false,
);
