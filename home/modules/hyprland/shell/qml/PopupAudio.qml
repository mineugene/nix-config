import QtQuick
import QtQuick.Layouts

// One audio dashboard: `sinks` picks the output or the input panel. The mixer
// extension serves output, so the input panel never carries it.
DesktopPopup {
    id: popup

    required property bool sinks

    name: popup.sinks ? "audioOutput" : "audioInput"
    widthKey: "audio"

    PopupTitle {
        text: popup.sinks ? "Audio output" : "Audio input"
    }

    AudioSection {
        title: popup.sinks ? "Output" : "Input"
        sinks: popup.sinks
        node: popup.sinks ? Audio.sink : Audio.source
        available: popup.sinks ? Audio.available : Audio.sourceAvailable
        volume: popup.sinks ? Audio.sinkVolume : Audio.sourceVolume
        label: popup.sinks ? Audio.sinkLabel : Audio.sourceLabel
        devices: popup.sinks ? Audio.outputs : Audio.inputs
        glyph: popup.sinks ? Audio.outputGlyph(Audio.sinkVolume, Audio.sinkMuted, Audio.available) : Audio.sourceMuted ? "\u{F131}" : "\u{F130}"
    }

    // A downstream extension (a non-PipeWire mixer) fills the Mixer section. An
    // unset extension hides the section, so the popup is unchanged without one.
    PopupSection {
        title: "Mixer"
        visible: popup.sinks && Tokens.audioExtension

        Loader {
            Layout.fillWidth: true
            active: popup.sinks && Tokens.audioExtension
            source: Tokens.audioExtension ? "AudioExtension.qml" : ""
        }
    }
}
