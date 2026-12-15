class_name CaseScanProgress
extends Window
## 主线程分步校验，避免工作线程接触地图节点、资源和 Android 文档树。

var count := Label.new()
var bar := ProgressBar.new()
var filename := Label.new()


func start() -> void:
	var body := DialogChrome.setup(self, tr("REEL_SCAN_TITLE"))
	count.text = tr("REEL_SCAN_FIND")
	body.add_child(count)
	bar.custom_minimum_size.y = 16
	bar.show_percentage = false
	bar.indeterminate = true
	bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.BG, UiTheme.LINE, 0))
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.ACCENT, UiTheme.ACCENT, 0))
	body.add_child(bar)
	filename.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	filename.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	body.add_child(filename)
	popup_centered(Vector2i(550, 190))
	# 即使由文件选择器在帧尾回调，也要先显示查找状态再访问目录。
	await get_tree().process_frame
	await get_tree().process_frame


func scan() -> Array[CasePack]:
	var job := CaseLibrary.begin_scan(CaseLibrary.USER_ROOT, AppSettings.current.case_directory())
	var total := job.entries.size()
	bar.indeterminate = false
	bar.max_value = maxi(1, total)
	for entry in job.entries:
		var done := job.packs.size()
		count.text = tr("REEL_SCAN_COUNT") % [done, total]
		bar.value = done
		filename.text = entry.path.get_file()
		await get_tree().process_frame
		job.step()
	bar.value = bar.max_value
	count.text = tr("REEL_SCAN_COUNT") % [total, total]
	filename.text = tr("REEL_SCAN_SHELF")
	await get_tree().process_frame
	return job.packs
