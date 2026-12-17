import 'card_data.dart';
import 'chat_session.dart';

List<ChatCard> demoCards(
  String prompt, {
  List<ChatAttachment> files = const [],
}) {
  final cards = <ChatCard>[];
  if (prompt.contains('天气卡') || prompt.contains('天气演示')) {
    cards.add(
      CardRegistry.validate(CardType.weather, {
        'city': '杭州',
        'temperature': 20,
        'code': 2,
        'time': '示例',
        'demo': true,
        'days': [
          {'date': '今天', 'high': 22, 'low': 15},
          {'date': '明天', 'high': 23, 'low': 16},
          {'date': '后天', 'high': 20, 'low': 14},
        ],
      }),
    );
  }
  if (prompt.contains('出行对比') ||
      prompt.contains('对比方案') ||
      (prompt.contains('高铁') && prompt.contains('自驾'))) {
    cards.add(
      CardRegistry.validate(CardType.comparison, {
        'title': '周末出行方式',
        'recommendation': '高铁',
        'options': [
          {
            'name': '高铁',
            'pros': ['时间可预估', '一路可以休息'],
            'cons': ['需要接驳'],
          },
          {
            'name': '自驾',
            'pros': ['出发时间灵活', '方便带装备'],
            'cons': ['要考虑堵车和停车'],
          },
        ],
      }),
    );
  }
  if (prompt.contains('快捷选项') || prompt.contains('引导卡')) {
    cards.add(
      CardRegistry.validate(CardType.action, {
        'title': '想从哪里开始？',
        'options': ['规划路线', '整理装备', '估算预算'],
      }),
    );
  }
  if (prompt.contains('时间轴') ||
      prompt.contains('行程') ||
      prompt.contains('日程') ||
      prompt.contains('一日游') ||
      prompt.contains('计划')) {
    cards.add(
      CardRegistry.validate(CardType.timeline, {
        'title': '周末杭州轻松日程',
        'steps': [
          {
            'time': '09:00',
            'title': '西湖晨间漫步',
            'tag': '出行',
            'detail': '从断桥出发沿白堤步行，避开正午人流。',
          },
          {
            'time': '11:30',
            'title': '湖畔杭帮午餐',
            'tag': '餐饮',
            'detail': '提前线上取号，可节省约 25 分钟排队时间。',
          },
          {
            'time': '14:00',
            'title': '龙井村山径散步',
            'tag': '休闲',
            'detail': '茶园步道平缓阴凉，适合拍照与喝茶小憩。',
          },
          {
            'time': '17:30',
            'title': '宝石山看日落晚霞',
            'tag': '打卡',
          },
        ],
      }),
    );
  }
  if (prompt.contains('图表') ||
      prompt.contains('占比') ||
      prompt.contains('统计') ||
      prompt.contains('开销') ||
      prompt.contains('趋势')) {
    cards.add(
      CardRegistry.validate(CardType.chart, {
        'title': '周末旅行预算分布',
        'kind': 'bar',
        'unit': '元',
        'summary': '住宿与交通占总开销的 63%，适当提前预订可有效压低峰值成本。',
        'series': [
          {'label': '住宿', 'value': 680},
          {'label': '交通', 'value': 420},
          {'label': '餐饮', 'value': 380},
          {'label': '门票', 'value': 160},
          {'label': '机动', 'value': 120},
        ],
      }),
    );
  }
  if (prompt.contains('计时') ||
      prompt.contains('番茄') ||
      prompt.contains('倒计时') ||
      prompt.contains('专注') ||
      prompt.contains('定时')) {
    final match = RegExp(r'(\d{1,3})\s*分钟').firstMatch(prompt);
    final minutes = match != null
        ? (int.tryParse(match.group(1)!) ?? 25).clamp(1, 180)
        : 25;
    cards.add(
      CardRegistry.validate(CardType.timer, {
        'title': '$minutes 分钟专注计时',
        'minutes': minutes,
        'note': '放下一旁干扰，先专注推进手头这一件事。',
      }),
    );
  }
  if (prompt.contains('闪卡') ||
      prompt.contains('单词') ||
      prompt.contains('英语') ||
      prompt.contains('面试') ||
      prompt.contains('考考') ||
      prompt.contains('记忆')) {
    cards.add(
      CardRegistry.validate(CardType.flashcard, {
        'title': '实用英语短语速记',
        'cards': [
          {
            'front': 'play it by ear',
            'hint': '常用于出行或计划调整',
            'back': '见机行事；到时候再看情况决定。',
          },
          {
            'front': 'off the beaten path',
            'hint': '旅行找景点常用',
            'back': '人迹罕至的；小众不挤的好去处。',
          },
          {
            'front': 'call it a day',
            'hint': '工作学习收尾表达',
            'back': '今天就到这里，收工休息。',
          },
        ],
      }),
    );
  }
  if (prompt.contains('试算') ||
      prompt.contains('计算') ||
      prompt.contains('AA') ||
      prompt.contains('人均') ||
      prompt.contains('滑块')) {
    cards.add(
      CardRegistry.validate(CardType.calculator, {
        'title': '出行预算实时试算',
        'resultLabel': '预计总预算',
        'unit': '元',
        'formula': 'multiply',
        'params': [
          {
            'name': '同行人数',
            'unit': '人',
            'min': 1,
            'max': 8,
            'step': 1,
            'value': 2,
          },
          {
            'name': '行程天数',
            'unit': '天',
            'min': 1,
            'max': 10,
            'step': 1,
            'value': 3,
          },
          {
            'name': '人均日花费',
            'unit': '元',
            'min': 200,
            'max': 1500,
            'step': 50,
            'value': 450,
          },
        ],
      }),
    );
  }
  if (prompt.contains('偏好') ||
      prompt.contains('推荐') ||
      prompt.contains('定制') ||
      prompt.contains('挑选')) {
    cards.add(
      CardRegistry.validate(CardType.preference, {
        'title': '定制你的周末玩法偏好',
        'tags': ['自然风光', '美食探店', '轻松慢逛', '人文展览', '小众打卡'],
        'scaleLabel': '预算与节奏倾向',
        'scaleLow': '省钱佛系',
        'scaleHigh': '高配深度',
      }),
    );
  }
  if (prompt.contains('草稿') ||
      prompt.contains('文案') ||
      prompt.contains('邮件') ||
      prompt.contains('请假') ||
      prompt.contains('周报')) {
    cards.add(
      CardRegistry.validate(CardType.draft, {
        'title': '工作周报精简草稿',
        'category': '周报',
        'tone': '简洁清晰',
        'content':
            '本周重点推进了核心模块重构与接口联调，目前主流程测试已全部通过。\n\n下周计划完成灰度发布监控，并整理接口文档同步给协同团队。',
      }),
    );
  }
  if (prompt.contains('总结') ||
      prompt.contains('摘要') ||
      prompt.contains('纪要') ||
      prompt.contains('提炼') ||
      prompt.contains('要点')) {
    cards.add(
      CardRegistry.validate(CardType.summary, {
        'title': '需求评审核心摘要',
        'headline': '首期优先上线高频卡片与本地持久化，本周五完成内测收口。',
        'highlights': [
          {'label': '核心目标', 'value': '打通流式对话 + 卡片交互闭环'},
          {'label': '技术方案', 'value': '客户端直连模型 + 本地 SQLite 快照'},
          {'label': '风险项', 'value': '部分模型不支持 tools，需自动纯文本兜底'},
        ],
        'tags': ['版本里程碑', '架构评审', '客户端'],
      }),
    );
  }
  if (prompt.contains('代码') ||
      prompt.contains('脚本') ||
      prompt.contains('命令') ||
      prompt.contains('SQL') ||
      prompt.contains('sql') ||
      prompt.contains('Git') ||
      prompt.contains('git') ||
      prompt.contains('Docker') ||
      prompt.contains('docker') ||
      prompt.contains('正则')) {
    cards.add(
      CardRegistry.validate(CardType.code, {
        'title': 'Git 交互式清理与提交回溯',
        'language': 'bash',
        'code':
            'git log --oneline -n 8\ngit rebase -i HEAD~3\ngit push --force-with-lease',
        'note': '使用 --force-with-lease 可以在强推前校验远端是否有他人新提交，避免误覆盖。',
      }),
    );
  }
  if (prompt.contains('表格') ||
      prompt.contains('明细') ||
      prompt.contains('排班') ||
      prompt.contains('逐日')) {
    cards.add(
      CardRegistry.validate(CardType.table, {
        'title': '本周重点任务排期表',
        'headers': ['日期', '模块', '状态', '备注'],
        'rows': [
          ['周四', '表格卡片引擎', '已完成', '支持多列与复制'],
          ['周五', '真机回归验证', '进行中', '覆盖深浅色模式'],
          ['周六', '文档与收口', '待开始', '更新 README 卡片清单'],
        ],
        'note': '点击任意一行可针对该条目继续追问。',
      }),
    );
  }
  if (files.isNotEmpty) {
    final first = files.first;
    final lines = first.textContent.split('\n').length;
    cards.add(
      CardRegistry.validate(CardType.summary, {
        'title': '文档概览：${first.name}',
        'headline': '已读取 ${files.length} 份文件（主文件共 $lines 行，${first.sizeLabel}）。',
        'highlights': [
          for (final file in files.take(3))
            {
              'label': file.name,
              'value':
                  '${file.sizeLabel} · ${file.textContent.split('\n').length} 行',
            },
        ],
        'tags': ['文件解析', '本地预览'],
      }),
    );
  }
  return cards;
}
