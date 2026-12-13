# MusicTrainer · 大提琴练琴房

[下载 Android 测试版 APK](https://github.com/Mession18/MusicTrainer/releases/latest) · v1.6.0（构建号 7） · [开发计划](docs/roadmap.md) · [代码许可证](LICENSE)

用手机练习大提琴单音，支持内置课程和[自己的 MuseScore、MusicXML、MIDI 乐谱](#曲谱导入)。可以先听一遍旋律，再逐音找准指位，最后跟着节拍完整拉一段。练习报告会统计偏高、偏低和未识别的音符数量，并在发现音准偏差时提示需要慢练的小节。

<p>
  <img src="docs/screens/today.png" width="245" alt="续练导入的 MIDI 和每日计划入口">
  <img src="docs/screens/course.png" width="245" alt="分级课程与目标小节">
  <img src="docs/screens/study.png" width="245" alt="铃木伴学里的轻舟荡漾">
</p>

<img src="docs/screens/landscape.png" width="680" alt="横屏模式下的 A–B 片段循环">

## 安装与第一次练习

从发布页下载 APK，在 Android 手机上打开安装。此版延续旧版调试签名，供个人测试。自行编译的 APK 可能使用不同的调试证书，无法直接覆盖安装。卸载或清除数据可能丢失本地档案，请保留原始曲谱文件。

1. 在「今日」点「调音」，选择自动识别或指定 C、G、D、A 弦。需要拾音时再允许麦克风权限。
2. 第一次可从「空弦长弓」开始，也可在「课程」的 6 阶 24 课里选目标小节或全曲。打开「听辨、指法与自查」查看动作和复习目标。「工具」提供 5 分钟热身、把位专项和运弓练习。
3. 在练习页选择模式。点谱面可跳到指定音符，点 BPM 或「设置」可调整练习范围、A–B 循环、指板手型和音准轨迹。

| 模式 | 练习方法 |
| --- | --- |
| 听示范 | 用大提琴实录单音演奏谱面。点右上角设置切换「自然演奏」和「平稳示范」，无需麦克风。 |
| 逐音练 | 音高稳定后再进入下一音。遇到连续同音时先收音，再重新起弓。 |
| 跟节拍 | 四拍预备后开始。默认仅开节拍器，可选钢琴、大提琴、节拍或静音，安卓支持智能跟速。 |

练后可从报告回到难点小节，以原速的 75% 循环。点「本轮结束后看报告」再做原速复测，同一练习中可对比同片段的前后两轮。「成长」里能查看时长和练习记录，「今日」可继续上次练习，恢复小节范围、速度、循环和逐音模式。跟拍时根据有效拾音估算长音偏短和起音偏晚，弱音与设备延迟可能影响判断。

## 钢琴伴奏与智能跟速

[试听约 32 秒的合奏示范](https://github.com/Mession18/MusicTrainer/releases/download/v1.6.0/MusicTrainer-Cello-Piano.mp3)。先听《溪边散步》的 MIDI 钢琴原轨，约第 19 秒切换到《小星星》的自动分解和弦。两段都使用应用的离线音源。

1. 在「听示范」或「跟节拍」点右上角钢琴图标。打开 [Riverside.mid](examples/Riverside.mid) 的 Cello 旋律后，选「MIDI 原轨」即可保留钢琴和弦、力度和延音踏板。练习旋律会从伴奏选项中排除。可以指定另一条音轨用钢琴演奏，也可以一起播放识别出的多条钢琴轨。
2. 只有旋律时，试「轻柔和弦」或「分解和弦」。应用按调性、旋律和小节推测和声，可能与原曲不同，建议先听一遍。钢琴可单独调音量，使用[实录三角钢琴采样](docs/piano-samples.md)。
3. 想由自己担任独奏，可在「跟节拍」的伴音输出里选「仅钢琴」或「钢琴与节拍」，点「应用设置」，戴好耳机再开始。
4. 安卓的「智能跟速」根据连续稳定的换音微调伴奏和谱面，范围为基准速度的 ±15%。例如设为 80 BPM，实际范围为 68–92 BPM。长音、同音重复和音高证据不足时保持速度，停下来时请点暂停。播放大提琴伴音时关闭跟速，以免跟着示范调整。逐音练仍会等你拉准再前进。

<p>
  <img src="docs/screens/piano.png" width="235" alt="选 MIDI 钢琴原轨、音量和智能跟速">
  <img src="docs/screens/follow.png" width="235" alt="跟节拍练习前确认钢琴与节拍、基准 BPM">
  <img src="docs/screens/minuet.png" width="235" alt="第四册小步舞曲 II 第三句换把与连弓">
</p>

## 每日计划与练习反馈

点「今日 → 每日计划」，依次练空弦热身、难点复习和曲目片段。推荐参考之前的跟拍记录，当天保持不变。想练自己的曲子，点第 3 项「换一首」，选一份导入谱。当天跟节拍拉完指定片段、全部音符都被识别，即可完成一项，无需每个音都拉准。试听和逐音练不计入完成次数。

报告里点「查看计算依据」，可以看到哪些音参与了评估。跟拍反映起音偏晚和长音过短的情况，无法判定抢拍。长音稳定衡量演奏中段的音高波动，持续偏低也可能很稳定。衔接间隙是相邻音间未识别出琴声的次数，不能据此判断是否换弓。有效样本不足的指标会隐藏。

有足够的跟拍数据时，报告里会出现「逐音反馈」。可以定位到第几小节、第几拍和同拍内第几个音，查看音准偏差或起音、长音、衔接情况。优先展示最多 3 组原谱短练习，点进去逐音练，再点「回到原段跟练」检查节拍与时值。跟速与固定速度分开比较，跟速记录中显示基准速度。

## 铃木伴学

从「今日」或「课程」打开，按第 1–10 册查找 71 个学习项。每项含中文听辨任务、练法及可用练习谱。曲谱库共有 102 份内置谱，包括 30 份伴学旋律改编、48 份原创技巧练习和原有 24 份课程谱。可把自己有权使用的MuseScore、MusicXML 分谱或 MIDI 旋律关联到指定学习项。

前四册共 48 个学习项、59 份不同的谱和 172 个乐句。第四册的[巴赫两首小步舞曲](docs/suzuki.md#用第四册练换弦和连弓)各分 6 句，第二首第 3 句可练二把回半把。第三册可练习换把，例如《摇篮曲》第 2 小节在 G 弦二把用四、二、一、二指一弓拉完。试试第二册《第一小步舞曲》里的第 2 句。听两次下行，照着连弓线把两个短音拉成一弓，再点「逐音跟拉」。跟拍后如有明确的相邻音难点，可以从报告进入两音拆练，再回到原段和原练习速度复测。

<p>
  <img src="docs/screens/edition.png" width="235" alt="从旋律改编切换到技巧练习">
  <img src="docs/screens/phrases.png" width="235" alt="选择乐句与练习目标">
  <img src="docs/screens/bowing.png" width="235" alt="小步舞曲的弓向和连弓线">
</p>

本应用独立编写伴学材料。技巧预备练的是相应动作，未收录官方教材全谱或配套录音。[分册范围与练习步骤](docs/suzuki.md) · [v1.4.0 十份改编的来源](docs/repertoire-sources.md) · [试听四段分句示范](https://github.com/Mession18/MusicTrainer/releases/download/v1.4.0/MusicTrainer-Cello-Phrases.mp3)

## 大提琴音色

[试听《天鹅》教学节选](https://github.com/Mession18/MusicTrainer/releases/download/v1.2.0/MusicTrainer-Cello-Swan.mp3) · [新旧音色对比](https://github.com/Mession18/MusicTrainer/releases/download/v1.2.0/MusicTrainer-Cello-AB.mp3)

「自然演奏」保留录音中的运弓质感，按乐句变化力度，部分按指长音带轻微揉弦。「平稳示范」更适合听辨音高。跟节拍伴音、单音试听与调音参考也采用平稳音色。

随包提供 68 条处理过的 [Karoryfer × bigcat cello](https://shop.karoryfer.com/pages/free-karoryfer-x-bigcat-cello) 弓弦采样，演奏者为 Kamila Borowiak。音源按 [CC0 1.0](https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/v1.001/LICENSE) 发布。乐曲和弓法示范由应用按谱拼接，保留变速、跳转与循环能力。详见[音源说明与构建方法](docs/cello-samples.md)。

## 音频与隐私

- 拾音以 A4 = 440 Hz 为基准，使用 44.1 kHz 单声道 PCM 和 YIN 算法在本机分析音高。开启伴奏琴声时建议戴耳机，避免麦克风把外放声当成自己的演奏。
- 跟节拍的音准率只统计已识别的音，覆盖率反映所选范围内识别了多少音。逐音练单独显示达标进度。A–B 循环每轮单独记录，没有有效琴声时不评分、不写入档案。指板和分指统计依据谱面推荐指法，麦克风无法确认实际指法、手型或运弓姿势。
- 「练后回听录音」默认关闭。开启后，本轮最多暂存前 3 分钟，可在报告中回听。开始新一轮、关闭报告或退出练习时，应用会清除回听缓冲。录音不写入成长档案，也不上传。
- 导入的曲谱、练习记录和上次练习位置保存在应用本地目录。设备存储不可用时，请留意应用内提示。

## 曲谱导入

1. 从发布页下载示例 [《溪边散步》Riverside.mid](https://github.com/Mession18/MusicTrainer/releases/download/v1.6.0/Riverside.mid)，或准备自己的乐谱。在「曲谱 → 导入」里选择文件。
2. 点浅绿色区域切换旋律。示例有大提琴旋律、钢琴高音和低音三个选项。点「试听开头」，核对音高、拍号和速度，试听无需麦克风。
3. 点「导入并练习」，可听示范、逐音练、跟节拍，也能降速、选段循环。默认跳过开头全是休止的整小节。示例中第 1、2 小节之间的 B3 请保持琴声。
4. 从「我的导入」再次打开。相同内容的同一旋律只保留一份，换个声部可以分别保存。移除本地副本会保留原文件和练习记录。也可在铃木伴学中选「关联自己的谱」。

<p>
  <img src="docs/screens/import.png" width="235" alt="预览 MIDI 和试听开头">
  <img src="docs/screens/tracks.png" width="235" alt="选择大提琴音轨或钢琴高低音">
  <img src="docs/screens/daily.png" width="235" alt="用导入曲目替换每日第三项">
</p>

| 文件格式 | 练习范围 |
| --- | --- |
| MuseScore（`.mscz`、`.mscx`）和 MusicXML（`.musicxml`、`.xml`、`.mxl`） | 从总谱选择一条可用的单声部。MusicXML 需为 `score-partwise`。和弦、连音组、倚音或移调分谱建议先简化。 |
| 标准 MIDI（`.mid`、`.midi`） | 支持 0 型和 1 型 PPQ。按音轨和通道选择，跳过鼓组通道。重叠音可尝试提取高音或低音，结果需要试听核对。超出 C2–C6 的旋律会尝试整体移八度并在预览里提示。 |

单文件上限 12 MB。每次练一条旋律，示范使用本机大提琴采样。MIDI 可以选取伴奏轨，暂不还原管弦乐的各乐器音色、曲中变速或弯音。MuseScore 和 MusicXML 当前可选单旋律并自动配钢琴。更多操作见[分谱与音轨说明](docs/suzuki.md#选分谱或-midi-音轨)。

## 从源码运行

准备 Flutter SDK（`>=3.44.0`，自带的 Dart 版本需满足 `>=3.12.2 <4.0.0`）、Android SDK 和 JDK 17。连接 Android 手机或启动模拟器后运行以下命令。

```sh
git clone https://github.com/Mession18/MusicTrainer.git
cd MusicTrainer
flutter doctor
flutter pub get
flutter run
```

## 测试与构建

```sh
dart analyze
flutter test
flutter build apk --release
```

测试覆盖音高检测、节拍与指法映射、曲谱导入、练习报告、本地档案和部分屏幕布局。真琴拾音、外放串音与回听效果仍需在目标手机上检查，详见[音频问题记录与复测步骤](docs/audio-checks.md)。构建产物位于 `build/app/outputs/flutter-apk/app-release.apk`。
