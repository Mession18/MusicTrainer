# 小提琴与中提琴示范

「小提琴」采用独奏小提琴长弓录音，「中提琴」采用中提琴声部的持续音录音。后者会听见多把琴一起演奏的音色。两组实录都自带自然的音高起伏。练习时请用谱面和音准提示核对音高。

音源来自 Sam Gossner 和 Simon Dalzell 的 [Versilian Studios Chamber Orchestra 2 Community Edition](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e)，采样剪辑 Elan Hickler / Soundemote，按上游 CC0 提供。源目录为 [Strings/Solo Violin/Arco Vib](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib) 和 [Strings/Viola Section/susvib](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Viola%20Section/susvib)。

## 重建方式

应用内置处理好的音源，运行时不下载录音。若需重新生成，从上述两个目录取出[校验清单](../tool/upper_sources.sha256)中的 48 个 WAV，原名放进同一个目录，执行以下命令。

```sh
python -m pip install numpy scipy
python tool/build_upper_strings.py /path/to/wav
flutter test test/instrument_studio_test.dart
```

[处理脚本](../tool/build_upper_strings.py)先逐项校验原始文件，再混为单声道，重采样至 22,050 Hz，校正音高，匹配延音循环，截取短音并淡出。每三个半音一个根音，每个根音有两份长音和两份由长音截取的短音。包内音源 SHA-256 如下。

| 文件 | 根音范围（MIDI） | SHA-256 |
| --- | --- | --- |
| `assets/audio/violin.bank` | 54–90 | `be6cffa485aba3e6b8fb272bd374f3829c0979beece9eebb7ef2b425257947e2` |
| `assets/audio/viola.bank` | 48–87 | `a4815400c2f0d5da87ec42d39b56c7a884ff0e7fb6345892080365fdbb68b6c8` |

小提琴跟练音域为 G3–F♯6，中提琴为 C3–D6。[课程](string-course.md)里的指定用弦和一、三把位会同时显示在谱面和指板上，III 表示第三把位。「工具 → 空弦调音与指距」可以比较同音的两种指法。示范会按谱面区分空弦与按弦，未给同音异弦分别录制采样。导入谱无专门换把标记时仅建议一把位内的指法，高音需自己选弦、选把位。

[《晨风》四种音色试听](https://github.com/Mession18/MusicTrainer/releases/download/v2.0.0/MusicTrainer-Dawn.mp3)使用应用的乐谱渲染器。先听大提琴全曲，然后依次是中提琴、小提琴和钢琴的前四小节，均配原谱钢琴。音高回归测试使用离线 PCM，不能替代真实房间的拾音测试。
