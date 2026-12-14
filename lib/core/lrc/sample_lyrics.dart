// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// 内置示例歌词条目。
class SampleLyricsEntry {
  const SampleLyricsEntry({required this.fileName, required this.content});

  final String fileName;
  final String content;
}

/// 三首为本应用原创撰写的示例歌词（不含任何商业歌曲版权文本），
/// 分别覆盖：中文 + 拼音、日文 + 罗马音 + 中文译文、英文 + 中文译文。
///
/// 点「载入示例歌词」时与普通 .lrc 一样走 LrcImporter 解析管道。
class SampleLyrics {
  const SampleLyrics._();

  static const List<SampleLyricsEntry> samples = <SampleLyricsEntry>[
    SampleLyricsEntry(
      fileName: '纸灯（中文示例）.lrc',
      content: '''
[ti:纸灯]
[ar:示例歌词]
[00:04.00]纸灯浮在河面上
[00:04.00]zhǐ dēng fú zài hé miàn shàng
[00:08.50]我把没写完的信折好
[00:08.50]wǒ bǎ méi xiě wán de xìn zhé hǎo
[00:13.00]风从桥洞慢慢穿过
[00:13.00]fēng cóng qiáo dòng màn màn chuān guò
[00:17.50]带走一整天的喧闹
[00:17.50]dài zǒu yī zhěng tiān de xuān nào
[00:22.00]你说等灯再亮一会儿
[00:22.00]nǐ shuō děng dēng zài liàng yī huìr
[00:26.50]就把名字写进水面
[00:26.50]jiù bǎ míng zi xiě jìn shuǐ miàn
[00:31.00]纸灯浮在河面上
[00:31.00]zhǐ dēng fú zài hé miàn shàng
[00:36.00]我们慢慢走回家
[00:36.00]wǒ men màn màn zǒu huí jiā
''',
    ),
    SampleLyricsEntry(
      fileName: '朝の駅（日文示例）.lrc',
      content: '''
[ti:朝の駅]
[ar:示例歌词]
[00:05.00]朝の駅で君を待つ
[00:05.00]asa no eki de kimi wo matsu
[00:05.00]在清晨的车站等你
[00:10.00]白い息が空に消える
[00:10.00]shiroi iki ga sora ni kieru
[00:10.00]白色的气息消散在天空
[00:15.00]ポケットの中で手を握る
[00:15.00]poketto no naka de te wo nigiru
[00:15.00]把手揣在口袋里握紧
[00:20.00]始発のベルが鳴る
[00:20.00]shihatsu no beru ga naru
[00:20.00]首班车的铃声响起
[00:25.00]もう少しだけここにいよう
[00:25.00]mou sukoshi dake koko ni iyou
[00:25.00]再在这里多待一会儿吧
[00:30.00]網戸越しの風が吹く
[00:30.00]amado goshi no kaze ga fuku
[00:30.00]隔着纱窗的风吹过来
''',
    ),
    SampleLyricsEntry(
      fileName: 'Narrow Street（英文示例）.lrc',
      content: '''
[ti:Narrow Street]
[ar:Sample Lyrics]
[00:05.00]The narrow street is waking slow
[00:05.00]窄窄的街道慢慢醒来
[00:10.00]A kettle sings behind the door
[00:10.00]门后传来水壶的鸣响
[00:15.00]We carry morning in our hands
[00:15.00]我们把清晨捧在手上
[00:20.00]And walk until the shadows grow
[00:20.00]一直走到影子变长
[00:25.00]Somewhere a piano starts to play
[00:25.00]远处有钢琴开始弹奏
[00:30.00]And the daylight stays a little more
[00:30.00]日光也愿意多停留一会儿
''',
    ),
  ];
}
