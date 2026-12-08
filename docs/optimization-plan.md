# 优化方案（对照《疑案追声》原作）

本方案综合了两轮评审：玩法 / 推理体验，以及 UI / 美术。按阶段执行，每个阶段单独提交、单独验收。执行者先读 `AGENTS.md`，下文的约束都以它为准。

## 0. 执行前须知

### 0.1 必须遵守的项目约束

- 只改 `.github/workflows/`、`game/`、`tools/`、`docs/`、`README.md`、`AGENTS.md`，不碰 `legacy/`。
- `TimelineClock` 是唯一时间源。角色位置只来自 `TrackMath.sample`。任何新显示逻辑（防重叠、高亮、复盘）都是纯显示，不能改变角色的实际轨迹，也不能在帧之间保存会影响结果的状态。`tests/test_seek_consistency.gd` 必须继续通过。
- 编辑器插件会用到的脚本（数据资源、`CaseJson`、`CaseValidator`、`CaseMap` 与地图节点、`UiTheme` 等）保持 `@tool`。
- `case.json` 是源数据。case0、1、2、3、8、9 的源头是 `case.play`，改这几个案件的内容就改剧本，再用 `tools/compose_case.py` 编译。`case.tres` / `map.tscn` 只能由导入 CLI 生成，不要手改。
- 不要在 `tts_lines.py` 运行时编译剧本。
- 文档（中文）与代码同步更新：`docs/case-authoring.md`（字段、剧本格式、校验提示）、`docs/setup.md`、`docs/packaging.md`、`README.md`。
- 提交用 conventional commits，不签名。

### 0.2 每个阶段结束都要跑

```bash
G=~/.local/share/godot/Godot_v4.7.2-stable_linux.x86_64
cd game
../.venv/bin/gdformat --line-length=120 core map ui addons/case_editor tests
../.venv/bin/gdlint core map ui addons/case_editor tests
$G --headless --path . --import
$G --headless --path . --script res://addons/case_editor/import_cli.gd    # 只能有 WARN，不能有 ERROR
$G --headless -s -d res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://tests
```

导入稳定性（已完成，提交 `8b60688`）：在上述导入后记录生成文件，再运行一次 `import_cli.gd`，两次输出须逐字节一致；对未改源文件的案件，`git diff -- game/cases/` 中不应出现无关改动。

改了剧本还要跑 `python3 tools/compose_case.py <case> --check` 和 `python3 tools/pacing.py <case>`，不能有节奏错误。

UI 改动需要截图自查：临时写一个 `extends SceneTree` 的脚本，不加 `--headless` 运行，用 `root.get_texture().get_image().save_png()` 截图，查完删掉脚本，不要提交。

### 0.3 需要人先拍板的事项

下面几项交给执行者之前先填好；没填的项对应任务跳过。

| 事项 | 选项 | 决定 |
| --- | --- | --- |
| 新游戏名（替换「疑案追声」） | 自定 | 《耳证》，英文名 Earwitness |
| 整体美术方向 | A 暖色档案风（地图像摊在桌上的旧图纸）/ B 冷色蓝图风（向原作靠拢） | A |
| 提交答案的限制 | A 按提交次数评级，不限次数 / B 每次答错锁定 30 秒 | A |
| 是否重写 case4 | 是 / 否 | 否 |

### 0.4 工作区里已有的未提交改动（已完成，提交 `3d68e62`）

`game/ui/game.gd` 与 `README.md` 里有一个已完成的修复：鼠标在地图区域内滚轮才缩放。阶段 1 开始前先提交：`fix(ui): only zoom the map when the wheel is over it`。

---

## 阶段 1：改名为《耳证》（Earwitness）（已完成，提交 `4161e9f`）

开源后，窗口标题、主界面和 Windows 程序名都显示原作名，容易被当成冒名产品。

- `game/project.godot` 的 `config/name` 改为「耳证」，`config/description` 同步改写；`game/export_presets.cfg` 里 Windows 的 `application/product_name` 改为「耳证」。
- `game/i18n/strings.csv` 的 `APP_TITLE`：中文「耳证」，英文「Earwitness」。主界面不要再用 unheared 当副标题，它和原作英文名 Unheard 只差一个字母。
- `README.md` 标题改为「耳证（Earwitness）」，写明仓库名 unheared 是历史原因保留；`docs/packaging.md` 里写到游戏名和存档目录的地方一起改。README 保留「玩法受《疑案追声》启发，非官方」的说明。
- 导出文件名（`export_presets.cfg` 的 `export_path`，以及 `docs/packaging.md` 里的打包命令和 release 附件名）从 `unheard` 改为 `earwitness`。
- 改 `config/name` 会改变存档目录（`user://` 跟着项目名走）。在 `SaveGame` 里加一次性迁移：新目录没有存档、旧目录（`app_userdata/疑案追声/saves/`）有时，复制过来。在 `docs/packaging.md` 写明。

验收：标题栏、主界面、导出的 exe 属性里都是新名字；旧存档迁移后能读到。

提交：`feat!: rename the game to Earwitness and migrate old saves`

补充：CI 导出产物改名为 `earwitness-${{ matrix.preset }}`，并在 0.1 中纳入工作流目录。（已完成，提交 `688bb8b`）

---

## 阶段 2：地图可读性（已完成，提交 `14b770d`）

只改代码，不需要新素材。

### 2.1 棋子最小屏幕尺寸和防重叠

文件：`game/core/actors/actor_dot.gd`、`game/core/actors/actor_system.gd`。

- 现在 `RADIUS = 14`、`PORTRAIT_RADIUS = 17` 是世界坐标；整层缩进一屏时，屏幕上只有十几像素。改成按相机缩放补偿：屏幕上的半径不小于 18 px（头像 22 px），放大以后不再继续变大。可以在 `ActorSystem` 里每帧拿到相机缩放，设置每个棋子的 `scale`；这只是显示状态，不影响时间轴。
- 防重叠：同一房间里两枚棋子的屏幕距离小于两倍半径时，按稳定顺序（角色 id）绕中心点散开显示。偏移只加在绘制上（例如一个子节点的 `position`），`ActorDot.position` 仍然等于 `TrackMath.sample` 的结果。点击判定（`actors.dot_at`）要用显示后的位置。
- 编号角标字号随之放大，保证 `10` 这样的两位数也能看清。

验收：截图里血色晚宴 10:11 的厨房（10 号、4 号）和画室（6 号、5 号）能清楚分开；`test_seek_consistency.gd` 通过；新增测试：两枚重合的棋子显示位置不同、实际位置不变。

### 2.2 不在的房间别压得太暗

文件：`game/map/map_style.gd` 的 `LIGHT_LEVELS`（现为 `1.0, 0.8, 0.5, 0.3`），以及 `game/map/lit.gdshader`。

- 最暗一档提到约 0.55，青色单色化减弱，保证家具轮廓和房间名在任何房间都能看清。「听不见」主要交给声音和字幕表现。
- 这是纯视觉改动，改完对所有案件截图自查。

### 2.3 地图文字

- `game/map/room.gd` 里房间名是 14 号字，`game/map/stair.gd` 里楼梯标签是 11 号字。和棋子一样按相机缩放补偿，保证屏幕上不小于 15 px / 13 px。
- 房间名加半透明底板，避免压在墙线和家具上（白桦岭「护士站」、血色晚宴「大厅」）。
- `game/ui/game.gd` 顶栏的 `HELP_HINT` 一整行 12 号字太挤。换成一个「?」按钮，点开或悬停显示完整操作说明；顶栏只保留案件名、楼层页签和当前位置。

### 2.4 地图填满画面

- `Game._fit_camera` 现在留白很多（`FIT_PADDING = 0.9`，且地图下方空着一大块）。改成 0.96 左右，并让地图在地图区域内居中。
- `map/backdrop.gdshader` 的外景纹理太杂，加一个整体变暗、降低对比度的参数。

提交：`feat(map): readable tokens, labels and lighting at fit zoom`

---

## 阶段 3：推理线索和反馈（已完成，提交 `ca63c1d`、`255b603`、`ea6f51f`）

### 3.1 人物简介（数据链路）（已完成，提交 `ca63c1d`）

- `game/core/data/character_data.gd` 加 `@export_multiline var description: String = ""`。
- `game/core/io/case_json.gd` 读写角色的 `description`。
- `tools/compose_case.py`：在 `## 角色` 下，角色行后面支持 `  简介 <文字>` 子行（和现有的 `  音色` 子行同一种写法），写进角色的 `description`。注意已有的 `h.get("简介")` 是案件级的简介，不要混在一起。
- `CaseValidator`：有角色没写简介时给一条 WARN。
- 编辑器插件里能看到和编辑这个字段。
- 文档：`docs/case-authoring.md` 的角色字段表和剧本格式一节。

注意：简介要写成**名单上的身份信息**（职业、和案子的关系、一两句特征），玩家要拿它和地图上的编号对应，所以不能写出编号或泄露凶手。

### 3.2 人物页改成卡片（已完成，提交 `255b603`）

文件：`game/ui/hud/side_panel.gd`。

- 现在每行是一个色块、「N号」和一个下拉框，下面空着一大片，色块颜色和地图上的灰色剪影也对不上。改成每个编号一张卡片：左侧画一个和地图上一样的棋子（剪影加编号角标，可复用 `ActorDot` 的绘制）；右侧是指认下拉框，选了身份后显示该身份的头像和简介。
- 再加一个「名单」区，列出所有身份和简介，这就是玩家推理用的线索表。
- 点卡片时地图上对应的棋子高亮；点地图上的棋子时滚动到对应卡片（`highlight_person` 已有）。

### 3.3 提交答案与评分（已完成，提交 `255b603`）

文件：`game/core/progress/scoring.gd`、`game/ui/game.gd`、`side_panel.gd`、`save_game.gd`。

- `Scoring.Result.solved()` 现在只看问题。改成问题全对、身份也全对才算破案。
- 身份只告诉玩家「答对 x / y 个」，不标出是哪几个；问题仍然标出对错。
- 按 0.3 的决定：A 在存档里记录提交次数，破案时按次数给评级（例如 1 次 S、2–3 次 A、更多 B），显示在结果和档案室里；或者 B 答错后锁定 30 秒。
- 更新 `tests/` 里和评分有关的测试，新增「身份没全对不算破案」的用例。

### 3.4 破案复盘（已完成，提交 `ea6f51f`）

- `case.json` 加可选字段 `truth_beats: [{"t": 秒, "text": "..."}]`，`CaseData`、`CaseJson`、`compose_case.py` 一起支持（剧本里用一个 `## 复盘` 段，每行 `mm:ss 文字`）。
- 破案后不再弹出纯文字对话框，改成一个复盘面板：先显示 `truth` 全文，下面按时间列出 `truth_beats`，点一条就关掉面板并跳到那个时刻。
- `CaseValidator`：`truth` 为空时给 WARN；`truth_beats` 的时间超出案件时长给 ERROR。

提交：分三次，`feat(cases): character descriptions`、`feat(ui): people cards and stricter solving`、`feat(ui): solution recap with jump-to beats`

---

## 阶段 4：内容补全（已完成，逐案提交见下表）

以数据和剧本为主。case1、2、3、8、9 改 `case.play`；case4–7 直接改 `case.json`。

1. **所有案件写人物简介**（9 个案件，共 69 名角色）。依据各案件的台词和 `truth` 写，不要编造与剧情矛盾的信息。（已完成，提交号见下表。）
2. **case4–7 补 `truth`**（现在为空，破案时只显示默认的一句话）。通读台词和问题答案后写，150–300 字。（已完成，提交号见下表 case4–7。）
3. **所有案件补 `truth_beats`**，每案 4–8 条关键时刻。（已完成，提交号见下表。）
4. **关键事件音效**。case1–7 没有任何音效事件；case8、9 已有 `sfx_knock` / `sfx_thud` / `sfx_thunder` / `sfx_phone` / `sfx_impact`（在 `game/cases/case8/audio/` 和 `case9/audio/` 里）。给每个案件的凶案和关键转折加 2–5 个音效（倒地、撞击、摔门、玻璃碎），音效文件复制进本案的 `audio/`，`loudness` 0.7–1.0，保证能穿墙把玩家引过去。用剧本的案件写 `~ 标签 文件 房间|角色 响度` 行。（已完成，提交号见下表。）
5. **（可选，看 0.3 的决定）重写 case4**：现在只有 12 分钟、53 句台词、3 道题。按 case1–3 的做法写 `case.play`，两层地图，20 分钟以上，`furnish.py` 摆家具，CosyVoice 配音（流程见 `docs/case-authoring.md` 第 12 节）。（按 0.3 决定不执行；保留原案。）

每改一个案件：编译（如果有剧本）、导入、跑测试。

逐案提交（角色简介和复盘只改相应案件的源文件，再编译、导入；台词及配音不变）：

| 案件 | 完成记录 |
| --- | --- |
| case1 · 办公室谜案 | 已完成，`bca7804` |
| case2 · 剧院魅影 | 已完成，`6ee3368` |
| case3 · 美术馆 | 已完成，`f440657` |
| case4 · 豪宅密室谋杀案 | 已完成，`85c0cb3` |
| case5 · 海神号谋杀案 | 已完成，`b20dd97` |
| case6 · 血色晚宴 | 已完成，`d6a0668` |
| case7 · 永夜酒店谋杀案 | 已完成，`1f33ab5` |
| case8 · 白桦岭疗养院 | 已完成，`bf4d126` |
| case9 · 午夜电台 | 已完成，`ce1903d` |

核对说明：case6 的旧末题将夫人设为真凶，且选项里没有画家；录音 19:05 却是画家承认自己瞒着夫人下毒。现改问谁承认亲自下毒，以原声为准，保留对夫人动机的独立问题。case4 的录音是事后询问，书房闷响标为证词回声，并非新增案发现场对白。

---

## 阶段 5：新手引导、设置、笔记、外围界面

### 5.1 教学案件（已完成，提交 `eff9730`）

- 《教学 · 空盒交接》用 `case.play` 写，一层两室、三名人物。卷宗按顺序教：暂停与拖动、换房聆听、指认、跳句、写批注、提交答案，不设强制引导。
- 目录名要让它排在档案室最前（档案按目录名自然排序，例如 `case0`），并在卷宗里标明「教学」。
- 阶段 6 第一轮小修：档案室和卷宗给教学案独立卷标，正式案保留 01–09；调查内点「?」可重读卷宗六步说明。（已完成，提交 `289e29e`）
- 配音用 CosyVoice（`tts_lines.py`），编译、导入、测试流程同上。

### 5.2 设置（已完成，提交 `75e41c5`）

标题页与调查顶栏共用设置窗口。音量、全屏和字幕字号即时生效。

- 用 `ConfigFile` 存到 `user://settings.cfg`，启动时（`main.gd`）读取并应用。
- 加字幕字号（`SubtitleView` 22 号字可调）、语言切换（`strings.csv` 已有英文；语音仍是中文）。
- 语音 / 音效 / 脚步声分开调音量：先看 `AudioBuses.setup()` 的总线结构，再决定是新增总线还是在 `CueScheduler` 里按类型乘音量。不能破坏 `Room` / `Muffled` / `Far` 的声学效果。
- 游戏内也能打开设置（顶栏加一个齿轮）。
- 设置、复盘、操作说明和批注对话框统一为无标题栏面板，标题和按钮均在面板内。（已完成，提交 `0a608f0`）
- 暂时隐藏语言选择，保留选择器代码和已有 `settings.cfg` 的 `locale` 字段。（已完成，提交 `7a9afe9`）

### 5.3 笔记和时间轴

文件：`side_panel.gd`、`game/ui/hud/scrubber.gd`、`game/core/progress/transcript.gd`。

- 笔记可以按角色（编号）或房间筛选，加关键词搜索。（已完成，提交 `547fcdd`）
- **时间轴批注（参考原作的「弹幕」）**：玩家在当前时刻写一句话（例如「客厅的人在打电话」），存进存档。之后无论监听者在哪个房间，播放到这个时刻时，这句话都会从地图上方飘过；进度条上也有标记，笔记里也能看到，点击可跳转。按键加一个「添加批注」（建议 N），设置里可以关掉飘字。批注的显示只取决于当前时间，倒带、拖动后表现一致。（已完成，提交 `25a320e`）
- 笔记内可编辑或删除批注；删除先确认，更改即时写回存档。（已完成，提交 `c2f9986`）
- **跳到上一句 / 下一句台词**：只在监听者当前位置能听清的台词之间跳（按 `Acoustics` 判断说话人所在房间），跳到那句开头前 0.5 秒。底栏加两个按钮，键盘用 `[` 和 `]`（在 `project.godot` 里加输入动作）。没有下一句时不动。新增测试：跳转结果和顺序播放到该时刻的状态一致。（已完成，提交 `9748c86`）
- 笔记为空时显示一段简短的玩法说明，而不是一行小字。（已完成，提交 `547fcdd`）

### 5.4 主界面、档案室、卷宗

- **档案室**：`case_cabinet.gd` 的 `MAX_DEPTH = 6` 让第 8、9 份的标签完全看不到，第 7 份的标签被抽屉上沿裁掉一半。改成案件再多也能看到全部标签（压缩 `STEP`、分两排，或者滚动到哪就露出哪），新增或调整测试。（已完成，提交 `1f5197d`）
- **卷宗**：涉案人物现在是空的深色圆圈和很小的名字。改成小卡片（名字加简介，有头像就显示头像），填满右页的空白；删掉左页海报下面重复的「档案 01」。（已完成，提交 `1f5197d`）
- **主界面**：副标题字太小、颜色太淡，调大调亮；菜单字号再大一些；加「继续上次的案件」（读最近修改的存档）和版本号（`project.godot` 加 `config/version`，同时更新 `docs/packaging.md` 第 6 节）。（已完成，提交 `1f5197d`）

阶段 5 两轮均已完成：界面改进及其小修见 5.2–5.4，教学案件见 5.1。

---

## 阶段 6：美术（需要新素材，按 0.3 的方向）

这一阶段需要生成图片。执行环境不能生成图片时，只做代码部分，把需要的素材清单写进 PR 说明，由人生成后放进 `tools/art_sources/`，再运行 `python3 tools/art_sheets.py`。

1. **家具统一成纯俯视视角。** 现在冰箱、灶台、椅子、画架、长椅是正面或斜侧面画的，像立着贴在地上，尺寸也不统一。按 `game/art/props/catalog.json` 的清单重新生成洋红底 3×3 素材表，全部严格俯视、统一光照和描边，重新切图，然后重新导入所有案件（尺寸写在 `map.tscn` 里）。
   - 若选方向 B（蓝图风），改为线框图标风格的家具，只画轮廓。
2. **地板纹理**：并入 6.4 第五项。（已完成，提交 `59f7471`）
3. **门**：并入 6.4 第五项。（已完成，提交 `59f7471`）
4. **侦听员的工作台**（方向 A，阶段 6 第二轮，依次独立提交）：
   1. 磁带机底栏：双卷盘从录音时间取角度，随倍速转动、暂停即停；按键控制播放、倒带、快进、倍速、跳句和批注，配机械声。指针显示听者位置当前最响的可听声源；保留精确时间、可拖动时间轴及小旗。（已完成，提交 `7e096bf`）
   2. 办案笔记本：三张纸质索引贴；条目用打字机记录和等宽时间戳；筛选、搜索收进默认折叠的工具栏。（已完成，提交 `7b10a11`）
   3. 贴照片指认：人物卡、名单呈现为钉住的照片与名牌，点棋子或卡片后选名牌，不用下拉框。（已完成，提交 `6fec93a`）
   4. 盖章结案：在案卷上勾选答案，提交时根据原判定盖「结案」或「存疑」章，带短动效、音效；评级、复盘同风格。（已完成，提交 `29ba38b`）
   5. 整体氛围（含 6.2、6.3）：桌面平面图外框、边缘压暗与台灯光晕，可关闭的淡胶片颗粒，标题和人名使用档案室衬线字体，切页和悬停带短动效。地板降低对比、缩格子；门改为墙上缺口和细线。（已完成，提交 `59f7471`）

   用程序绘制而非新贴图，纹理在文字下方。动画不参与时间、存档和判定。每项完成前运行 0.2 全套检查，各截血色晚宴、白桦岭、教学案；磁带机还要分别检查播放、暂停。
5. **头像**：为 case0–3 各生成一张方向 A 的肖像表，按 `docs/case-authoring.md` 1.1 节切图。
   - 表 8–11 的角色格序、停用旧人物格子及供图清单（已完成，提交 `3fede0c`）。
   - 四张原图 `portraits_8`–`portraits_11` 与 23 张新头像（已完成，提交 `5b08374`）。
   - 教学海报：放映室与空胶片盒，区别于《剧院魅影》的舞台构图（已完成，提交 `5b08374`）。
6. **配音音色**：case1–3、6、8、9 共用同一批参考音色，比如 case6「老爷」的音色又在 case1、case3、case8 里演了别人。为每个案件准备独立的参考音频（`tools/voice_prompts/`，不提交），重新配音后重新编译。这是可选项，耗时很长。

提交：素材和代码分开提交，例如 `feat(art): top-down furniture set`、`feat(ui): unify the in-game look with the archive style`。

---

## 建议的执行顺序

1. 阶段 0.4 的已有修复 → 阶段 1 改名（开源前先做）
2. 阶段 2 地图可读性
3. 阶段 3 推理与反馈 → 阶段 4 内容补全
4. 阶段 5 引导、设置、外围界面
5. 阶段 6 美术

阶段 2、3、5 只涉及代码，可以分给不同的执行者并行；阶段 4 依赖阶段 3 的数据字段。每个阶段完成后在 `docs/optimization-plan.md` 对应条目后面标上「已完成」和提交号。
