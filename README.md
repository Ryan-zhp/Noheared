# 耳证（Earwitness）

一款用声音查案的推理游戏。在暗房的建筑底片上移动耳机，听人物说话、走路、争吵。当前房间显影，隔壁只显示你已指认的人。案件是一段固定时长的录音：倒带、换房间、把听到的碎片拼起来，再指认每个人影是谁、回答问题。

玩法受《疑案追声》（Unheard，NExT Studios）启发。这是另行实现的非官方项目，与 NExT Studios 无关。《疑案追声》和 Unheard 是原作权利人的名称。

仓库名 `unheared` 是历史原因保留，游戏正式名为《耳证》（Earwitness）。

本仓库以 [MIT 许可证](LICENSE) 发布，涵盖代码、剧本、语音和自制美术。第三方组件保留各自的许可证，见文末。

## 调查现场

从档案室打开或继续案件，顶部可以回到档案室、调整设置和预览楼层。预览不移动耳机；点楼梯或目标房间才会实际走动。点人影贴名牌，点「笔记」回听，点「问题」提交推断。桌面使用侧边卷宗，Android 横屏使用宽卷宗和大按键，支持双指缩放、放大后拖动地图。详见[调查与教学样片](docs/case0-prototype.md)。

## 运行

需要 [Godot 4.7](https://godotengine.org/download) 标准版（非 .NET）。克隆后直接打开项目：

```bash
godot --path game            # 运行
godot -e --path game         # 打开编辑器
```

首次打开会导入资源。没有图形界面时，先执行 `godot --headless --path game --import`。案件语音已经在 `game/cases/*/audio/` 里，不需要再生成就能玩。

主界面显示游戏版本；有可读存档时，「继续上次的案件」直接打开最近保存的调查。开始调查后进入档案室：按系列浏览片盒架，也可筛选结案状态、按编号／时长／人数排序，或搜索作者、标题和系列。选中片盒后点「取出档案」打开卷宗，翻阅人物公开简介和已有肖像，再点「开始查案」。

## 操作

| 按键 | 作用 |
| --- | --- |
| WASD / 方向键 | 走动。墙会挡住，只能从门洞进出；走到楼梯口自动上下楼 |
| Shift | 快走 |
| 鼠标左键点房间 | 沿门洞和楼梯走过去 |
| 鼠标指向 / 点击楼梯口 | 指针变为手形；点下去后走过去，地图切到对应楼层 |
| 鼠标左键点角色 | 选中，右侧切到「人物」指认 |
| 空格 | 播放 / 暂停 |
| Q / E | 倒退 / 快进 5 秒 |
| `[` / `]` | 跳到当前位置能听清的上一句 / 下一句，停在句首前 0.5 秒；也可用底栏的对应按钮 |
| N | 暂停，在当前时刻写批注；点击时间轴上的小旗或笔记条目可跳回。笔记里可编辑或删除自己的批注，修改立即随案保存，设置可关闭地图飘字 |
| R | 切换倍速（×0.5 / ×1 / ×2 / ×4） |
| 滚轮（鼠标在地图上） | 缩放地图，放大后镜头跟随；在右侧面板和底部栏上滚动不会缩放 |

标题页的「设置」和调查顶栏的「设置」共用设置：总音量、语音、音效、脚步、字幕字号、全屏、胶片颗粒和开场动画（每个案件首次 / 每次 / 关闭）即时生效；目前案件文本与录音均为中文，暂不显示语言选项；已有界面语言偏好会保留。偏好单独保存在 `user://settings.cfg`，不随案件重置。

笔记默认收起筛选，点右上角的检索键即可组合筛选：按人物编号、声音发生时所在的房间，或输入关键词搜索；只列出已记录的内容。点击条目回听，清空搜索并选「全部」可恢复完整笔记。

字幕行只显示听到的对白或「听不清」，无对白时留空。点顶栏「操作」（教学案为「教学」）查看说明。设置、操作说明、批注和复盘的关闭或取消按钮均在面板内，也可按 Esc 返回。同房间里挤在一起的人影会在画面上错开，点击看到的人影即可选中。

监听者按真实时间移动，暂停和倒带时也可以走。右侧「笔记」点击条目可跳回该时刻。当前房间显示带编号的人影；选择身份后人物卡显示所选头像和姓名，远室只显示你贴的名牌和位置，不代表指认正确。人物页可对照名单，把编号、声音和身份对应起来；点人物卡或地图棋子后，点名牌完成指认。底部磁带机控制录音，右侧案卷勾选答案，提交后盖「结案」或「存疑」章。问题与身份全对才算破案，首次破案按累计提交次数评级：1 次 S、2–3 次 A、4 次及以上 B。破案后可阅读真相；有标注的关键时刻可点击跳回录音。已结案的案卷可在「问题」页重新打开复盘。

## 案件
Android 档案室初次安装为空，APK 不附带下表中的案件。可点「选择目录」批量加载案件，或用「导入案件 ZIP」复制单个包到应用内。

馆藏默认按编号自然排序。第一份《教学 · 空盒交接》是可选的新手案：它的卷标是「教学」，不占正式案件的 01–09 编号。卷宗里列有六步练习，调查时点顶部「教学」可随时重看，不锁播放顺序，也可跳过直接选正式案件。十份案卷都有公开的人物简介；结案后，点复盘中的关键时刻可以回听对应的原话。侦听时留意邻室传来的动静：比如箱盖合上或重物落地，有时正是换房间的提示。

| 目录 | 标题 |
| --- | --- |
| case0 | 教学 · 空盒交接 |
| case1 | 办公室谜案 |
| case2 | 剧院魅影 |
| case3 | 美术馆 |
| case4 | 豪宅密室谋杀案 |
| case5 | 海神号谋杀案 |
| case6 | 血色晚宴 |
| case7 | 永夜酒店谋杀案 |
| case8 | 白桦岭疗养院 |
| case9 | 午夜电台 |

case0、case1、case2、case3、case8、case9 的源文件是 `case.play`，由 `tools/compose_case.py` 编译成 `case.json`。游戏直接从包内 `case.json` 搭建案件和地图。在「档案室 → 选择目录」指定存放文件夹包或 ZIP 的目录，即可自动扫描[自制案件包](docs/case-authoring.md#13-案件包)。

## 开发

更细的步骤在这些文档里：

| 文档 | 内容 |
| --- | --- |
| [docs/setup.md](docs/setup.md) | 环境：Godot、代码检查、ffmpeg、edge-tts、CosyVoice2 |
| [docs/case-authoring.md](docs/case-authoring.md) | 写案件：`case.json`、`case.play`、地图、声学、配音、校验、编辑器插件 |
| [docs/packaging.md](docs/packaging.md) | 导出 Linux / Windows |
| [docs/unheard-analysis.md](docs/unheard-analysis.md) | 玩法拆解和本项目的设计取舍 |

```
game/          Godot 4.7 项目（核心、地图、界面、案件、美术）
tools/         剧本编译、配音、切图、摆家具
docs/          设计与制作文档
legacy/        旧的 PyQt 实现，只留作参考，不再开发
```

常用命令：

```bash
# 把 case.json 导入成编辑器预览用的 case.tres / map.tscn
godot --headless --path game --script res://addons/case_editor/import_cli.gd

# 剧本 → case.json。节奏不合格时不会写入
python3 tools/compose_case.py case1 --check
python3 tools/compose_case.py case1

# 给缺语音的台词生成 CosyVoice2 配音，然后再编译一次以使用真实时长
~/.local/share/unheard-tts/venv/bin/python tools/tts_lines.py case1

# 格式、lint、测试
pip install "gdtoolkit==4.*"
cd game
gdformat --check --line-length=120 core map ui addons/case_editor tests
gdlint core map ui addons/case_editor tests
godot --headless -s -d res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://tests
```

导出发行版需要与编辑器同版本的导出模板：

```bash
cd game && mkdir -p export/linux export/windows
godot --headless --export-release Linux
godot --headless --export-release Windows
```

`game/export/` 不提交。CI（`.github/workflows/ci.yml`）会做格式检查、导入、测试，并导出 Linux 和 Windows。

时间轴只有 `TimelineClock` 一个时间源；角色位置由 `TrackMath.sample` 按时间算出，任意拖动都和顺序播放一致。能听到什么由房间连通图决定：同房间清楚，隔门发闷，尖叫和枪声传得更远。字幕和笔记只记录真正听见的内容。

## 许可证与致谢

- 本仓库：MIT，版权所有 © 2026 Fiend-D and contributors。见 [LICENSE](LICENSE)。
- [Godot Engine](https://godotengine.org/)：MIT。
- [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4)：MIT，许可证在 `game/addons/gdUnit4/LICENSE`，版权归 Mike Schulze。
- 配音脚本调用的 CosyVoice2 和 edge-tts 不包含在本仓库中，使用它们时遵循各自的许可证。
- 参考音色文件 `tools/voice_prompts/` 不提交。本地缺失时，`tts_lines.py` 会从已有台词里重新挑选。

作者希望本项目仅用于交流学习，不要用于商业用途或倒卖；二次开发时也请注明出处。这只是个人请求，不改变上面的 MIT 许可条款。
