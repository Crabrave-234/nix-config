hl.monitor({
	output = "eDP-1",
	mode = "1920x1080@144",
	position = "0x0",
	scale = "1",
	vrr = 0,
	icc = "/home/kaushik/.config/hypr/Victus_01.icm",
})

local terminal = "~/.config/kitty/spawn_kitty.sh"
local fileManager = "~/.config/kitty/spawn_kitty.sh yazi"
local corner_shader = os.getenv("HOME") .. "/.config/hypr/shaders/corners.frag"

hl.on("hyprland.start", function()
	hl.exec_cmd("wl-paste --type text --watch cliphist store &")
	hl.exec_cmd("wl-paste --type image --watch cliphist store &")
	hl.exec_cmd("awww-daemon & hypridle & jamesdsp -t")
	hl.exec_cmd(
		"MALLOC_CONF='narenas:2,background_thread:true,dirty_decay_ms:250,muzzy_decay_ms:250' QSG_RHI_BACKEND=vulkan QML_IMPORT_PATH='/home/kaushik/.config/quickshell:/run/current-system/sw/lib/qt-6/qml' quickshell -n -d"
	)
	hl.exec_cmd("~/.config/kitty/spawn_kitty.sh btop", { workspace = "special:magic silent" })
	hl.exec_cmd("chromium", { workspace = 1 })
end)

hl.env("HYPRCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
	scale = 0.5,
})

hl.config({
	cursor = { no_hardware_cursors = true },
	xwayland = { enabled = false },
	animations = { enabled = true },
	dwindle = { preserve_split = true },

	misc = {
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
	},

	general = {
		gaps_in = 2,
		gaps_out = 4,
		layout = "dwindle",
		border_size = 0,
	},

	input = {
		repeat_rate = 35,
		repeat_delay = 250,
		touchpad = {
			natural_scroll = true,
			scroll_factor = 0.35,
			disable_while_typing = false,
		},
	},

	decoration = {
		screen_shader = corner_shader,
		rounding = 12,
		rounding_power = 2,
		shadow = {
			enabled = false,
			range = 7,
			render_power = 4,
			color = "#030303cf",
		},
		blur = {
			enabled = true,
			size = 10,
			new_optimizations = true,
			brightness = 0.8,
			contrast = 1.2,
			noise = 0.05,
			passes = 3,
			xray = true,
		},
	},
})

hl.curve("smoothIn", { type = "bezier", points = { { 0.25, 1.0 }, { 0.5, 1.02 } } })
hl.curve("overshot", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })

hl.animation({ leaf = "windows", enabled = true, speed = 3.5, bezier = "smoothIn", style = "popin 50%" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.5, bezier = "smoothIn", style = "popin 50%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5.5, bezier = "smoothIn", style = "popin 50%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.5, bezier = "overshot", style = "popin 50%" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.5, bezier = "smoothIn" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4.0, bezier = "overshot" })
hl.animation({
	leaf = "specialWorkspace",
	enabled = true,
	speed = 5.0,
	bezier = "smoothIn",
	style = "slidefadevert -100%",
})

local mainMod = "SUPER"

hl.bind(mainMod .. " + R", hl.dsp.global("quickshell:launcher"))
hl.bind(mainMod .. " + A", hl.dsp.global("quickshell:notifcenter"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("quickshell ipc call shell nextWallpaper"))
hl.bind(mainMod .. " + ALT + A", hl.dsp.exec_cmd("quickshell ipc call shell cycleAudioSink"))
hl.bind(mainMod .. " + ALT + V", hl.dsp.exec_cmd("quickshell ipc call shell cycleMediaSource"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("quickshell ipc call shell lock"))

hl.bind(mainMod .. " + print", hl.dsp.exec_cmd("hyprshot -m output -m active -o ~/Pictures/Screenshots"))
hl.bind(mainMod .. " + ALT + print", hl.dsp.exec_cmd("hyprshot -m region"))

hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("chromium"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd(terminal .. " nvim"))

for i = 1, 10 do
	local key = i % 10
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())

hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))

hl.bind(mainMod .. " + CTRL + left", hl.dsp.focus({ workspace = "r-1" }))
hl.bind(mainMod .. " + CTRL + right", hl.dsp.focus({ workspace = "r+1" }))

hl.bind(mainMod .. " + SHIFT + up", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))

hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + SHIFT + mouse:272", hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -q set 2%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -q set 2%-"), { locked = true, repeating = true })

hl.bind("XF86AudioNext", hl.dsp.exec_cmd("quickshell ipc call shell mediaNext || playerctl next"), { locked = true })
hl.bind(
	"XF86AudioPause",
	hl.dsp.exec_cmd("quickshell ipc call shell mediaPlayPause || playerctl play-pause"),
	{ locked = true }
)
hl.bind(
	"XF86AudioPlay",
	hl.dsp.exec_cmd("quickshell ipc call shell mediaPlayPause || playerctl play-pause"),
	{ locked = true }
)
hl.bind(
	"XF86AudioPrev",
	hl.dsp.exec_cmd("quickshell ipc call shell mediaPrevious || playerctl previous"),
	{ locked = true }
)

hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 2%+"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"),
	{ locked = true, repeating = true }
)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

hl.layer_rule({
	name = "quickshell-noanim",
	match = { namespace = "quickshell.*" },
	no_anim = true,
})

local function update_corners(win)
	local is_fs = win and (win.fullscreen == true or (type(win.fullscreen) == "number" and win.fullscreen > 0))
	hl.config({
		["decoration.screen_shader"] = is_fs and "" or corner_shader,
	})
end

hl.on("window.fullscreen", function(win)
	update_corners(win)
end)

hl.on("window.active", function(win)
	update_corners(win)
end)
