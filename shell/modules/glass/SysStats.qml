pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property real cpu: 0
    property real mem: 0
    property var last: null

    FileView { id: stat; path: "/proc/stat" }
    FileView { id: meminfo; path: "/proc/meminfo" }

    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            stat.reload(); meminfo.reload();
            const f = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + (f[4] || 0), total = f.reduce((a, b) => a + b, 0);
            if (root.last) {
                const dt = total - root.last.total, di = idle - root.last.idle;
                if (dt > 0) root.cpu = 1 - di / dt;
            }
            root.last = { total, idle };
            const m = meminfo.text();
            const tot = Number((m.match(/MemTotal:\s+(\d+)/) || [0, 1])[1]);
            const av = Number((m.match(/MemAvailable:\s+(\d+)/) || [0, 0])[1]);
            root.mem = 1 - av / tot;
        }
    }
}
