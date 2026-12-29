local programs = require("generated.programs")

local screenshot_command = programs.grim
	.. ' -g "$('
	.. programs.slurp
	.. ')" - | '
	.. programs.wl_copy
	.. " --type image/png"

local function popup_open()
	for _, layer in ipairs(hl.get_layers()) do
		if layer.mapped and layer.namespace == "shell-popup-backdrop" then
			return true
		end
	end
	return false
end

hl.bind("SUPER + RETURN", hl.dsp.exec_cmd(programs.terminal))
hl.bind("SUPER + B", hl.dsp.exec_cmd(programs.browser))
hl.bind("SUPER + D", hl.dsp.exec_cmd(programs.ui_launcher))
hl.bind("SUPER + T", hl.dsp.exec_cmd(programs.shell_menu .. " processes"))
hl.bind("SUPER + L", hl.dsp.exec_cmd(programs.lock))
hl.bind("SUPER + Q", function()
	if popup_open() then
		hl.dispatch(hl.dsp.exec_cmd(programs.quickshell .. " ipc --path " .. programs.shell_bar .. " call popup close"))
	else
		hl.dispatch(hl.dsp.window.close())
	end
end)
hl.bind("SUPER + Tab", function()
	local last = hl.get_last_window()
	if last then
		hl.dispatch(hl.dsp.focus({ window = last }))
	end
end)
hl.bind("SUPER + F", hl.dsp.window.fullscreen())
hl.bind("SUPER + SPACE", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + M", hl.dsp.exec_cmd(programs.ui_power))
hl.bind("SUPER + V", hl.dsp.exec_cmd(programs.ui_clipboard))
hl.bind(
	"SUPER + slash",
	hl.dsp.exec_cmd(programs.quickshell .. " ipc --path " .. programs.shell_bar .. " call popup toggle keybindings")
)
hl.bind("Print", hl.dsp.exec_cmd(screenshot_command))

hl.bind("SUPER + left", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + down", hl.dsp.focus({ direction = "down" }))
hl.bind("SUPER + up", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + right", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + SHIFT + left", hl.dsp.window.move({ direction = "left" }))
hl.bind("SUPER + SHIFT + down", hl.dsp.window.move({ direction = "down" }))
hl.bind("SUPER + SHIFT + up", hl.dsp.window.move({ direction = "up" }))
hl.bind("SUPER + SHIFT + right", hl.dsp.window.move({ direction = "right" }))

-- Focusing a workspace Hyprland does not hold would create it, so the digit
-- binds only reach workspaces that already exist; moving a window there still
-- creates one. Numbered workspaces stop at nine.
for id = 1, 9 do
	local workspace = id
	hl.bind("SUPER + " .. workspace, function()
		if hl.get_workspace(workspace) then
			hl.dispatch(hl.dsp.focus({ workspace = workspace }))
		end
	end)
	hl.bind("SUPER + SHIFT + " .. workspace, hl.dsp.window.move({ workspace = workspace }))
end

hl.bind("SUPER + W", hl.dsp.exec_cmd(programs.shell_workspace .. " next"))
hl.bind("SUPER + SHIFT + W", hl.dsp.exec_cmd(programs.shell_workspace .. " close"))

local volume_up = programs.shell_audio and (programs.shell_audio .. " change-sink up")
	or (programs.wpctl .. " set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+")
local volume_down = programs.shell_audio and (programs.shell_audio .. " change-sink down")
	or (programs.wpctl .. " set-volume @DEFAULT_AUDIO_SINK@ 5%-")
local toggle_sink = programs.shell_audio and (programs.shell_audio .. " toggle-sink")
	or (programs.wpctl .. " set-mute @DEFAULT_AUDIO_SINK@ toggle")
local toggle_source = programs.shell_audio and (programs.shell_audio .. " toggle-source")
	or (programs.wpctl .. " set-mute @DEFAULT_AUDIO_SOURCE@ toggle")

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(volume_up), {
	locked = true,
	repeating = true,
})
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(volume_down), {
	locked = true,
	repeating = true,
})
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(toggle_sink), {
	locked = true,
})
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd(toggle_source), {
	locked = true,
})

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- The bar collapses its optional modules while idle; reaching for the mod key
-- brings them back. Only a press is bound: a release bind fires only when Super
-- was not part of a combo, so it could never pair with the press.
hl.bind("Super_L", hl.dsp.exec_cmd(programs.quickshell .. " ipc --path " .. programs.shell_bar .. " call bar reveal"))
