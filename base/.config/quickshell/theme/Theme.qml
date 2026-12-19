pragma Singleton
import Quickshell
import QtQuick

// Tokyo Night (storm-ish) palette + shared layout constants.
// Usage anywhere: `import qs.theme` then `Theme.bg`, `Theme.blue`, ...
Singleton {
    // Base
    readonly property color bg: "#1a1b26"
    readonly property color bgAlt: "#24283b"
    readonly property color bgHighlight: "#292e42"
    readonly property color border: "#3b4261"

    // Foreground
    readonly property color fg: "#c0caf5"
    readonly property color fgDim: "#565f89"

    // Accents
    readonly property color blue: "#7aa2f7"
    readonly property color cyan: "#7dcfff"
    readonly property color green: "#9ece6a"
    readonly property color yellow: "#e0af68"
    readonly property color orange: "#ff9e64"
    readonly property color red: "#f7768e"
    readonly property color magenta: "#bb9af7"

    // Layout
    readonly property int barHeight: 32
    readonly property int rounding: 8
    readonly property int padding: 12

    // Typography — falls back to a default sans if the font isn't installed.
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
}
