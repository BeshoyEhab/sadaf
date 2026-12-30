pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// The welcome window opens by itself once, on the first start, until it is closed.
Singleton {
    id: root

    property bool opened: false

    signal settingsRequested(place: string)
    signal windowClosed

    function open(): void {
        opened = true;
    }

    function close(): void {
        opened = false;
    }

    onOpenedChanged: {
        if (opened)
            return;
        seen.setText("yes\n");
        windowClosed();
    }

    // "yes" once it was closed, "no" while the first start is not over
    FileView {
        id: seen

        path: `${Paths.state}/welcome`
        blockLoading: true
        printErrors: false
    }

    // Who used the shell before this window existed has this list from an earlier start
    FileView {
        id: before

        path: `${Paths.state}/launcher-preview.json`
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        const answer = seen.text().trim();
        if (answer === "yes")
            return;
        if (!answer && before.text()) {
            seen.setText("yes\n");
            return;
        }
        seen.setText("no\n");
        opened = true;
    }
}
