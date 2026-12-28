.pragma library

// Workspace identity. Keep this file free of QML types so it can be
// unit-tested with node (tests/workspace_keys_test.js).
//
// Hyprland 0.57 dropped the numeric id of special workspaces, so they all
// share id 0 here. A workspace key is the numeric id for normal workspaces
// and the full name ("special:music") for special ones.

function isSpecial(ws) {
    return typeof ws?.name === "string" && ws.name.startsWith("special:");
}

function keyOf(ws) {
    return isSpecial(ws) ? ws.name : ws?.id;
}

function findByKey(workspaces, key) {
    if (key === undefined || key === null)
        return null;
    return (workspaces ?? []).find(w => keyOf(w) === key) ?? null;
}

// Name of the special workspace open on a monitor, from its IPC object.
function specialNameOf(monitorIpc) {
    return monitorIpc?.specialWorkspace?.name ?? "";
}
