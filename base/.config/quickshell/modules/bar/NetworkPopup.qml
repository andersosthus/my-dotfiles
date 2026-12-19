import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.theme
import qs.services

// Dropdown network panel: ethernet status on top, then the wifi list.
// Click a network to connect — saved/open networks connect directly,
// others (or a saved one whose password was rejected) ask for a password.
// Anchored under `anchorItem`; clicking outside the popup dismisses it.
PopupWindow {
    id: root

    required property Item anchorItem

    // Network whose password field is open, and the last failure message.
    property var passwordFor: null
    property var errorFor: null
    property string errorText: ""

    visible: false
    color: "transparent"
    implicitWidth: 340
    implicitHeight: content.implicitHeight + Theme.padding * 2

    anchor.item: root.anchorItem
    anchor.rect: Qt.rect(0, 0, root.anchorItem.width, root.anchorItem.height + 6)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom

    // See VolumePopup: the compositor closes a grabbing popup on any outside
    // click, including the bar widget, so ignore the same click reopening it.
    property real closedAt: 0

    grabFocus: true
    onVisibleChanged: {
        if (!root.visible) {
            root.closedAt = Date.now();
            root.passwordFor = null;
            root.errorFor = null;
        }
    }

    function toggle(): void {
        if (root.visible)
            root.visible = false;
        else if (Date.now() - root.closedAt > 250)
            root.visible = true;
    }

    function activate(network: var): void {
        root.errorFor = null;
        if (network.connected || network.stateChanging)
            return;
        if (network.known || network.security === WifiSecurityType.Open) {
            root.passwordFor = null;
            network.connect();
        } else {
            root.passwordFor = network;
        }
    }

    // Only scan while the list is on screen.
    Binding {
        when: NetworkState.wifi !== null
        target: NetworkState.wifi
        property: "scannerEnabled"
        value: root.visible
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.rounding
        color: Theme.bg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: Theme.padding
            spacing: 10

            // Ethernet
            ColumnLayout {
                Layout.fillWidth: true
                visible: NetworkState.wired !== null
                spacing: 10

                SectionHeader {
                    text: "Ethernet"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Glyph {
                        text: "󰈀"
                        color: NetworkState.wiredUp ? Theme.blue : Theme.fgDim
                    }

                    Label {
                        Layout.fillWidth: true
                        text: NetworkState.wired?.name ?? ""
                    }

                    Label {
                        color: NetworkState.wiredUp ? Theme.green : Theme.fgDim
                        text: !NetworkState.wiredUp ? (NetworkState.wired?.hasLink ? "Disconnected" : "No cable")
                            : NetworkState.wired.linkSpeed > 0 ? NetworkState.wired.linkSpeed + " Mb/s"
                            : "Connected"
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.border
                }
            }

            // Wifi header with on/off switch
            RowLayout {
                Layout.fillWidth: true
                visible: NetworkState.wifi !== null

                SectionHeader {
                    Layout.fillWidth: true
                    text: "Wi-Fi"
                }

                Label {
                    text: NetworkState.wifiEnabled ? "󰔡" : "󰨙"
                    font.pixelSize: 20
                    color: wifiToggle.containsMouse ? Theme.blue
                        : NetworkState.wifiEnabled ? Theme.green : Theme.fgDim

                    MouseArea {
                        id: wifiToggle
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NetworkState.setWifiEnabled(!NetworkState.wifiEnabled)
                    }
                }
            }

            Label {
                visible: NetworkState.wifi !== null && (!NetworkState.wifiEnabled || NetworkState.networks.length === 0)
                text: NetworkState.wifiEnabled ? "Scanning…" : "Wi-Fi is off"
                color: Theme.fgDim
            }

            Repeater {
                model: NetworkState.wifiEnabled ? NetworkState.networks : []

                NetworkRow {
                    Layout.fillWidth: true
                }
            }
        }
    }

    component NetworkRow: ColumnLayout {
        id: row

        required property WifiNetwork modelData
        readonly property bool secured: modelData.security !== WifiSecurityType.Open
        readonly property bool askingPassword: root.passwordFor === modelData

        spacing: 6

        Connections {
            target: row.modelData
            function onConnectionFailed(reason: int): void {
                root.errorFor = row.modelData;
                root.errorText = reason === ConnectionFailReason.NoSecrets ? "Wrong or missing password"
                    : ConnectionFailReason.toString(reason);
                // A rejected password: let the user type a new one.
                if (reason === ConnectionFailReason.NoSecrets && row.secured)
                    root.passwordFor = row.modelData;
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Theme.rounding - 2
            color: rowArea.containsMouse || row.askingPassword ? Theme.bgHighlight : "transparent"

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activate(row.modelData)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 10

                Glyph {
                    text: NetworkState.wifiGlyph(row.modelData.signalStrength)
                    color: row.modelData.connected ? Theme.blue : Theme.fg
                }

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.name
                    elide: Text.ElideRight
                    font.bold: row.modelData.connected
                }

                Label {
                    visible: text !== ""
                    color: row.modelData.connected ? Theme.green : Theme.fgDim
                    font.pixelSize: Theme.fontSize - 2
                    text: row.modelData.stateChanging
                        ? (row.modelData.state === ConnectionState.Disconnecting ? "Disconnecting…" : "Connecting…")
                        : row.modelData.connected ? "Connected"
                        : row.modelData.known ? "Saved" : ""
                }

                Label {
                    visible: row.secured
                    text: "󰌾"
                    color: Theme.fgDim
                }

                // Disconnect (active) / forget (saved) action.
                Label {
                    visible: (row.modelData.connected || row.modelData.known) && !row.modelData.stateChanging
                    text: row.modelData.connected ? "󰖪" : "󰆴"
                    color: actionArea.containsMouse ? Theme.red : Theme.fgDim

                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: row.modelData.connected ? row.modelData.disconnect() : row.modelData.forget()
                    }
                }
            }
        }

        Label {
            visible: root.errorFor === row.modelData
            Layout.leftMargin: 6
            text: root.errorText
            color: Theme.red
            font.pixelSize: Theme.fontSize - 2
        }

        // Password entry: Enter connects, Escape cancels.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            visible: row.askingPassword
            radius: Theme.rounding - 2
            color: Theme.bgAlt
            border.color: password.activeFocus ? Theme.blue : Theme.border
            border.width: 1

            TextInput {
                id: password
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.fg
                selectionColor: Theme.bgHighlight
                clip: true

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: password.text === ""
                    text: "Password"
                    color: Theme.fgDim
                    font: password.font
                }

                onVisibleChanged: {
                    if (visible) {
                        text = "";
                        forceActiveFocus();
                    }
                }

                Keys.onReturnPressed: submit()
                Keys.onEnterPressed: submit()
                Keys.onEscapePressed: root.passwordFor = null

                function submit(): void {
                    if (text === "")
                        return;
                    root.errorFor = null;
                    root.passwordFor = null;
                    row.modelData.connectWithPsk(text);
                }
            }
        }
    }

    component SectionHeader: Text {
        color: Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        font.bold: true
        font.capitalization: Font.AllUppercase
    }

    component Label: Text {
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    component Glyph: Text {
        Layout.preferredWidth: 20
        horizontalAlignment: Text.AlignHCenter
        font.family: Theme.fontFamily
        font.pixelSize: 16
    }
}
