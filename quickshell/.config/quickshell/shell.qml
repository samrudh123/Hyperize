// Quickshell entry point — the whole desktop shell: top bar and bottom bar
// (on every screen) and sidebar dock. Replaces waybar (both instances) and
// nwg-dock-hyprland.
//
//   start:    exec-once in hyprland.conf (~/.local/bin/qs)
//   restart:  ~/.config/hypr/reload.sh bar
//   IPC:      qs ipc show            (dock / bottombar: toggle, open, close;
//                                     osd: opacity — from opacity.sh;
//                                     wspicker: toggle — SUPER+Tab;
//                                     wallpicker: toggle desktop|lock — SUPER+W;
//                                     themepicker: toggle — SUPER+SHIFT+T;
//                                     clipboard: toggle — the clipboard pill;
//                                     display: toggle, menu, set mirror|extend|DIR;
//                                     panels: toggle audio|network|notifications [arg];
//                                     settings: toggle|open [TAB], close)
//   logs:     qs log
//
// Saving any file here hot-reloads the shell.
import Quickshell

ShellRoot {
    // the winter theme's snow (SeasonState.qml) — only while it's on, so a
    // normal theme has no extra surfaces at all
    Variants {
        model: SeasonState.winter ? Quickshell.screens : []
        WinterOverlay {}
    }
    Variants {
        model: SeasonState.winter ? Quickshell.screens : []
        WinterCover {}
    }
    // New Year 2027 (NewYearState.qml): Dec 31 23:59:50 → the end of Jan 1
    Variants {
        model: NewYearState.present ? Quickshell.screens : []
        NewYearOverlay {}
    }
    Variants {
        model: NewYearState.present ? Quickshell.screens : []
        NewYearShow {}
    }
    // both bars on every screen (BarState.qml: what they share)
    Variants {
        model: Quickshell.screens
        TopBar {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        BottomBar {
            required property var modelData
            screen: modelData
        }
    }
    Dock {}
    OpacityOsd {}
    WallpaperTransition {}
    WorkspacePicker {}
    WallpaperPicker {}
    ThemePicker {}
    SettingsPanel {}
}
