pragma Singleton

import QtQuick
import Quickshell

Singleton {
    property var _regexCache: ({})

    function testRegexList(filterList: list<string>, target: string): bool {
        const regexChecker = /^\^.*\$$/;
        for (const filter of filterList) {
            if (regexChecker.test(filter)) {
                let re = _regexCache[filter];
                if (!re) {
                    re = new RegExp(filter);
                    _regexCache[filter] = re;
                }
                if (re.test(target))
                    return true;
            } else {
                if (filter === target)
                    return true;
            }
        }
        return false;
    }

    // Returns Qt.RightToLeft for Arabic/Hebrew text, Qt.LeftToRight otherwise
    function textDirection(text: string): var {
        if (!text || text.length === 0)
            return Qt.LeftToRight;
        // The first letter decides; digits, spaces and punctuation have no direction
        const letter = text.match(/[A-Za-z\u00C0-\u024F\u0370-\u08FF\u3040-\u9FFF\uAC00-\uD7AF\uFB1D-\uFDFF\uFE70-\uFEFF]/);
        if (letter && /[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]/.test(letter[0]) && !/[\u0660-\u0669]/.test(letter[0]))
            return Qt.RightToLeft;
        return Qt.LeftToRight;
    }

    // Wraps text with Unicode directional override for proper RTL/LTR rendering
    function directionalText(text: string): string {
        if (!text || text.length === 0)
            return text;
        const dir = textDirection(text);
        if (dir === Qt.RightToLeft)
            return "\u202B" + text + "\u202C";
        return text;
    }

    // Formats a 0..1 ratio as a rounded percent string, e.g. 0.428 -> "43%"
    function percent(v: real): string {
        return Math.round(v * 100) + "%";
    }

    // Upstream-compat alias: upstream percentOne(ratio) == our percent(ratio).
    // (Upstream percent(int) takes 0-100; ours takes 0..1 — do not unify.)
    function percentOne(value: real): string {
        return percent(value);
    }

    // Formats seconds as h:mm:ss (m:ss under an hour); negative -> "-1:-1"
    function clockDuration(s: int): string {
        if (s < 0)
            return "-1:-1";

        const hours = Math.floor(s / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const secs = Math.floor(s % 60).toString().padStart(2, "0");

        if (hours > 0)
            return `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
        return `${mins}:${secs}`;
    }
}
