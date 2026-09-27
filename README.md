# MusicTrainer (大提琴智能伴练与教学评估系统) 🎻

一款基于 Flutter 构建的高精度、多功能大提琴智能辅助学习与伴练系统。支持实时音频音准捕获诊断、视听一体律动节拍光标、指板手型骨架透视、成体系 4 阶教学大纲与各阶段乐谱跟练、练后 AI 技能诊断以及成长档案记录。

---

## 🌟 核心特性

### 1. 实时音准检测与双行触觉反馈
- **微音分级音准识别**：高灵敏麦克风音频流捕获与 YIN/自相关音高分析算法，精准定位每颗音符的基频与音分偏差（Cents）。
- **两行指引防溢出设计**：
  - 上行：音准偏差指示（如 `↑ 偏高 +24 音分` / `✓ 音准完美！`）；
  - 下行：物理微调指引（如 `手指往琴枕微滑` / `保持当前手型`）。
- **示范音随时试听**：纯 Dart 内存 PCM WAV 合成器，模拟真实大提琴弦乐谐波（$H_1 \sim H_5$）与 ADSR 包络，支持点击即听。

### 2. 成体系大提琴教学大纲与分阶段乐谱
- **4 阶阶梯化课程体系**：
  1. **阶段一 · 入门启蒙与第 1 把位**（《小星星变奏曲》《两八度 C 大调音阶》《欢乐颂》）
  2. **阶段二 · 初级进阶与换弦练习**（《法国民歌》《多曹尔练习曲 No.1》《李练习曲》）
  3. **阶段三 · 中级提升与第 4 把位**（圣桑《天鹅》《绿袖子》《巴赫小步舞曲》）
  4. **阶段四 · 大师名作与高把位**（《巴赫第一号无伴奏前奏曲》《克伦格尔音阶高级练习》）
- 涵盖运弓技法、左手要领、重点练习曲目与对应教材大纲。

### 3. 全面覆盖 7 大把位专项训练
- `半把位 (Half Position)`
- `第 1 把位 (First Position)`
- `第 2 把位 (Second Position)`
- `第 3 把位 (Third Position)`
- `第 4 把位 (Fourth Position ★ 琴颈结合部)`
- `1→4 把位换把滑移专项 (Shifting Drill)`
- `拇指把位 (Thumb Position 八度泛音区)`

### 4. 练后智能评估与技能诊断系统
- **多维雷达能力评估**：综合得分、音准表现、手指均衡度（1/2/3/4 指准确率）、琴弦控制力（C/G/D/A 四弦准确率）、练习完整度。
- **AI 技能薄弱点处方**：针对小指塌指偏低、换把迟滞、大臂换弦角度僵硬等常见问题进行成因归纳，并提供**一键直达补练**入口。

### 5. 6 大高阶练琴伴侣功能
- 🔄 **A-B 分段循环慢练**：自主圈定乐曲难点片段，支持 `0.5x 慢速攻关`、`0.75x 稳固`、`1.0x 原速`，循环重置评估反复巩固。
- 📊 **成长档案与练琴日记**：记录连续练习天数（Streak）、累计练习时长、综合音准率，集成 6 大成就勋章墙与完整历史日志。
- ⏱️ **视听一体律动节拍光标**：乐谱上方动态显示小节强弱拍脉冲灯（如 4/4 拍“1强-2弱-3次强-4弱”），配合同步 Metronome Click 重音滴答。
- 🦴 **指板手型骨骼透视**：在指板上投影左手 1~4 指拱形手架骨骼（Arch Knuckle Frame），辅以“👍 拇指对准 2 指后方”对位参考。
- 🧘 **每日 5 分钟科学热身**：包含 60s 四弦慢长弓共鸣唤醒、120s 1把位音阶手架激活、120s 1↔4 把位同轴滑移三大阶段。
- 🎚️ **伴奏 / 独奏分轨切换**：一键切换“琴声范奏 + 节拍律动”、“纯节拍器伴奏（独奏）”、“纯现场原声（全静音纯监听）”。

---

## 🛠️ 技术架构

- **Framework**: Flutter 3 (Android / iOS / Web / Desktop)
- **Language**: Dart
- **Audio Processing**:
  - `record`: 麦克风高采样率原始音频流录制
  - `audioplayers`: 低延迟音频回放
  - `ToneAudioService`: 纯 Dart 内存 PCM WAV 合成引擎
  - `NoteConverter`: 音频频率到 MIDI、国际标准音名与音分偏差计算
- **State & Architecture**: 模块化分层架构（`core/audio`、`core/cello`、`core/score`、`ui`）

---

## 🚀 快速开始

### 前置要求
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (>= 3.0.0)
- Android Studio / VS Code (配备 Flutter 插件)
- 连接真实设备或启动 Android 模拟器（推荐真机以获得最佳麦克风拾音与低延迟音频性能）

### 本地运行
```bash
# 1. 克隆代码仓库
git clone https://github.com/Mession18/MusicTrainer.git
cd MusicTrainer

# 2. 安装依赖包
flutter pub get

# 3. 运行静态代码检查
dart analyze

# 4. 运行全套单元测试
flutter test

# 5. 启动应用
flutter run
```

---

## 📂 项目结构

```text
lib/
├── core/
│   ├── audio/              # 音频录制、音高转换与内存 PCM 示范音合成服务
│   ├── cello/              # 大提琴常量、指板坐标映射、把位训练与热身方案模型
│   └── score/              # 乐谱数据结构、示范乐谱集、4阶教学大纲、诊断引擎与历史档案
├── ui/
│   ├── curriculum_screen.dart    # 4 阶阶梯化教学方案交互式大纲视图
│   ├── fingerboard_widget.dart   # 大提琴交互式指板（含手型骨骼投影与音准滑块）
│   ├── history_screen.dart       # 练琴档案、习惯日记与成就勋章墙
│   ├── home_screen.dart          # 底部多标签导航与首页热身推荐
│   ├── position_screen.dart      # 7 大把位专项训练交互页面
│   ├── practice_report_dialog.dart # 练后多维能力雷达与技能诊断报告弹窗
│   ├── practice_screen.dart      # 智能跟练主界面（A-B循环、律动节拍灯、分轨切换）
│   ├── score_library_view.dart   # 经典曲谱库检索与阶段筛选
│   ├── sheet_music_painter.dart  # 动态五线谱画布绘制
│   ├── tuner_view.dart           # 大提琴四弦高精度调音器视图
│   └── warmup_screen.dart        # 每日 5 分钟科学热身交互式流程
└── main.dart                     # 应用程序入口
```

---

## 📄 开源许可证

本项目基于 [MIT License](LICENSE) 开源。
