import QtQuick
import QtQuick.Layouts
import qs.theme

// Bar text that reserves room for its widest value (`placeholder`, e.g.
// "<glyph> 100%") so the bar doesn't shift as numbers change digit count.
// Only takes effect inside a Layout.
Text {
    id: root

    property string placeholder: ""

    Layout.minimumWidth: metrics.advanceWidth
    color: Theme.fg
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize

    TextMetrics {
        id: metrics
        font: root.font
        text: root.placeholder
    }
}
