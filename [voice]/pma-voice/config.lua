local nativeAudio = GetConvar('voice_useNativeAudio', 'false') == 'true'
local defaults = nativeAudio and { 150, 300, 600 } or { 300, 700, 1500 }

Cfg = {
	voiceModes = {
		{ GetConvarInt('voice_whisperDistance', defaults[1]) / 100, 'Whisper' },
		{ GetConvarInt('voice_normalDistance', defaults[2]) / 100, 'Normal' },
		{ GetConvarInt('voice_shoutingDistance', defaults[3]) / 100, 'Shouting' },
	},
}
