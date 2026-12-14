# 离线钢琴伴奏

## 采样来源与许可

使用 Versilian Studios 的 [Versilian Community Sample Library](https://versilian-studios.com/vcsl/) 中的 [Grand Piano, Steinway B 近距延音录音](https://github.com/sgossner/VCSL/tree/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Steinway%20B/Sus)。制作方将该采样库以 CC0 1.0 公开，允许在应用中处理和分发。原始录音对应的 [上游许可](https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/LICENSE) 随音源保存在 [assets/piano/LICENSE](../assets/piano/LICENSE)。

应用自带处理后的 [piano.bank](../assets/piano/piano.bank)，约 4.14 MiB。钢琴关闭或音量为零时无需加载。使用 MIDI 伴奏时，音高、力度、起音和时值取自选中的声部，声音由这套本地录音播放。生成的和弦与分解和弦也使用同一套录音。

## 原谱伴奏

在「曲谱 → 我的导入」里试用 [《柳岸》](../examples/Willow.musicxml)。预览时选择 Cello，打开「加入原谱钢琴」即可听左右手合奏。大提琴第一拍是三个八分三连音，钢琴右手每两拍弹一次和弦，左手全音符在小节起点落下。关闭开关后重新试听可以只听大提琴。

MusicXML 支持用 `backup` 和 `forward` 定位声部，读取同一钢琴分谱中的和弦和双谱表。MuseScore 原生谱可分别读取同一钢琴的两行，练习时可以合奏或在钢琴设置中单选。声部必须能与所选旋律的小节和拍号对齐。遇到不支持的写法，会在预览中提示跳过受影响的声部。建议先核对原谱，尤其注意弱起、变拍和延音。只有所选单旋律参与跟拍评分，外放钢琴可能干扰麦克风。

## 声音与限制

- 22 个原始音高，每个音高选用两种力度的录音（vl2 和 vl4），共 44 条。覆盖 A0 至 C8 的 88 个琴键，未直接采样的琴键由相邻录音变调。音域外的音符跳过。
- 将原始 44.1 kHz、24 位立体声处理成 22.05 kHz、16 位单声道 PCM，滤去低频噪声，以 A4 = 440 Hz 为基准校准音高，保留击弦起音和琴弦间的细微拍频。低音基频较弱时参考二、三次谐波。
- 长音在录音后段做相位匹配与交叉淡化，每次回绕继续衰减。键松开后的收音用淡出模拟，未单独采集键噪和踏板变化。
- 钢琴最多同时发出 20 个音。相同起点优先保留力度较强的音，后续新音优先替换已松键的余音，其次替换最早起奏的音。该限制只作用于钢琴。
- 大提琴、钢琴和节拍器按同一乐谱时间线混音并柔和限幅。选段从延音中途开始时接续对应的录音位置，选段边界短暂淡入淡出。应用按块渲染长曲，短选段会连续写入多轮，再交给系统播放器循环。设备解码器和蓝牙链路仍可能影响实际衔接。

## 重建与验证

日常安装和编译直接使用仓库内的音源。要重新处理上游素材，请在项目根目录运行以下命令。

```sh
python -m pip install numpy scipy
python tool/build_piano_bank.py
flutter test test/piano_audio_test.dart test/cello_bank_test.dart test/audio_engine_test.dart test/tone_audio_test.dart
```

[构建脚本](../tool/build_piano_bank.py) 固定 VCSL 提交 `c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e`。脚本按需下载每个 WAV 的前 1,100,000 字节及完整许可，共约 46 MiB，并按 [SHA-256 清单](../tool/piano_sources.sha256) 验证。清单中 WAV 的哈希只覆盖下载的前段。缓存位于 `build/vcsl-prefixes`，也可通过第一个参数指定其他目录。

本次使用 NumPy 2.5.1、SciPy 1.18.1 构建，生成的 `piano.bank` 长 4,339,002 字节，SHA-256 为 `86d9af060a898c7a63e756e89a93c4f9563aa5026db08cac6f9b863f00a875ef`。
