import QtQuick
import Quickshell.Io
import qs.services

// Reads all of an entry; the list only has its beginning
Item {
    id: root

    required property string entry

    signal ready(content: string)

    Process {
        running: true
        command: [Clipboard.script, "text", root.entry]
        stdout: StdioCollector {
            onStreamFinished: root.ready(text)
        }
    }
}
