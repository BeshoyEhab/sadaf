import QtQuick
import Quickshell
import Caelestia.Config
import qs.services

Scope {
    Component.onCompleted: {
        // Force certain singletons to load on shell init instead of lazily

        IdleInhibitor;
        GameMode;
        PowerSaver;
        CaptivePortal;
        NightLight;
        FocusTimer;
        Updates; // reports an update that made the shell reload
        Notifs;
        DndMute;
        HiddenWindows; // has to see every size a window had
        Players;
        Brightness;
        Weather.reload();

        if (GlobalConfig.utilities.vpn.enabled)
            VPN;
    }
}
