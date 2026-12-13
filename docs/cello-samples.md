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
