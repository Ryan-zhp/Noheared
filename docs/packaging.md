# 打包发布

游戏用 Godot 自带的导出功能打包成单个可执行文件（资源包内嵌）。导出配置在 `game/export_presets.cfg`，目前有 Linux 和 Windows 两个预设。环境准备见 [setup.md](setup.md)。

本地用 4.7.2 导出模板打过 Linux 发行版，产物与下面的路径、单文件内嵌资源包一致。CI 的 export 任务同样会打 Linux 和 Windows。

## 1. 安装导出模板（一次性）

导出模板必须与编辑器版本完全一致（4.7.2.stable），约 1 GB。

**编辑器里装**：`godot -e --path game` → 编辑器 → 管理导出模板 → 下载并安装。

**命令行装**：

```bash
cd /tmp
wget https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
unzip Godot_v4.7.2-stable_export_templates.tpz        # 解出 templates/ 目录
mkdir -p ~/.local/share/godot/export_templates/4.7.2.stable
mv templates/* ~/.local/share/godot/export_templates/4.7.2.stable/
```

装好后 `~/.local/share/godot/export_templates/4.7.2.stable/` 下应有 `linux_release.x86_64`、`windows_release_x86_64.exe` 等文件。

## 2. 导出前检查

```bash
godot --headless --path game --import                                    # 资源导入
godot --headless --path game --script res://addons/case_editor/import_cli.gd   # 所有案件 case.json → case.tres / map.tscn，看校验提示
cd game && godot --headless -s -d res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://tests
```

确认没有 `ERROR` 校验提示、测试全部通过。游戏从包内 JSON 构建案件；编辑器产物用于校验等价性，连续导入两次应逐字节相同。

## 3. 导出

```bash
cd game
mkdir -p export/linux export/windows
godot --headless --export-release Linux        # → export/linux/earwitness.x86_64
godot --headless --export-release Windows      # → export/windows/earwitness.exe
```

- 预设名区分大小写，就是 `export_presets.cfg` 里的 `name`。
- 输出目录必须事先存在。
- 也可以指定输出路径：`godot --headless --export-release Linux /tmp/earwitness.x86_64`。
- 调试版（带控制台输出、可连远程调试）：把 `--export-release` 换成 `--export-debug`。Windows 调试版会额外生成 `earwitness.console.exe`，双击它能看到日志。
- Windows 预设已开启 `application/modify_resources` 以嵌入《耳证》图标；导出后应检查 EXE 的图标资源，见第 6 节。

导出后先在本机跑一下：

```bash
./export/linux/earwitness.x86_64
```

检查主界面 → 档案室列出全部案件且海报正常、取出档案能展开卷宗、进游戏能听到声音、给角色指认身份后棋子换成头像、存档能写入（Linux 在 `~/.local/share/godot/app_userdata/耳证/saves/`，Windows 在 `%APPDATA%\Godot\app_userdata\耳证\saves\`）。

## 4. 打包了什么

预设的 `export_filter="all_resources"` 打包全部资源，`include_filter="*.json"` 额外保留原始 `case.json`、共用及包内的家具目录；再按 `exclude_filter` 排除：

| 排除 | 原因 |
| --- | --- |
| `tests/*`、`reports/*` | 测试和测试报告 |
| `addons/gdUnit4/*` | 测试框架 |
| `addons/case_editor/*` | 编辑器插件（导入 CLI、时间轴、家具面板） |
| `cases/*/case.tres`、`cases/*/map.tscn`、`cases/*/case.play` | 编辑器产物与编译前的剧本，不是运行时输入 |

`embed_pck=true` 把资源包嵌进可执行文件，所以每个平台只有一个文件。语音是 OGG，按原样打包，整包大小主要由 `cases/*/audio` 决定；`cases/*/art/`（海报、幕布、头像）和共用 `art/`（家具、地板）也随包。美术原图 `tools/art_sources/` 在 `game/` 外面，不会打包。

新增运行时不需要的文件（比如资料、草图）时，放到 `game/` 外面，或加进 `exclude_filter`。

> 运行时用到的脚本不能依赖 `addons/case_editor/` 里的东西，否则导出版会报错。`CaseJson`、`CaseValidator` 等在 `core/` 里，不受影响。

## 5. 发布

```bash
cd game/export
tar czf earwitness-linux-x86_64.tar.gz -C linux earwitness.x86_64
(cd windows && zip -r ../earwitness-windows-x86_64.zip .)
```

Linux 用户解压后可能需要 `chmod +x earwitness.x86_64`。`game/export/` 已在 `.gitignore` 里，不要提交构建产物。

### CI

`.github/workflows/ci.yml` 在 push 到 `main` 和每个 PR 上运行：lint → 导入 + 测试 → 用 `barichello/godot-ci:4.7.2` 容器（自带导出模板）按矩阵导出 Linux、Windows。产物在该次运行页面的 Artifacts 里（`earwitness-Linux`、`earwitness-Windows`），下载即可发布。

升级 Godot 版本时要同时改：`ci.yml` 里的 `GODOT_VERSION` 和两处容器标签、本地编辑器与导出模板、[setup.md](setup.md) 和 AGENTS.md 里的版本号。

## 6. 定制

- **游戏名**：`project.godot` 的 `config/name`（同时决定存档目录名）；Windows 预设的 `application/product_name`。当前版本已内置从 `疑案追声` 到 `耳证` 的一次性存档迁移；以后再改名需要另加迁移。
- **版本号**：标题页直接显示 `project.godot` 的 `config/version`（当前 `1.0.0`），发版时改这一处。若还需写入 Windows 文件属性，在 Windows 预设中配置 `application/file_version`、`application/product_version`。
- **图标**：窗口使用 `game/art/identity/earwitness.png`，Windows 预设使用多尺寸 `earwitness.ico`。Android 使用 `launcher.png`（192 像素）及 `front.png`、`back.png`、`mono.png`（432 像素的自适应图层和单色图标）。在仓库根目录运行 `python3 tools/app_icon.py`（系统 Python，Pillow 12）可重绘整套图标，随后执行 `godot --headless --path game --import`。项目不展示引擎默认启动图。
- **新平台（如 macOS）**：编辑器 → 项目 → 导出 → 添加预设，排除过滤器照抄上面那一行，保存后会写进 `export_presets.cfg`；再把预设名加进 `ci.yml` 的 `matrix.preset`，并在第 3 节补上命令。macOS 版要在苹果设备上签名公证，否则用户需要手动放行。

## 外部案件与发行版

不必重新导出游戏：把文件夹包或 zip 放入 `user://cases/`，下次启动或手动重新扫描即可。Linux 默认 `~/.local/share/godot/app_userdata/耳证/cases/`（遵循 `XDG_DATA_HOME`），Windows 默认 `%APPDATA%\Godot\app_userdata\耳证\cases\`；可从设置直接打开。替换同 ID 包会沿用该 ID 的存档；不要用新故事覆盖已有 ID。导出验收要同时放入文件夹包、zip 包和坏包，验证两种来源能进调查、提交答案，坏包只进退件层。

## Android（仅外部案件）

`Android` 预设导出横屏 APK，排除整个 `cases/`，运行时也不扫描 `res://cases`。安装后可在「档案室 → 选择目录」授权一个案件目录（系统文档树，只持久保留读取权限），选择目录后扫描，结果写入应用私有的 `user://shelf-v1.dat`（只含展示信息和海报，不含录音或可执行资源）。启动标题页、返回档案室不会触发全库扫描；重启后有有效索引时直接复用。外部文件变更后请手动重新扫描。开案时只重新校验所选案件，切换到放映加载页，后台读取 ZIP 录音，授权目录的 ZIP 只尝试临时快照，不永久安装副本。也可点「导入案件 ZIP」，从系统文件选择器选择单个案件。导入会校验再复制进应用私有存储；同 ID 不覆盖。卸载会清空私有数据，请保留原 ZIP。

配置好 Godot 4.7.2 的 Android 导出模板、Android SDK 和 JDK 17（编辑器设置 → 导出 → Android）。将发行签名通过 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER`、`GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` 注入环境，不提交密钥或密码。更新安装必须使用相同签名，并递增预设的 `version/code`。

```bash
mkdir -p game/export/android
godot --headless --path game --import
godot --headless --path game --export-release Android
adb install -r game/export/android/earwitness.apk
```
