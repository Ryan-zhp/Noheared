class_name WorkbenchSound
extends AudioStreamPlayer
## A short damped spring and impact; no external recording and no timeline state.


func prepare(stamp := false) -> void:
	bus = AudioBuses.SFX
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	var count := 3100 if stamp else 1200
	samples.resize(count * 2)
	for i in count:
		var t := float(i) / wave.mix_rate
		var ring := sin(t * TAU * (104 if stamp else 780)) + 0.35 * sin(t * TAU * 1740)
		var impact := sin(t * TAU * 3040) * exp(-350 * t)
		var sample := ring * exp(-t * (43 if stamp else 130)) + impact * 0.5
		samples.encode_s16(i * 2, int(sample * 8500))
	wave.data = samples
	stream = wave


func strike() -> void:
	if AppSettings.current.volume("sfx") > 0:
		volume_db = AppSettings.current.gain("sfx")
		play()
