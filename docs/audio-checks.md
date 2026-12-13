# 大提琴练琴房音频回归检查

## 项目中已有的记录

旧版修复主要记录在 Git 提交信息和实现中。可从下表找到与现场故障相近的改动。这些记录没有附带手机型号、音频路由和出错时的系统日志，无法据此单独判定某次断音的原因。

| 现象 | 相关历史 |
| --- | --- |
| 静音、漏音 | [双通道播放](https://github.com/Mession18/MusicTrainer/commit/2bf648d)、[音符掉音](https://github.com/Mession18/MusicTrainer/commit/233e287) |
| 起音或尾音爆响 | [波形和节拍音](https://github.com/Mession18/MusicTrainer/commit/41961b8)、[限幅与防自触发](https://github.com/Mession18/MusicTrainer/commit/effcac9) |
| 跟练时拾音被压制 | [分开示范与拾音、尾部补静音](https://github.com/Mession18/MusicTrainer/commit/36322e9)、[跟节拍拾音](https://github.com/Mession18/MusicTrainer/commit/3eefdbf) |

## 可重复的自动检查

在项目根目录运行以下命令。

```sh
flutter test test/audio_engine_test.dart test/recording_session_test.dart
flutter test test/history_diagnostics_test.dart test/small_screen_test.dart
flutter test test/midi_import_test.dart test/score_import_history_test.dart test/import_screen_test.dart
flutter test test/acoustic_feedback_test.dart test/book_three_phrases_test.dart test/daily_plan_test.dart test/bow_painter_test.dart
```

测试包括合成信号的音准误差、长音和重复音的波形、休止与循环边界、播放器取消和恢复、权限弹窗期间退出、原生录音流中断、回听的长度与清除。模拟录音流走实际音高分析代码。测试无法代替手机扬声器、蓝牙路由和真实琴声的听感检查。

## v1.6.0 伴奏与智能跟速

```sh
flutter test test/piano_arrangement_test.dart test/piano_audio_test.dart test/tempo_follower_test.dart
flutter test test/practice_drill_test.dart test/book_four_phrases_test.dart
```

1. 用 [《溪边散步》](../examples/Riverside.mid) 的 Cello 音轨，点钢琴图标选「MIDI 原轨」。听示范时确认钢琴和弦与大提琴同步，选区从跨线延音处切入。换「仅钢琴」或「钢琴与节拍」跟练。对比带耳机和外放，留意伴奏是否被麦克风误识别。
2. 在「跟节拍」以 80 BPM 开启智能跟速，先按拍拉几个不同的音，再保持略快或略慢的速度。谱面应平滑调整，显示 68–92 BPM 以内的数值。每次调整不超过基准速度的 4.5%。连续同音、休止、孤立的错音和过短信号不能单独决定新速度。停下来时需主动暂停。按固定速度重新示范，确认上次的速度没有残留。
3. 点「逐音反馈」，按小节、拍位和音名找一次偏高、偏低或长音不稳的位置。选择一组短练习后应能回到原段与基准速度。用第四册《第一组曲 · 小步舞曲 II》第 3 句检查换把与连弓，体会半把和二把的指距。

自动测试用应用采样生成基准速度 0.92 和 1.08 倍的旋律，经 44.1 kHz PCM 与 YIN 检测后交给跟速逻辑。另用独立的 Android 模拟器测试程序调用同一播放服务，根据媒体位置和时钟的两秒变化量，测得目标 1.12、0.87 倍时约为 1.13、0.86 倍，停止后重播为 1.00 倍。Android 通过 [PlaybackParams](https://developer.android.com/reference/android/media/PlaybackParams) 调整播放速度。两组测试分别检查识别与播放，未验证真琴到扬声器的端到端延迟。

模拟器安装包已检查 v1.5.0 原有导入谱的钢琴轨、示范不开麦、钢琴与节拍跟练同时拾音、后台释放、静音无评分、第四册选句和播放。宿主输入输出已禁用。真机爆音、蓝牙延迟、钢琴串音和自动配和弦的音乐性需要试听验证。

## v1.5.0 自选谱与跟拍检查

- 从「曲谱 → 导入」选择 [Riverside.mid](../examples/Riverside.mid)。试听大提琴后改选钢琴低音，原示范应停止，麦克风保持关闭。切回大提琴，听第 1、2 小节交界的 B3。跨线时只有一次起音，单独从第二小节开始应听到新的起音。测试会把同音跨线的波形和不分小节的长音做比较。
- 在「每日计划」把第 3 项换成这份谱，关闭重开后应保留当天选择。跟拍时打开节拍器，退出到后台。Android 应释放播放和录音，回来仍处于暂停。对比耳机和外放，留意延迟、串音及切换声部后是否有残留声音。
- 跟拍报告中的起音偏晚要求延后至少 180 毫秒且达到音长的 22%。长音偏短按发声占比不足 65% 计算。长音稳定比较中段与自身音高中位数的差值。衔接间隙检查相邻音之间连续至少 200 毫秒未识别出音高的情况。休止、延音线和暂停应隔开判断。试拉揉弦、弱奏和慢换弓，对比回听。设备延迟也会影响结果，不能据此判断抢拍或实际弓法。

版本检查采用 Android 模拟器，从 v1.4.0 覆盖升级，核对系统选文件、MIDI 分轨预览和跟拍、MuseScore 导入和示范、每日换曲和后台释放。另用 800 小节、6400 音的合成 MIDI 检查长谱导入与跳转。模拟器关闭了宿主音频，未测实际听感。自动化测试用模拟 PCM 通过应用的音高检测，并检查长谱局部绘制与整谱同一区域的图像一致。

MuseScore 兼容检查使用上游的 [anacrusic.mscz](https://github.com/musescore/MuseScore/blob/4c62a8532af9c4e20c377ea609386d8e60577807/vtest/scores/anacrusic.mscz) 和 [beams-24.mscz](https://github.com/musescore/MuseScore/blob/4c62a8532af9c4e20c377ea609386d8e60577807/vtest/scores/beams-24.mscz)。两个原包与包内的 MSCX 各自匹配，分别为 6 小节 14 音和 10 小节 30 音。测试样本未随应用分发。MIDI 格式参考 [MIDI Association 的标准 MIDI 文件说明](https://midi.org/standard-midi-files)与 [SMF 字段说明](https://midi.community/docs/smf/)。

## v1.4.0 分句检查

Android 模拟器从 v1.3.0 覆盖升级，核对了《轻舟荡漾》的复习标记与第 2 句续练。使用第二册《第一小步舞曲》第 2 句检查示范、逐音练、跟节拍和后台释放。模拟器禁用了宿主音频，系统可以报告播放和录音的运行状态，无法由此评估真琴音准、手机声学延迟、爆音或外放串音。

- 在《快乐的农夫》第 2 句听弱起，确认最后一声预备拍到起弓只隔半拍，接着第一拍落在 C。换到《猎人合唱》，比较快弓时是否抢拍。
- 在《第一小步舞曲》第 2 句对照连弓线和琴声。把 A–B 的 A 设在连弓中间，选段应有清楚的首音。换句、切到后台及再打开时不应自行重新拾音。
- 用真琴在相邻两音间故意偏高，再重复一轮。留意「逐音拆练这两音」之后，回到原段跟拍能否比较拆练前后同一段的成绩。静音和手动中断的音不应触发两音拆练。

## 手机上怎样复查

| 操作 | 应当看到或听到的结果 |
| --- | --- |
| 冷启动，点「开始第一课」，选「听示范」并播放 | 不请求麦克风。四根空弦依次发声，长音没有中途消失，谱面跟随播放。 |
| 示范中点谱面跳转，快速暂停、继续，返回首页 | 旧音不会延迟重播，暂停和退出后声音停止。留意跳转位置是否有短促爆响。 |
| 选「跟节拍」，拒绝一次录音权限，再去设置授权并重试 | 拒绝后仍能试听。授权后能看见四拍预备，演奏时有音高反馈。 |
| 分别用「仅节拍器」「静音」练习，再戴耳机试「琴声与节拍」 | 能同时听伴音和看到自己的音高反馈。停弓时不应因耳机里的示范而自动得分。 |
| 将 A、B 设在同一小节内，连续练三轮，再切到后台 | 不应夹入 B 后的音，也不应每轮重新申请麦克风。切后台后停止收音和播放，返回时手动继续。 |
| 逐音练连续同音，先维持长音，再短暂停弓重拉 | 一个持续音不能连续过关。完整演奏后显示逐音进度，跟节拍的音准率保持原值。 |
| 打开「练后回听录音」，拉一段后暂停并查看本轮报告 | 可以回听、停止，关闭报告后不再播放。关闭此选项重练时不应出现回听按钮。 |

若能复现，请记录机型、系统版本、应用版本、输出设备、模式、曲名和小节、速度、是否开启回听，以及发生前最后一次操作。优先对比外放和有线耳机，区分扬声器串音与播放中断。
