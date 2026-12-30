import QtQuick
import Quickshell.Io
import qs.services

// A copied picture. It is only written to a file while the list shows it.
Image {
    id: root

    required property string entry

    asynchronous: true
    cache: false
    fillMode: Image.PreserveAspectFit
    horizontalAlignment: Image.AlignLeft
    sourceSize.height: 320

    onEntryChanged: {
        source = "";
        fetch.running = false;
        fetch.running = true;
    }

    Process {
        id: fetch

        running: true
        command: [Clipboard.script, "picture", root.entry]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path)
                    root.source = `file://${path}`;
            }
        }
    }
}
