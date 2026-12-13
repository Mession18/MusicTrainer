# 铃木大提琴伴学

在「今日」或「课程」打开「铃木伴学」，用「切换册次」选手边的书，或用放大镜跨册搜索曲名、作曲家与技巧。每项都提供听辨问题、演奏建议和至少一份可播放、逐音练、跟节拍的谱。建议先听手边的教材示范，再用这里的练习处理难点，最后回到教材检验。

<p>
  <img src="screens/suzuki.png" width="245" alt="第一册选曲">
  <img src="screens/study.png" width="245" alt="轻舟荡漾的听辨与练法">
</p>

## 内置了哪些内容

根据 [Alfred Music 的出版目录](https://www.alfred.com/collections/suzuki-cello-school)整理了 71 个学习项。分册链接可对照出版方的曲目介绍。第 3 册的两次音色练习分别设计了任务。第 9、10 册按协奏曲的三个乐章拆开，其余部分多乐章作品可合为一个学习项。应用内序号只用于定位，版本、页码、调性、小节号和练习次序可能与手中的教材不同。

| 出版方目录 | 学习项 | 本应用的学习方向 | 内置例子 |
| --- | ---: | --- | --- |
| [第 1 册](https://www.alfred.com/products/suzuki-cello-school-volume-1-00-0479s) | 18 | 听唱与第一把位 | 《轻舟荡漾》《风之歌》、小星星自编节奏变奏 |
| [第 2 册](https://www.alfred.com/products/suzuki-cello-school-volume-2-00-0481s) | 13 | 节奏与舞步 | 《渴望春天》《荒城之月》与进行曲预备 |
| [第 3 册](https://www.alfred.com/products/suzuki-cello-school-volume-3-00-0483s) | 12 | 换把与乐句 | 舒伯特《摇篮曲》、小调舞步与同指换把 |
| [第 4 册](https://www.alfred.com/products/suzuki-cello-school-volume-4-00-0266s) | 5 | 奏鸣曲与音色 | 巴赫第一组曲两首小步舞曲、奏鸣曲预备 |
| [第 5 册](https://www.alfred.com/products/suzuki-cello-school-volume-5-00-0267s) | 4 | 快慢对照与长线条 | E 小调快慢对照、长线条和回旋主题 |
| [第 6 册](https://www.alfred.com/products/suzuki-cello-school-volume-6-00-0268s) | 5 | 歌唱与快速跨弦 | 《天鹅》风格长弓练习、十六分音符模进、声部问答 |
| [第 7 册](https://www.alfred.com/products/suzuki-cello-school-volume-7-00-0360s) | 4 | 舞曲风格与弓法 | 巴赫第三组曲两首布列舞曲与西西里节奏 |
| [第 8 册](https://www.alfred.com/products/suzuki-cello-school-volume-8-00-0361s) | 4 | 快速模进与慢速换把 | 歌唱性换把、谐谑曲快弓、模进 |
| [第 9 册](https://www.alfred.com/products/suzuki-cello-school-volume-9-00-0365s) | 3 | 海顿 C 大调协奏曲 | 海顿 C 大调协奏曲三个乐章的预备短句 |
| [第 10 册](https://www.alfred.com/products/suzuki-cello-school-volume-10-00-0366s) | 3 | 博凯里尼降 B 大调协奏曲 | 博凯里尼降 B 大调协奏曲三个乐章的预备短句 |

新增 68 份谱，共 2,845 个非休止音。其中 20 份是旋律改编，48 份是原创技巧练习。部分学习项还用到了原分级课程里的 4 份谱，部分共享同一练习。一份谱可供不同的听辨任务使用，手动复习进度按学习项分别保存。

- **独立改编与主题练习** 采用传统曲调或历史作品的旋律，可能为单声部节选、移调、简化或自编变奏。例如《小星星》可在传统主题与两种节奏变奏间切换。
- **技巧预备** 针对该曲需要的能力另编练习。例如《无穷动》配 D、G 大调的分弓训练。第 9、10 册练习覆盖各乐章的技术预备，未提供协奏曲整谱。
- **我的谱** 使用自己有权使用的单声部 MusicXML 或 MuseScore 文件。点「关联自己的谱」，从已导入列表选择或直接导入。下次进入优先显示关联谱。点「管理关联谱」可更换或取消，取消后谱仍在曲谱库。PDF、照片、教材音频和多声部总谱不能直接用于跟练。
- **已复习** 是个人勾选标记。它不会生成演奏成绩。有效跟练记录仍按实际演奏的谱保存，使用同一文件的不同学习项共享这份谱的历史记录。

## 试听与来源

[约一分钟的示范串听](https://github.com/Mession18/MusicTrainer/releases/download/v1.3.0/MusicTrainer-Cello-Studies.mp3)使用应用的自然演奏引擎渲染。约 0 秒《轻舟荡漾》、13 秒《小星星》自编节奏变奏、27 秒巴赫第一组曲小步舞曲 I、37 秒巴赫第三组曲布列舞曲 I。各段取自应用内练习谱，间隔留白，未使用教材录音。

- [37 份练习的旋律出处与指法约定](companion-music.md)说明 13 份独立编配和 24 份原创练习。另有 24 份原创短谱与 7 份历史舞曲改编，见 [StudyScores](../lib/core/score/study_scores.dart)。
- 7 份舞曲据 Mutopia Project 标为 Public Domain 的五个版本整理。键盘曲 [BWV Anh. 114](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=75)、[115](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=76)、[116](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=77) 提取上声部移到 C 调，简化装饰音与个别时值，116 取前八小节。
- 大提琴 [BWV 1007](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=517) 与 [BWV 1009](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=890) 分别选取两首小步舞曲和两首布列舞曲，以单线条演奏，省略和弦下声部、装饰音与反复，跨小节延音分开起弓。应用独立设置速度、指法和连奏效果。[旋律数据](../lib/core/score/bach_dances.dart) · [大提琴采样说明](cello-samples.md)
- 这是独立制作的配套学习工具，名称仅用于定位参考书。未收录教材原页、官方教案、铃木专属编配、钢琴伴奏或配套录音。后续如需随应用分发指定教材版本，应先确认所需权利范围，并按[出版方许可流程](https://www.alfred.com/pages/frequently-asked-questions)办理。
