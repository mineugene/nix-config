#!/bin/sh
set -eu
: "${commonHelpers:?}"
# shellcheck source=/dev/null
. "$commonHelpers"

mkdir -p "$TMPDIR/audio-bin"
cat > "$TMPDIR/audio-bin/wpctl" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    'set-mute @DEFAULT_AUDIO_SINK@ toggle' | 'set-mute @DEFAULT_AUDIO_SOURCE@ toggle' | 'set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+' | 'set-volume @DEFAULT_AUDIO_SINK@ 5%-' | 'set-volume -l 1 @DEFAULT_AUDIO_SOURCE@ 5%+' | 'set-volume @DEFAULT_AUDIO_SOURCE@ 5%-' | 'set-volume -l 1 @DEFAULT_AUDIO_SINK@ 55%' | 'set-volume -l 1 @DEFAULT_AUDIO_SOURCE@ 31.5%' | 'set-default 43') printf '%s\n' "$*" >> "$SHELL_AUDIO_LOG" ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/audio-bin/wpctl"
export SHELL_AUDIO_LOG="$TMPDIR/audio-actions"
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio toggle-sink
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio toggle-source
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio change-sink up
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio change-sink down
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio change-source up
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio change-source down
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio set-sink 55
SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio set-source 31.5
if SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio set-sink 101 >/dev/null 2>&1; then
    echo 'shell-audio accepted volume above its limit' >&2
    exit 1
fi
test "$(cat "$SHELL_AUDIO_LOG")" = 'set-mute @DEFAULT_AUDIO_SINK@ toggle
set-mute @DEFAULT_AUDIO_SOURCE@ toggle
set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+
set-volume @DEFAULT_AUDIO_SINK@ 5%-
set-volume -l 1 @DEFAULT_AUDIO_SOURCE@ 5%+
set-volume @DEFAULT_AUDIO_SOURCE@ 5%-
set-volume -l 1 @DEFAULT_AUDIO_SINK@ 55%
set-volume -l 1 @DEFAULT_AUDIO_SOURCE@ 31.5%'

SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio set-default 43
if SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio set-default invalid >/dev/null 2>&1; then
    echo 'shell-audio accepted a non-numeric PipeWire endpoint id' >&2
    exit 1
fi

cat > "$TMPDIR/audio-bin/pw-dump" <<'SH'
#!/bin/sh
cat <<'JSON'
[
  {"id":52,"type":"PipeWire:Interface:Device","info":{"params":{"EnumRoute":[
    {"available":"unknown","devices":[10]},
    {"available":"no","devices":[11,12]}
  ]}}},
  {"id":61,"type":"PipeWire:Interface:Node","info":{"props":{"node.name":"alsa_output.available","device.id":52,"card.profile.device":10}}},
  {"id":62,"type":"PipeWire:Interface:Node","info":{"props":{"node.name":"alsa_output.missing","device.id":52,"card.profile.device":11}}},
  {"id":63,"type":"PipeWire:Interface:Node","info":{"props":{"node.name":"alsa_output.other-card","device.id":99,"card.profile.device":11}}},
  {"type":"PipeWire:Interface:Node","info":{"props":{"node.name":"alsa_output.virtual"}}}
]
JSON
SH
chmod +x "$TMPDIR/audio-bin/pw-dump"
test "$(SHELL_AUDIO_PW_DUMP="$TMPDIR/audio-bin/pw-dump" shell-audio unavailable-devices)" = 'alsa_output.missing'

# The OpenXLR monitor commands moved downstream with the audio popup
# extension. The helper must reject them rather than quietly succeeding.
for removed in monitor-status set-monitor set-default-output cycle-monitor; do
    if SHELL_AUDIO_WPCTL="$TMPDIR/audio-bin/wpctl" shell-audio "$removed" >/dev/null 2>&1; then
        printf 'shell-audio accepted removed command: %s\n' "$removed" >&2
        exit 1
    fi
done
