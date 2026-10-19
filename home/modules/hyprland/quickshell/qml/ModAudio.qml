import QtQuick

// One audio meter: `sinks` picks the output or the input cell. Either opens the
// dashboard on a left click and its own device list on a right click.
AudioRing {
    id: root

    required property bool sinks

    visible: sinks || Audio.sourceAvailable
    popup: sinks ? "audioOutput" : "audioInput"
    menuName: sinks ? "audio-output" : "audio-input"
    volume: sinks ? Audio.sinkVolume : Audio.sourceVolume
    icon: sinks ? Audio.outputGlyph(Audio.sinkVolume, Audio.sinkMuted, Audio.available) : Audio.sourceMuted ? "\u{F131}" : "\u{F130}"
    tooltip: {
        if (!sinks)
            return Audio.sourceMuted ? "Microphone muted · middle-click to unmute" : "Microphone " + Audio.sourceVolume + "%" + (Audio.sourceClient ? " · in use by " + Audio.sourceClient : "") + " · middle-click to mute";
        if (!Audio.available)
            return "Audio status unavailable";
        return Audio.sinkMuted ? "Output muted · middle-click to unmute" : "Output " + Audio.sinkVolume + "% · " + Audio.sinkLabel + " · middle-click to mute";
    }
    onToggleMute: Audio.toggleMute(sinks ? Audio.sink : Audio.source)
    onChange: delta => Audio.step(sinks ? Audio.sink : Audio.source, delta)
}
