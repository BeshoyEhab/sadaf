.pragma library

// Tab moves between buttons only inside an item with `property bool keyboardNav: true`
// (the settings and other real windows). On the drawer surface it would take the
// focus from the launcher's search field or the lock screen's password.
function contains(item) {
    for (let p = item; p; p = p.parent)
        if (p.keyboardNav === true)
            return true;
    return false;
}

function isInside(item, ancestor) {
    for (let p = item; p; p = p.parent)
        if (p === ancestor)
            return true;
    return false;
}

// Rows that a click does not focus say so with `keyboardOnly: true`
function onlyByKeyboard(item) {
    return item.keyboardOnly === true;
}
