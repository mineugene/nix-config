import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// The default nodes follow Audio.setDefault through PipeWire: each phase waits
// for the effective default to settle on the node the previous phase selected.
ShellRoot {
    id: test

    property int phase: 0
    property bool finished: false

    function node(name) {
        return Pipewire.nodes.values.find(item => item.name === name) || null;
    }

    function selected(suffix) {
        return Audio.sink && Audio.sink.name === "test_sink_" + suffix && Audio.source && Audio.source.name === "test_source_" + suffix;
    }

    function select(suffix) {
        Audio.setDefault(node("test_sink_" + suffix), true);
        Audio.setDefault(node("test_source_" + suffix), false);
    }

    function advancePhase0() {
        if (!Pipewire.ready || !Audio.available || !Audio.sourceAvailable || !node("test_sink_a") || !node("test_source_a") || !node("test_sink_b") || !node("test_source_b")) return;
        test.select("a");
        test.phase++;
    }

    function advancePhase1() {
        if (!test.selected("a")) return;
        test.select("b");
        test.phase++;
    }

    function advancePhase2() {
        if (!test.selected("b")) return;
        test.select("a");
        test.phase++;
    }

    function finishPhase3() {
        if (!test.selected("a")) return;
        test.finished = true;
        console.log("native audio defaults ok");
        Qt.quit();
    }

    function advance() {
        if (test.phase === 0) return test.advancePhase0();
        if (test.phase === 1) return test.advancePhase1();
        if (test.phase === 2) return test.advancePhase2();
        if (test.phase === 3) return test.finishPhase3();
    }

    Timer {
        interval: 10
        repeat: true
        running: !test.finished
        onTriggered: test.advance()
    }

    function timedOut() {
        test.finished = true;
        console.error("native audio defaults FAIL: selection did not take effect in phase " + test.phase);
        Qt.quit();
    }

    Timer {
        interval: 60000
        running: !test.finished
        onTriggered: test.timedOut()
    }
}
