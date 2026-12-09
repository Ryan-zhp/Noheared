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

- 阶段 2 将最暗一档提到约 0.55，以保证家具轮廓和房间名在任何房间都能看清。阶段 7 改用暗褐色调，按 7.2 的亮度分档，沿用本节的可读性标准。「听不见」主要交给声音和字幕表现。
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

1. **家具统一成纯俯视视角。**（已完成，提交 `15482f1`）现在冰箱、灶台、椅子、画架、长椅是正面或斜侧面画的，像立着贴在地上，尺寸也不统一。按 `game/art/props/catalog.json` 的清单重新生成洋红底 3×3 素材表，全部严格俯视、统一光照和描边，重新切图，然后重新导入所有案件（尺寸写在 `map.tscn` 里）。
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

   **6.4 视觉打磨**（不改变侦听、时间轴及判定）：

   | 项目 | 自查要点 | 状态 |
   | --- | --- | --- |
   | 磁带机 | 110 px 底栏、约 60 px 双卷盘及带路、可下沉琴键、放大刻度表和仅绘制用的阻尼回落；保留时间码与可拖动时间轴 | 已完成，提交 `2c4ae54` |
   | 门 | 门洞只切开墙线，暗通道采用两侧较暗照明；一条细线表示开闭 | 已完成，提交 `b189559` |
   | 图纸 | 默认整层和换层时，四条纸边与投影都留在桌面内；左上暖灯和暗角只作用于桌面，不压暗房间 | 已完成，提交 `c73aa95` |
   | 顶栏 | 皮革缝线、档案名签、与笔记本共用的楼层索引贴；「教学」不占用正式编号 | 已完成，提交 `92c80cf` |

   三案截图自查：本地 `game/reports/stage6-polish/index.html` 汇总 17 张原图（教学、血色晚宴、白桦岭；另含磁带机播放/暂停与两份双层案件的二层页签）。

5. **头像**：为 case0–3 各生成一张方向 A 的肖像表，按 `docs/case-authoring.md` 1.1 节切图。
   - 表 8–11 的角色格序、停用旧人物格子及供图清单（已完成，提交 `3fede0c`）。
   - 四张原图 `portraits_8`–`portraits_11` 与 23 张新头像（已完成，提交 `5b08374`）。
   - 教学海报：放映室与空胶片盒，区别于《剧院魅影》的舞台构图（已完成，提交 `5b08374`）。
6. **配音音色**：case1–3、6、8、9 共用同一批参考音色，比如 case6「老爷」的音色又在 case1、case3、case8 里演了别人。为每个案件准备独立的参考音频（`tools/voice_prompts/`，不提交），重新配音后重新编译。这是可选项，耗时很长。

提交：素材和代码分开提交，例如 `feat(art): top-down furniture set`、`feat(ui): unify the in-game look with the archive style`。

---

## 阶段 7：统一调色（只改代码，不需要新素材）（已完成，提交 `73d6441`）

目标：游戏界面从「深蓝灰阅读器 + 暖色桌面」收敛成同一张侦探工作台——深胡桃木底、黄铜、旧纸、墨色。0.3 已定方向 A（暖色档案风），但全局主题、地图底色和不在场房间的着色仍是冷色，跟书桌、档案和录音机不搭。

以下色值已在 1600×900 截图里试过（档案室、case6、case8），直接照抄；只有标「可微调」的允许 ±10% 的调整。

### 7.1 全局主题 `game/ui/ui_theme.gd`

冷色来源之一：按钮、下拉框、对话框、档案室索引都继承这里。

| 常量 | 现值 | 新值 |
| --- | --- | --- |
| `BG` | `Color(0.047, 0.063, 0.086, 0.97)` | `Color(0.082, 0.063, 0.047, 0.97)` |
| `BG_LIGHT` | `Color(0.086, 0.110, 0.145, 1.0)` | `Color(0.141, 0.102, 0.075, 1.0)` |
| `LINE` | `Color(0.80, 0.85, 0.90, 0.16)` | `Color(0.90, 0.80, 0.62, 0.18)` |
| `TEXT` | `Color(0.90, 0.92, 0.94)` | `Color(0.925, 0.886, 0.81)` |
| `TEXT_DIM` | `Color(0.55, 0.61, 0.68)` | `Color(0.66, 0.58, 0.47)` |

`ACCENT`、`ALERT` 不变。改完检查 `rg "Color\(" game/ui` 里有没有另外写死的蓝灰色（蓝分量明显大于红分量的深色），一并换成上面的常量或暖色。

### 7.2 地图底色 `game/map/map_style.gd`

| 常量 | 新值 |
| --- | --- |
| `INK` | `Color(0.051, 0.039, 0.031)` |
| `BACKDROP` | `Color(0.071, 0.055, 0.043)` |
| `WALL` | `Color(0.039, 0.031, 0.024)` |
| `MASS_EDGE` | `Color(0.75, 0.62, 0.45, 0.2)` |
| `LABEL_PLATE` | `Color(0.06, 0.045, 0.035, 0.78)` |
| `PLAN_PAPER` | `Color("a99a7c")`（现在的 `c7bba1` 在暗场里太白，可微调） |
| `LIGHT_LEVELS` | `[Vector2(1.0, 1.0), Vector2(0.72, 0.0), Vector2(0.58, 0.0), Vector2(0.48, 0.0)]` |

`LIGHT_LEVELS` 最暗一档比 2.2 节定的 0.55 略低，是因为不再偏青以后，同样的亮度看起来更亮；验收时家具轮廓和房间名仍须看得清，看不清就回调到 0.52。

### 7.3 不在场房间 `game/map/lit.gdshader`

不在场房间现在与青色单色 50% 混合，这是地图发灰绿的主因。改成暗褐（旧照片）单色：

- `shade_dark` → `vec3(0.03, 0.022, 0.016)`
- `shade_light` → `vec3(0.55, 0.45, 0.33)`
- 混合比 `mix(c.rgb, mono, 0.50)` → `0.55`

同步改注释和文档里的「变青」「带青色」：`map/map_style.gd` 第 4 行、`map/case_map.gd` 的 `light_from` 注释、`lit.gdshader` 顶部注释、`AGENTS.md` 的 Spotlight 一条（warm-vs-teal → warm-vs-sepia）、本文件 2.2 节。

### 7.4 笔记本 `game/ui/hud/side_panel.gd`

问题：整面亮奶油色，每条记录是一张带彩色左边框的卡片，比地图还抢眼。

- 侧栏底纸：`ArchivePaper.surface()` → `ArchivePaper.surface(Color("d3c19b"))`。只改侧栏，不要改 `ArchivePaper.SHEET`（档案室的卷宗仍用原色）。
- `_note_entry`：去掉卡片底色和彩色左边框，改成横格本的样子——底色透明，只有一条 1px 下划线 `Color(ArchivePaper.RULE, 0.55)`，内边距左右 6、上下 7；悬停底色 `Color(1, 0.97, 0.88, 0.25)`。
- 去掉左边框后，说话人的颜色要在文字里保留：时间码和「N 号」/人名那一行用 `accent` 着色（压暗到在 `d3c19b` 上对比度够，例如 `accent.darkened(0.35)`），正文仍用 `ArchivePaper.INK`。没有说话人的条目（环境音、旁白）不着色。
- 人物页、问题页的卡片如果也用 `ArchivePaper.CARD` 当底，改成 `Color("e0d0ac")`，和新底纸拉开一点层次但不再发亮。

### 7.5 档案室 `game/ui/case_cabinet.gd`

- `STEEL` `Color(0.21, 0.25, 0.23)`（灰绿）→ `Color(0.20, 0.165, 0.13)`（发黑的胡桃木 / 烤漆铁）。抽屉框、抽屉面板和拉手都由它派生，派生的 `lightened` / `darkened` 不用动。
- 拉手底色 `Color(0.10, 0.11, 0.10)` → `Color(0.11, 0.09, 0.07)`。
- 左侧「案卷索引」按钮现在是全局主题的默认按钮。7.1 改完后它会自动变暖；如果仍然像软件按钮，给它们加和卷宗标签同源的样式：底色透明，下边一条 `Color(MANILA, 0.25)` 细线，选中项用 `MANILA_DARK` 底 + `INK` 字。

### 7.6 人物棋子 `game/core/actors/actor_dot.gd`

未识别时的灰色剪影偏冷：`PAWN_BG` → `Color(0.17, 0.15, 0.13)`，`PAWN_FG` → `Color(0.60, 0.56, 0.50)`。编号徽章的颜色是人物区分色，不要动。

### 7.7 不做的事

- 不改字体、字号、布局、控件结构；不动 `ACCENT` 和人物区分色。
- 不改地板贴图、家具、海报、肖像等素材。
- 不改 `legacy/`。

### 7.8 验收

1. 0.2 的全部检查通过（gdformat、gdlint、import、import_cli、gdUnit4 全绿）。
2. 1600×900 截图：标题、档案室、case6（监听者在画室）、case8（监听者在护士站）。我（验收方）会用同一个截图脚本对比改前改后，标准是：
   - 画面里不再有明显的青、蓝灰、灰绿色块（地图外的背景图、海报本身除外）。
   - 不在场房间是暗褐色，家具轮廓和房间名都能看清；监听者所在房间仍是最亮、最暖的。
   - 笔记本亮度低于地图里最亮的房间，条目之间只有横线，说话人能凭颜色区分。
   - 抽屉、索引按钮、顶栏、录音机、设置对话框属于同一色系。
3. 编辑器插件里打开任一 `map.tscn` 没有报错（`MapStyle`、`UiTheme` 仍是 `@tool`）。

提交：`feat(ui): warm palette across HUD, map shading and archive`。完成后在本节标题后标「已完成」和提交号。

---

## 阶段 8：案件包（程序只是容器）— 已完成（`68d6c6f`、`ac45d83`、`d4def2c`、`4e6fee2`、本提交 `docs: case packs`）

目标：一个案件 = 一个自包含的「案件包」（文件夹或 zip）。游戏启动时扫描内置包和用户包，运行时从 `case.json` 现场搭出案件和地图。内置案件也改成同样的包、走同一条加载链路。包里可以自带家具、地板 / 墙面 / 外景材质、门和楼梯样式、墙面装饰；档案室改成片盒架，承载任意数量的案件。

### 8.0 已定的决策

| 项目 | 决定 |
| --- | --- |
| 包的形式 | 文件夹和 zip 都支持；只含数据，不含脚本 |
| 用户包位置 | `user://cases/`；设置里加「打开案件目录」按钮（目录不存在时先创建） |
| 内置案件 | 一并改成包，运行时读 `case.json`；`case.tres` / `map.tscn` 只给编辑器插件用，继续生成和提交，导出版不包含 |
| 内置素材 | 海报、幕布画面、头像搬进 `game/cases/<id>/art/`；家具、地板、外景等共用素材库留在 `game/art/` |
| 可替换的地图构成 | 每个房间：地板、墙面材质；每扇门：样式；整张地图：外景、楼梯样式；家具（含墙面装饰）可自带图片和尺寸表 |
| 存档 | 照旧按案件 ID 存，不做迁移；ID 冲突的包不加载 |
| 出错 | 有 ERROR 的包不进片盒架，进「退件」层；只有 WARN 的照常加载 |
| 开发者模式 | 设置里开关：显示完整校验信息和包路径、「重新扫描案件」按钮、有 WARN 的包显示提示标记 |
| 作者工具 | 本阶段不降门槛；新增打包脚本；`furnish.py`、`compose_case.py` 支持包内家具 |
| 加载 | 档案室只读 JSON、海报、小图；进入案件时才读音频 |
| 安全 | 包内路径只能是相对路径，拒绝 `..`、绝对路径、盘符、反斜杠；zip 设大小上限 |

不做：在线下载 / 创意工坊、包内脚本或着色器、包自定义界面主题和灯光、包的多语言。

### 8.1 包的目录格式

```
<id>/                         # 或 <id>.zip（根目录直接是这些文件，或只有一层 <id>/ 目录）
  case.json                   # 必需
  case.play                   # 可选，游戏不读
  audio/*.ogg
  art/poster.jpg              # 竖版海报（png 也可，下同）
  art/screen.jpg              # 开场幕布画面
  art/portraits/<角色 ID>.jpg
  props/catalog.json          # 包内家具目录，格式同 game/art/props/catalog.json
  props/<家具 ID>.png
  materials/floors/<ID>.jpg
  materials/walls/<ID>.jpg
  materials/exterior/<ID>.jpg
  doors/<样式 ID>_open.png  doors/<样式 ID>_closed.png
  stairs/<样式 ID>.png
```

`case.json` 新增字段（都可选，旧案件不写也合法）：

| 字段 | 说明 |
| --- | --- |
| `author` | 作者名，片盒卷标和详情卡上显示 |
| `series` | 系列名，决定放在片盒架哪一层；不写时外部包按 `author` 分层，再没有就进「未归档」层；内置案件统一为「馆藏」 |
| `version` | 包版本字符串，只显示 |
| `format` | 已有。游戏只加载 `format` ≤ `CaseJson.FORMAT` 的包，更高的进退件并提示「需要更新游戏」 |
| `map.rooms[].wall_material` | 墙面材质 ID |
| `map.doors[].style` | 门样式 ID |
| `map.stair_style` | 楼梯样式 ID |
| `map.props[]` 中的墙面装饰 | 见 8.4 |

**素材 ID 的查找顺序**：先在包内对应目录找，找不到再到内置素材库找，都没有就用默认画法并给 WARN「找不到材质 X」。包内家具和内置家具同名时，只在这个包里覆盖内置的。

### 8.2 加载链路

新增一个「包来源」抽象（建议 `core/io/case_source.gd`，`@tool`），对上层提供统一接口：`exists(rel)`、`text(rel)`、`texture(rel)`、`audio(rel)`、`list(rel_dir)`、`describe()`（给开发者模式显示路径）。三种实现：

- **内置包** `res://cases/<id>/`：用 `ResourceLoader.exists` / `load()`。导出后原始的 jpg / ogg 不在包里，只能这样读。
- **用户文件夹** `user://cases/<id>/`：`FileAccess`、`Image.load_from_file` + `ImageTexture`、`AudioStreamOggVorbis.load_from_file`。
- **用户 zip** `user://cases/<名字>.zip`：`ZIPReader`；图片用 `Image.load_jpg_from_buffer` / `load_png_from_buffer`，音频用 `AudioStreamOggVorbis.load_from_buffer`。zip 文件本身超过 1 GB 不打开；单个文件读出后超过 64 MB 拒绝。

所有 `rel` 先过同一个路径检查函数，不合规的一律拒绝并记 ERROR。

在来源之上，`CasePack`（建议 `core/io/case_pack.gd`）负责：

1. **扫描**：`CaseLibrary` 改成返回 `CasePack` 列表。先扫 `res://cases/`，再扫 `user://cases/`（文件夹和 `.zip`），按目录名自然排序。
2. **摘要**（扫描时）：解析 JSON，读出 ID、标题、作者、系列、时长、人数、简介；搭出 `CaseData`（不读音频）和地图，跑 `CaseValidator`。结果分 ok / warn / rejected，并保留全部校验信息。海报和卷标小图在档案室需要时再读，读完缓存。
3. **完整加载**（进入案件时）：重新搭 `CaseData`，并通过来源读入全部音频；地图用 `CaseJson.build_map` 现场搭一个 `CaseMap` 实例交给 `game.gd`。`game.gd` 不再依赖 `case_data.map_scene`。

具体改动：

- `CaseJson.build_case` / `build_map` 改成接收来源对象，所有 `load(...)` 都经过来源。`import_dir`（编辑器 / 导入工具用）保持现有行为，内部也走内置来源。文件头注释「运行时只读 case.tres 和 map.tscn」改掉。
- `PropCatalog` 从全局静态目录改成「内置目录 + 包内目录」的合并视图，按包实例化；运行时也会读 `catalog.json`。确认 `game/art/props/catalog.json` 进了导出包，写一个测试或导出检查保证这一点。
- `CaseValidator`：「N 句台词没有语音」改为检查来源里文件是否存在，不依赖 stream 是否已加载；新增 ERROR「路径不合法」「JSON 解析失败」「format 太新」「案件 ID 与 X 重复」；新增 WARN「找不到材质 / 家具 / 门样式 X」「找不到海报 / 幕布 / 头像」（缺海报只是 WARN）。
- **ID 冲突**：内置优先；用户包之间先扫到的优先，后面的进退件。存档仍是 `user://saves/<id>.json`。
- `CaseLibrary.poster` / `screen` / `portrait` / `portrait_for_name` 改成从包取（`art/poster.*`、`art/screen.*`、`art/portraits/<id>.*`），调用方（`case_cabinet.gd`、`game.gd`、`projection_intro.gd`）跟着改。
- 导出配置（`export_presets.cfg` 两个预设）：`exclude_filter` 去掉 `cases/*/case.json`，加上 `cases/*/case.tres, cases/*/map.tscn`；`case.play` 仍排除。

### 8.3 内置案件迁移

- 素材搬家：`game/art/posters/<id>.jpg` → `game/cases/<id>/art/poster.jpg`，`art/screens/<id>.jpg` → `cases/<id>/art/screen.jpg`，`art/portraits/<id>/` → `cases/<id>/art/portraits/`，`.import` 一起搬，用 `git mv` 保留历史。
- `tools/art_sheets.py` 的 `POSTERS_OUT`、`SCREENS_OUT`、`PORTRAITS_OUT` 改到新位置；重新切一次，确认产物与搬家后的文件逐字节一致。
- `case.json` 只在需要时补 `series`（内置不用写，代码里默认「馆藏」）；不改任何台词、走位、问题。
- 编辑器插件和 `import_cli.gd` 继续生成 `case.tres` / `map.tscn`；它们引用的海报、头像路径如有变化一起更新。插件的家具面板列出「内置 + 当前案件包内」的家具。
- 连续导入两次仍须零差异。

### 8.4 地图可替换构成和墙面装饰

不写新字段时，画面必须与现在一致（按 8.11 第 3 条的截图对比验收）。

- **地板**：已有 `floor_material`，查找顺序改成先包内、后内置。
- **墙面**：`Room.wall_material` 有值时，墙线（`WALL_WIDTH` 那一圈）用该材质平铺绘制，墙影 `WALL_SHADE` 保留；同一面墙两侧房间材质不同时，各画各的半边。没有值时保持现在的纯色。灯光着色（`lit.gdshader`）同样作用于墙面材质。
- **门**：`Door.style` 有值时，在门洞位置按门的方向绘制 `<style>_open` / `_closed` 贴图，大小随门宽缩放；门洞、通行判定、声学不变。没有值时保持现在的画法。
- **楼梯**：`map.stair_style` 有值时用贴图画楼梯口，否则照旧。
- **外景**：`map.backdrop` 按包内 → 内置查找。
- **墙面装饰**：家具目录条目新增 `"mount": "wall"`，用于挂画、壁灯、窗、挂钟、壁炉、靠墙书架等：
  - 放置时吸附到所在房间最近的墙（`Room.closest_wall_point` / `closest_wall_direction`），贴图朝向房间内侧旋转，压在墙线内沿上。
  - 默认 `block: false`；壁炉、靠墙书架可写 `block: true`，此时阻挡范围只算在房间内的部分。
  - 不能挂在门洞上：与门的距离小于门宽的一半时给 WARN「墙饰挡住门 X」。
  - `case.json` 里仍写在 `map.props`，可选 `wall` 字段指定吸附到第几面墙；不写就按位置取最近的墙。编辑器里拖动时实时吸附。
- **`.play` 剧本语法**：`房间 … 墙=材质`；`门 A B … 样式=ID`；`## 地图` 下新增一行 `楼梯样式 ID`。`compose_case.py` 把它们写进 `case.json`。

内置素材库这次不新增墙面装饰、门样式等美术，由验收方之后补做。代码和测试先用测试夹具里的小 PNG 验证，内置目录里没有墙饰时 `furnish.py` 跳过墙饰这一步。

### 8.5 作者工具

- `tools/furnish.py`、`tools/compose_case.py`：读取包内 `props/catalog.json`，与内置目录合并；包内同名条目覆盖内置的。`furnish.py` 支持 `mount: wall` 的条目：每个房间最多挂 2 件，避开门洞和楼梯口，不阻挡的墙饰不参与轨迹避让。
- 新增 `tools/pack_case.py`（stdlib）：
  - `python3 tools/pack_case.py game/cases/case8 [--out dist/]`：检查 8.1 的目录格式和路径规则、`case.json` 引用的文件都存在、跑 `pacing.py`，然后打成 `<id>.zip`；不打包 `case.play`（`--with-source` 时才打包），排除 `tools/voice_prompts/`。
  - 有错误时退出码为 1，不写 zip。
- `dist/` 加进 `.gitignore`。

### 8.6 档案室：片盒架

参考概念图（风格参考，文字是占位）：主体 [片盒架](images/stage8-cabinet-reels.jpg)，顶部筛选栏和右侧详情卡借用 [卡片目录柜](images/stage8-cabinet-catalog.jpg)。替换现有的抽屉和卷宗叠放；「取出档案」之后的卷宗页（海报、简介、人物、开始调查）保持不变。界面仍在代码里搭建，片盒和架子先用代码绘制（深色金属、黄铜铆钉、纸卷标），不依赖新美术；之后有美术再替换。

1600×900 下的布局：

- **背景**：沿用档案室现在的书桌背景，压暗。
- **顶栏**（左到右）：「档案室」标题；筛选纸签「全部 / 未结 / 已结」；排序「编号 / 时长 / 人数」；搜索框（匹配标题、作者、系列）；开发者模式下多一个「重新扫描」按钮；有退件时显示「退件 N」小标签，点它跳到退件层。
- **片盒架**（左侧约 1000 px）：
  - 每一层是一个系列，层前有黄铜铭牌：系列名、作者（内置不写）、已结案 x / 共 y。内置「馆藏」在最上面，外部系列按名称排序，「未归档」在后，「退件」永远在最底下。
  - 每个案件是一个立着的片盒：卷标上有海报小图（缺海报时用 `cover` 照片或纯纸）、档案编号、竖排短标题、时长；已结案盖小章并标评级，没打开过的贴「新到」（以有没有存档为准）；退件盒贴红色封条；开发者模式下有 WARN 的盒子角上有黄色小标。
  - 一层放不下时，该层可左右滚动（层两端箭头，或悬停时用滚轮）；层数多时整个架子上下滚动。
  - 选中的片盒向前抽出一截并有暖光描边；方向键切换，回车打开。回到档案室时停在上次选中的片盒。
  - 筛选和搜索后没有案件的层直接收起。
- **详情卡**（右侧约 480 px）：海报、标题、档案编号；外部包另有作者、版本和「外来卷宗」小章；时长、人数、结案状态和评级；简介前几行；主按钮「取出档案」进入现有的卷宗页。退件盒的详情卡显示第一条原因，开发者模式下显示全部校验信息和包路径；退件不能取出。

架上有 100 个案件时，滚动和筛选仍须流畅（不要一次读完所有海报：小图按需加载、缓存）。

### 8.7 设置和开发者模式

- 设置新增「案件目录」一行：「打开」按钮（`OS.shell_open(ProjectSettings.globalize_path("user://cases"))`）。
- 设置新增「开发者模式」开关，存进 `settings.cfg`（`AppSettings`，带默认值和测试）。开启后档案室显示 8.0 里的三项开发者信息。
- 新界面文字全部进 `i18n/strings.csv`（中英两列都填）。

### 8.8 测试

- **一致性**：对每个内置案件，运行时从 `case.json` 搭出的 `CaseData` 和地图，与导入生成的 `case.tres` / `map.tscn` 比较：角色、关键帧、台词时间和文本、音效、问题、房间多边形、门、楼梯、家具（类型、位置、尺寸、阻挡）完全一致。
- **跳转一致性**：`test_seek_consistency.gd` 改成跑运行时搭出的案件，依然通过。
- **来源**：在 `user://` 临时目录生成夹具包（文件夹和 zip 各一个；音频从仓库里拷一个小 ogg 原文件，图片用代码生成的小 PNG），验证能列出、能读出纹理和音频、能完整进入案件。
- **安全和出错**：`..`、绝对路径、反斜杠被拒；JSON 坏掉、`format` 太新、ID 与内置重复的包进退件且不崩溃；缺海报只是 WARN。
- **地图构成**：有和没有 `wall_material` / `style` / `stair_style` 时节点属性正确；墙饰吸附到最近墙且朝内；挡门给 WARN；阻挡型墙饰阻挡监听者。
- **档案室**：分层、排序、筛选、搜索、退件层的逻辑单测（不依赖截图）。
- **作者工具**：`pack_case.py` 对一个内置案件打包成功，对坏包退出码为 1；`furnish.py` 读包内目录（可用 Python 的小测试或 `--dry-run` 输出比对）。

### 8.9 文档

- `docs/case-authoring.md`：新增「案件包」一节（8.1 的目录、字段、查找顺序、墙饰、`.play` 新语法、`pack_case.py`、退件原因表）；第 0 节流程总览改成以 `case.play` 为主，并补上美术和打包两步；1.1 节的海报 / 头像 / 幕布路径改成包内路径。
- `docs/packaging.md`：导出过滤的变化、导出后 `user://cases/` 的位置和用法。
- `docs/setup.md`：设置里的「案件目录」和「开发者模式」。
- `README.md`：一句话说明可以放入案件包，链接到 case-authoring。
- `AGENTS.md`：Case data 和 Architecture rules 里「运行时只读 case.tres」「PropCatalog 只在导入时读」「头像 / 海报路径」几条改成新事实；新增案件包和 `CaseSource` 的规则（所有案件资源都必须经过来源读取）。

### 8.10 提交顺序

每一步都要单独通过 0.2 的全部检查：

1. `feat(core): load cases as packs from res:// and user://`：8.2、8.3（含素材搬家、导出过滤）、一致性测试。
2. `feat(map): per-room walls, door and stair styles, wall-mounted props`：8.4。
3. `feat(tools): pack_case.py and pack-local furniture in furnish/compose`：8.5。
4. `feat(ui): reel-shelf archive with filters and developer mode`：8.6、8.7。
5. `docs: case packs`：8.9（各步相关文档也可以随代码一起改，这一步收尾）。

### 8.11 验收

1. 0.2 的全部检查通过；10 个内置案件连续导入两次零差异；8.8 的测试全部存在并通过。
2. 导出 Linux 版（`docs/packaging.md` 的命令），在导出版的 `user://cases/` 里放一个文件夹包、一个 zip 包、一个坏包，启动后：两个好包能进片盒架并能从头玩到提交答案；坏包在退件层且原因正确；内置 10 个案件照常可玩。
3. 1600×900 截图：片盒架（内置 + 两个外部系列 + 退件层）、开发者模式下的片盒架、外部包的详情卡、筛选「已结」后的片盒架、一个用了自定义墙面 / 门 / 墙饰的夹具地图、内置案件 case0、case3、case6、case8、case9 的游戏画面：与改前的基准截图对比，单通道差值大于 8 的像素不超过全屏的 0.1%，且只允许出现在监听者脚下的实时波纹处。基准截图和截图脚本在 `game/reports/stage8-baseline/`（不提交）：`godot --path game -s res://reports/stage8-baseline/shots.gd -- <输出目录>`，脚本会关闭开场动画和胶片颗粒。同一份代码连续截两次，差异也就在 0.06% 左右。脚本现在用 `main.start_case("res://cases/<id>/case.tres")` 进入案件；如果 `start_case` 改成接收 `CasePack`，同步改这个脚本，只改进入案件的方式，其他不动。
4. 编辑器插件打开内置案件的 `case.tres` 和 `map.tscn` 无报错，家具面板能看到包内家具；导出回 JSON 后无差异。

完成后在本节标题后标「已完成」和各提交号。

---

## 建议的执行顺序

1. 阶段 0.4 的已有修复 → 阶段 1 改名（开源前先做）
2. 阶段 2 地图可读性
3. 阶段 3 推理与反馈 → 阶段 4 内容补全
4. 阶段 5 引导、设置、外围界面
5. 阶段 6 美术
6. 阶段 7 统一调色
7. 阶段 8 案件包（按 8.10 分五次提交）

阶段 2、3、5 只涉及代码，可以分给不同的执行者并行；阶段 4 依赖阶段 3 的数据字段。每个阶段完成后在 `docs/optimization-plan.md` 对应条目后面标上「已完成」和提交号。
