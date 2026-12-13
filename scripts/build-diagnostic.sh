#!/bin/sh
set -eu
SDK_ROOT=${CONNECTIQ_SDK:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}
KEY_PATH=${CONNECTIQ_KEY:-}
if [ -z "$KEY_PATH" ] || [ ! -f "$KEY_PATH" ]; then
  echo 'Set CONNECTIQ_KEY to the external developer key path.' >&2
  exit 2
fi
mkdir -p build .private/test-artifacts
PROJECT_ROOT=$(pwd)
STAGE_DIR=$(mktemp -d "${TMPDIR:-/tmp}/batterylab-diagnostic.XXXXXXXX")
trap 'rm -rf "$STAGE_DIR"' EXIT HUP INT TERM
cp manifest.xml monkey.jungle "$STAGE_DIR/"
cp -R source resources "$STAGE_DIR/"
python3 - "$STAGE_DIR" <<'PY'
from pathlib import Path
import sys
source = Path(sys.argv[1]) / "source"

def before(file, anchor, code):
    path = source / (file + ".mc")
    content = path.read_text()
    if content.count(anchor) != 1:
        raise SystemExit("Checkpoint not unique in " + file + ": " + anchor)
    path.write_text(content.replace(anchor, code + "\n" + anchor, 1))

(source / "MemoryProbe.mc").write_text('''
import Toybox.System;

(:background, :glance)
module MemoryProbe {
    function log(label) {
        var stats=System.getSystemStats();
        System.println("P10 "+label+" ms="+System.getTimer()+" used="+stats.usedMemory+
            " free="+stats.freeMemory+" total="+stats.totalMemory);
    }
}
''')
before("BatteryLabApp", "        CoreEngine.observe(1);", '        MemoryProbe.log("FOREGROUND_START");')
before("BatteryLabApp", "        return [v,new MainInput(v)];", '        MemoryProbe.log("VIEW_READY");')
before("MainView", "        UiKit.clear(dc);", '        if (meta==null) { MemoryProbe.log("PAGE "+pageIndex+" "+screen); }')
before("MainView", "            model=lightModel(); overview(dc);", '            MemoryProbe.log("OVERVIEW_BEGIN");')
before("MainView", "            model=null;\n            history", '            if (graph==null) { MemoryProbe.log("GRAPH_BEGIN"); }')
before("MainView", "        var cache=SummaryStore.read(", '        MemoryProbe.log("SUMMARY_READ");')
before("MainView", "            if (!graph.done) { schedule(); return; }", '            if (graph.done) { MemoryProbe.log("GRAPH_DONE"); }')
before("HistoryReader", "            return null;", '            MemoryProbe.log("READ_REJECT free="+stats.freeMemory+" need="+READ_HEADROOM);')
before("HistoryReader", "        var data = HistoryStore.bytes(", '        MemoryProbe.log("CHUNK_BEGIN");')
before("HistoryReader", "        return data == null ? empty : data;", '        MemoryProbe.log("CHUNK_END bytes="+(data==null ? 0 : data.size()));')
before("AnalyticsEngine", "        var model=summarize(", '        MemoryProbe.log("ANALYTICS_SUMMARIZE");')
before("AnalyticsEngine", "        SummaryStore.writeModel(", '        MemoryProbe.log("ANALYTICS_DONE");')
before("BatteryService", "        try { CoreEngine.observe(2); } catch (e) { }", '        MemoryProbe.log("BG_BEGIN");')
before("BatteryService", "        Background.exit(null);\n    }\n    function onActivityCompleted", '        MemoryProbe.log("BG_END");')
before("HistoryStore", "        Storage.setValue(key(i), data);", '        MemoryProbe.log("BG_WRITE bytes="+data.size());')
before("BatteryGlance", "        var width=dc.getWidth();", '        MemoryProbe.log("GLANCE_BEGIN");')
before("BatteryGlance", "            cache=SummaryStore.read(", '            MemoryProbe.log("GLANCE_SUMMARY");')
PY
cd "$STAGE_DIR"
LOG="$PROJECT_ROOT/.private/test-artifacts/diagnostic-build.log"
if ! "$SDK_ROOT/bin/monkeyc" -f monkey.jungle -d instinct2 -y "$KEY_PATH" -o BatteryLab-diagnostic.prg -r -l 0 -w --build-stats 0 > "$LOG" 2>&1; then
  cat "$LOG"
  exit 1
fi
cat "$LOG"
mv BatteryLab-diagnostic.prg BatteryLab-diagnostic.prg.debug.xml "$PROJECT_ROOT/build/"
