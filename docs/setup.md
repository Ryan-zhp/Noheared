# 环境搭建

按用途分三档，只做自己需要的部分：

| 想做什么 | 需要 |
| --- | --- |
| 玩游戏、在编辑器里改剧本 | Godot 4.7（第 1 节） |
| 改代码并通过 CI 检查 | + gdtoolkit（第 2 节） |
| 生成配音、美术切图、自动摆家具 | + ffmpeg、Python 环境（第 3、4 节） |

以下命令以 Linux 为例，仓库根目录记作 `<repo>`。Windows / macOS 上路径不同，步骤相同。

## 1. Godot

1. 从 [godotengine.org](https://godotengine.org/download/archive/4.7.2-stable/) 下载 **Godot 4.7.2 标准版**（不是 .NET 版）。版本要和 `.github/workflows/ci.yml` 里的 `GODOT_VERSION` 一致，否则导入的资源和导出模板对不上。
2. 解压到任意位置，建议做一个 `godot` 命令：

   ```bash
   mkdir -p ~/.local/share/godot ~/.local/bin
   unzip Godot_v4.7.2-stable_linux.x86_64.zip -d ~/.local/share/godot
   ln -s ~/.local/share/godot/Godot_v4.7.2-stable_linux.x86_64 ~/.local/bin/godot
   ```

3. 首次导入资源（生成 `game/.godot/` 缓存，之后打开编辑器会快很多）：

   ```bash
   cd <repo>
   godot --headless --path game --import
   ```

4. 运行 / 打开编辑器：

   ```bash
   godot --path game        # 运行游戏
   godot -e --path game     # 打开编辑器；“案件编辑”插件默认启用
   ```

存档位置：Linux `~/.local/share/godot/app_userdata/耳证/saves/`，Windows `%APPDATA%\Godot\app_userdata\耳证\saves\`。每个案件一个 JSON，删掉即可重玩。首次启动时，如果新目录还没有存档，会自动迁移旧目录 `疑案追声/saves/` 里的存档。

## 2. 代码检查（gdtoolkit）

仓库里的 `.venv/`（Python 3.12+）装 gdtoolkit 和 edge-tts。没有的话：

```bash
cd <repo>
uv venv .venv                                   # 或 python3 -m venv .venv
uv pip install --python .venv/bin/python "gdtoolkit==4.*" edge-tts
```

检查（与 CI 相同）：

```bash
cd game
../.venv/bin/gdformat --check --line-length=120 core map ui addons/case_editor tests
../.venv/bin/gdlint core map ui addons/case_editor tests
godot --headless -s -d res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://tests
```

`addons/gdUnit4/runtest.sh` 在 headless 下会失败，直接调用 `GdUnitCmdTool.gd`。

## 3. ffmpeg 与系统 Python 库

- **ffmpeg**：配音脚本用它转码 OGG、测时长。`sudo apt install ffmpeg`（Windows 用 `winget install ffmpeg`，确保在 PATH 中）。
- **Pillow / numpy / scipy**：`tools/art_sheets.py`（美术切图）和 `tools/furnish.py`（自动摆家具）用系统 Python 跑：

  ```bash
  sudo apt install python3-pil python3-numpy python3-scipy
  # 或：python3 -m pip install --user pillow numpy scipy
  ```

`tools/fix_speech_timing.py`、`tools/migrate_legacy_case.py` 只用标准库（后者还要 ffmpeg）。

## 4. 配音环境

两种引擎，按需选一种：

### 4.1 edge-tts（简单，在线）

装在第 2 节的 `.venv/` 里即可，需要联网。音色是微软的预置中文音色，**不支持语气指令**（括号里的“冷笑”“低声”只影响字幕和音量判断）。适合快速出一版能玩的配音。

### 4.2 CosyVoice2（推荐，本地离线）

用每个角色的参考音频克隆音色，括号里的表演提示会作为语气指令。需要 Python 3.10 的独立环境（约 6 GB，含模型），装在仓库之外：

```bash
mkdir -p ~/.local/share/unheard-tts && cd ~/.local/share/unheard-tts
git clone --depth 1 --recursive https://github.com/FunAudioLLM/CosyVoice.git
uv venv --python 3.10 venv && export VIRTUAL_ENV=$PWD/venv
uv pip install "setuptools<70" wheel
uv pip install --no-build-isolation --index-strategy unsafe-best-match \
  --extra-index-url https://download.pytorch.org/whl/cpu "torch==2.3.1+cpu" numpy==1.26.4 openai-whisper==20231117
uv pip install --index-strategy unsafe-best-match --extra-index-url https://download.pytorch.org/whl/cpu \
  "torch==2.3.1+cpu" "torchaudio==2.3.1+cpu" conformer==0.3.2 diffusers==0.29.0 hydra-core==1.3.2 \
  HyperPyYAML==1.2.3 inflect==7.3.1 librosa==0.10.2 lightning==2.2.4 matplotlib==3.7.5 modelscope==1.20.0 \
  networkx==3.1 numpy==1.26.4 omegaconf==2.3.0 onnx==1.16.0 onnxruntime==1.18.0 protobuf==4.25 \
  pyarrow==18.1.0 pydantic==2.7.0 pyworld==0.3.4 rich==13.7.1 soundfile==0.12.1 transformers==4.51.3 \
  x-transformers==2.11.24 wetext==0.0.4 wget==3.2 gdown==5.1.0
venv/bin/python -c "from modelscope import snapshot_download; snapshot_download('iic/CosyVoice2-0.5B', local_dir='models/CosyVoice2-0.5B')"
```

要点：

- uv 建的 venv 里没有 `pip`，补装包用 `uv pip install --python ~/.local/share/unheard-tts/venv/bin/python <包>`。
- 有 NVIDIA 显卡时可把 `+cpu` 的 torch 换成 CUDA 版，速度快一个数量级；纯 CPU 每秒语音需要数秒计算。
- 路径可以用环境变量覆盖：`COSYVOICE_HOME`（CosyVoice 源码目录）、`COSYVOICE_MODEL`（模型目录）。
- 自检：`~/.local/share/unheard-tts/venv/bin/python <repo>/tools/tts_lines.py --help` 能打印帮助即可。

用法见 [自制剧本 · 配音](case-authoring.md#6-配音)。

## 5. 常见问题

| 现象 | 处理 |
| --- | --- |
| 编辑器里案件节点显示成占位符 / 脚本报 “not a tool script” | 编辑器插件用到的脚本必须带 `@tool`（见 `AGENTS.md`），改完重启编辑器 |
| 新加的图片 / 音频在游戏里找不到 | 先 `godot --headless --path game --import` 生成 `.import` |
| 案件列表里没有新案件 | 取消筛选，检查是否出现在「退件」层；打开开发者模式查看原因和路径，再重新扫描。无需为用户包运行导入 CLI。 |
| CosyVoice 日志出现 `no frontend is avaliable` | 文本规范化模型下载失败，不影响使用；数字由脚本自己转成中文 |
| 窗口被遮挡时截图脚本很慢 | Godot 在窗口不可见时降到 1 FPS，属正常 |

调查快捷键：`N` 暂停并记录时间轴批注，回车保存、Esc 取消。在顶栏「?」可随时查看操作；旧案件存档没有批注时按空列表读取。
`[` / `]`（或底栏对应按钮）在当前房间能听清的台词间跳转。按句首前 0.5 秒的落点找前后句，没有匹配就留在原处。

### 调查工作台

底部磁带机保留可拖动时间轴和批注旗；实体键可跳句或写批注。卷盘只采样录音时间，倍速时自然加快，暂停时不动。VU 指针显示此刻可听声源中最大的声学增益（含分类音量），不是音频波形。表针快速起跳、缓慢回落只用于显示。110 像素高的控制台将琴键与时间刻度分行，两个卷盘之间能看见磁带；机械按键走音效音量。

顶栏以深色皮革包边，案件名签沿用档案室的「教学」或档案编号；多层地图用纸质楼层索引切换，当前层以红褐色顶边标示。

笔记本的三个纸签分别翻阅记录、人物与问题。记录写在横格旧纸上，说话人的时间码和名字沿用其棋子色，环境音和自己的批注用普通墨色。点记录页右上角的检索键展开或收起人物、房间和关键词筛选；收起不会清空条件。

在人物页点棋子对应的照片卡（也可直接点地图棋子），从展开的名牌中选择身份；选「未指认」可撤下。照片和简介只代表玩家的选择，不提示正误。

问题页逐题勾选后提交。存疑章对应本次未全对，结案章和评级沿用原计分规则；复盘仍可点关键时刻回听。

默认整层视图（含换层）完整显示四条纸边和右下投影；滚轮放大后仍跟随监听者。台灯从左上照向深色桌面，暗角不覆盖房间、文字或棋子。监听者所在房间保持暖光，其余房间按声学距离呈逐级加深的暗褐色；颜色变化不改变能听到的内容。

图纸上的门只在墙线厚度内留出缺口，用一条细线表示开闭；相隔两墙的门保留暗走道，取两侧较暗的照明，地板纹理已淡化；灯光、颗粒和翻页动效只用于显示。设置 → 工作台 → 胶片颗粒可即时关闭，偏好存放在 settings.cfg，不改案件存档。

### 安装用户案件

**自动扫描（桌面和 Android）**：在档案室顶栏点「选择目录」，选择存放案件的文件夹。可同时放多个 ZIP 和解压后的案件子目录（每个子目录有自己的 `case.json`）。如果所选目录本身含 `case.json`，则只读取这一案。不会递归搜整块磁盘。请把案件放在专用目录，避免把无关 ZIP 列为退件。

选完立即扫描，返回档案室时只更新存档状态，不再重复扫描，也不在后台监听目录。Android 会在应用私有目录保存卷标、人物简介和海报索引，重启后仍可直接浏览。首次进入、索引失效、更换或移除目录、导入 ZIP、手动重新扫描时才重建索引。手动增删或替换文件后，请点「案件目录 → 重新扫描案件」。启动时标题页只检查本机存档，不等外部目录扫描；点「继续」后才核对可用案件，找不到可继续的案件时留在档案室。档案室先显示「正在查找案件」，再按实际处理进度显示已检查数量、总数和当前文件名。进度包含内置、默认目录和所选目录的去重结果；扫描结束后，目录弹窗只统计所选目录的可用案件和退件。顶栏按钮变为「案件目录」，可以查看路径和数量、重新扫描、更换或移除。一次记住一个额外目录（`settings.cfg` 的 `case_directory`）；移除只断开关联，不删原文件和存档。Android 请选择系统允许授权的子目录并确认「使用此文件夹」。如果移动了目录、拔出存储卡或撤销了授权，重新选择即可。扫描直接读取源文件，调查期间不要移动或替换文件。开案时直接切到放映画面，只核对选中的原件。进度条统计已处理的语音和音效，跳过或关闭片头不跳过加载。找不到原件或 ID 不一致时返回档案室。触屏版波形按台词时段和响度示意，不再额外解码全案音频，不影响实际播放或跳句。Android 打开授权目录中的 ZIP 时会尝试为当前案件创建临时副本以减少随机读取，不会将其作为第二份案件永久导入。

**桌面默认目录**：在设置中点「案件目录 → 打开」会创建并打开本机案件目录。把案件文件夹或 zip 放进去，不要把音频或 `case.json` 单独扔在顶层。重新启动游戏，或在设置里打开「开发者模式」后到档案室点「重新扫描案件」。开发者模式默认关闭，单独保存在 `settings.cfg`；开启后卷标显示警告，详情卡列出路径和全部校验信息。普通模式也能看到退件的首要原因。

Android 导出还需 JDK、Android SDK 及同版本 Android 导出模板；配置方法和签名变量见 [打包发布](packaging.md#android仅外部案件)。
