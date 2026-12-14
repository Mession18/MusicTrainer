# 大提琴采样与试听

## 音源

音频来自 [Karoryfer × bigcat cello v1.001](https://github.com/sfzinstruments/karoryfer-bigcat.cello/releases/tag/v1.001)，由 Kamila Borowiak 演奏，Karoryfer Lecolds 和 bigcat instruments 制作。原库以小三度为间隔录制，采用近距离拾音，没有揉弦。[制作方说明](https://shop.karoryfer.com/pages/free-karoryfer-x-bigcat-cello) · [免费库授权说明](https://shop.karoryfer.com/pages/free-samples) · [上游 CC0 1.0](https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/v1.001/LICENSE)

应用只打包处理过的 WAV 采样数据，不依赖原库的播放器、脚本或界面。应用源码采用 MIT 许可，采样素材保留 CC0 1.0 声明。

## 如何试听

在练习页面选择「听示范」，点右上角设置。用「自然演奏」听力度起伏、弓的衔接和按指长音，再用「平稳示范」听音高。跟节拍、调音与单音试听不加揉弦。发音点比较通过改变同一录音的高频比例模拟，双音示范叠加两个单音。各弓法通过选择长短弓、改变衔接和收音方式模拟。

<img src="screens/demo-sound.png" alt="在听示范的设置面板里选择自然演奏或平稳示范" width="290">

发布页的 [A/B 试听](https://github.com/Mession18/MusicTrainer/releases/download/v1.2.0/MusicTrainer-Cello-AB.mp3) 使用相同的内置教学谱与速度。各段只做响度匹配、末尾淡出、段间留白和 MP3 编码。单独的[《天鹅》试听](https://github.com/Mession18/MusicTrainer/releases/download/v1.2.0/MusicTrainer-Cello-Swan.mp3) 来自新版自然演奏渲染。

| 起点（约） | 片段 | 音色 |
| --- | --- | --- |
| 0 秒 | 《天鹅》 | v1.1.0 波形合成 |
| 12 秒 | 《天鹅》 | v1.2.0 自然演奏 |
| 23 秒 | 巴赫前奏曲 | v1.1.0 波形合成 |
| 31 秒 | 巴赫前奏曲 | v1.2.0 自然演奏 |

## v1.9.0 听乐句与连弓

在「铃木伴学」选择第六册《天鹅》的长弓练习，进入「听示范」，选第一句并关闭钢琴伴奏。先听「平稳示范」记住拍子，再切换到「自然演奏」。第 2 小节的 B 和 D 共用一弓，换指时声音应连贯。到第 3 小节的高音 G，听它渐渐收轻，心里仍数满三拍。

再试第七册《西西里舞曲》配套练习的第 3 句。第 5 小节用一弓拉 D、降 E、F，降 E 很短，注意听中间有没有断开。接下来换弓拉降 E、D，试着拍出这两组音共同的大拍。

自然演奏以练习谱的分句为基础。每句先渐强再渐弱，力度峰值靠近旋律高点，音色随力度略有明暗变化。多次出现最高音时，较长的音权重更大。选练 A–B 时根据选段重新计算。没有内置分句的谱子按休止和小节分组，连续演奏通常每四小节一组。导入谱上写明的力度与连弓会优先使用。

连弓换指使用长弓采样的持续段。前后两个音做等功率交叉淡化，同弦最长约 28 毫秒，跨弦最长约 44 毫秒，快速音组再按两边的实际时值缩短。重复音保留重新起弓，同音延音线保持一次发音。钢琴、节拍器与平稳示范不加这层处理。换指和跨弦的过渡由单音采样合成，未增加实录连弓音源。

### 渲染复测

用 v1.8.0 和 v1.9.0 的渲染器对比同一份谱、同一速度的自然演奏 WAV。以每个连弓换音点为起点，从 0 到 65 毫秒每隔 5 毫秒取一个 15 毫秒窗口。取最小均方根振幅，与换音前 50 毫秒和换音后 75 至 125 毫秒两个窗口的均方根振幅均值比较。下表给出音量下降的中位数，数值越小表示接缝处的音量越接近两侧。

| 练习 | 连弓换音点 | v1.8.0 | v1.9.0 |
| --- | ---: | ---: | ---: |
| 《天鹅》长弓练习，66 BPM | 3 | 2.95 dB | 1.49 dB |
| 《塔兰泰拉舞曲》配套练习，84 BPM | 24 | 3.29 dB | 1.19 dB |

可用 [音频回归测试](../test/expressive_cello_test.dart) 检查力度、连弓、变速延音与休止。上述数值只描述离线波形。手机外放、耳机与麦克风并用时的听感需要[实机复测](audio-checks.md)。

## 跟着导入谱的原记号练习

先听「平稳示范」对拍，再选「自然演奏」听弓法和强弱。试着在 MusicXML 或 MuseScore 里给四个四分音符标上 `p`、渐强线和 `f`，前三个音加连弓线，最后一个音加断奏点。导入后前面三个不同音高应平顺衔接，最后一音提前收弓，下一拍仍在原处。选中后半句重听，起音沿用渐强进行到一半的力度。

- 持续力度从标记处起生效。渐强、渐弱按成对的线条处理，优先用谱面指定的终点力度。只画线而未写终点力度时，演奏模型会适度增减音量。同音延音中途也能改变力度。缺少起点或终点的线条会略过，导入预览会提示。
- 连弓线只连接相邻的不同音高。重复音重新起弓，延音线保留同一声，休止和断奏切开连接。断奏点使音符约在原时值的 58% 处收弓，跟练报告会排除这种有意留出的空隙。没有写连弓的谱子仍按乐句自动处理。
- MIDI 文件保留所选旋律的按键力度。MusicXML 的 [sound](https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/sound/) 和 [note](https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/note/) 力度按 MIDI 强奏值 90 的百分比换算。音高、时值和节拍器都使用原来的乐谱时间轴。
- 明确标出起止和目标速度的渐快、渐慢按拍位线性改变 BPM，音符、伴奏、节拍和光标共用同一条变速曲线。MusicXML 需要把 `rit.` 或 `accel.` 等文字与[虚线起点](https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/dashes/)写在同一条方向标记内，配对结束处写目标速度。MuseScore 需要成对的 `GradualTempoChange` 和速度比例或结束速度。两者都需要已知起始速度。只有文字时保留明确的定速标记。
- 新导入的简单[反复段](https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/repeat/)会按演奏顺序展开，每段支持 2 至 8 遍。首段可省略从头反复的前记号。嵌套反复、多结尾、跳转、分谱不一致或会截断延音、连弓和变速线时，预览会提示按书面顺序练习。旧收藏保持原来的小节和历史，想跟练展开版可重新导入。

可运行[表情与断奏测试](../test/score_expression_test.dart)、[反复与混合时值测试](../test/score_repeat_test.dart)和[渐变速度测试](../test/score_gradual_tempo_test.dart)。这些测试验证了文件重开、离线渲染与评分。外放回声及麦克风并用时的听感仍需在目标设备上验证。

## 实现与限制

音符保留 MIDI 编号，发声由离线采样驱动。17 个根音覆盖 C2–C6，每个根音选两条长弓、两条短弓，相邻音按最近根音变调，最大距离一个半音。共 68 条录音，实际覆盖 49 个半音音高。音源没有为每根弦、每个把位和每次换弓分别录音。相同音高使用不同指法时，不能依靠示范音色辨认用弦。

构建时以 A4 = 440 Hz 校准，保留运弓起音，在长音稳定段寻找波形匹配位置并交叉淡化。播放时交替使用两次录音，长音仅重复稳定段。自然演奏包含基于谱面和音长的连奏、力度及揉弦模型和轻微空间反射，休止符和循环边界会截断余响。长时间循环仍取决于设备解码器的缓冲行为。

## 重建音源

正常构建 App 直接使用仓库内的 `assets/audio/cello.bank`。只有重新处理录音时才需要下载[上游原始压缩包](https://github.com/sfzinstruments/karoryfer-bigcat.cello/releases/download/v1.001/Karoryfer_Bigcat_cello.v1.001.zip)。脚本会先检查压缩包的 SHA-256。

```sh
python -m pip install numpy scipy
python tool/build_cello_bank.py Karoryfer_Bigcat_cello.v1.001.zip
flutter test test/cello_bank_test.dart test/audio_engine_test.dart
```

音源使用 22,050 Hz 单声道 16 位 PCM，按根音和演奏变体顺序保存。生成脚本和 Dart 解码器分别位于 [tool/build_cello_bank.py](../tool/build_cello_bank.py) 和 [lib/core/audio/cello_bank.dart](../lib/core/audio/cello_bank.dart)。
