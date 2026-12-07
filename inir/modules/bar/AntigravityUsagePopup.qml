import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: popup

    onActiveChanged: {
        if (popup.active)
            AntigravityUsage.ensureRunning()
    }

    component InfoItem: RowLayout {
        id: infoItem
        required property string icon
        required property string label
        required property string value
        spacing: 4

        MaterialSymbol {
            text: infoItem.icon
            color: Appearance.colors.colOnSurfaceVariant
            iconSize: Appearance.font.pixelSize.large
        }
        StyledText {
            text: infoItem.label
            color: Appearance.colors.colOnSurfaceVariant
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            visible: infoItem.value !== ""
            color: Appearance.colors.colOnSurfaceVariant
            text: infoItem.value
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 10

        Row {
            spacing: 5
            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                fill: 0
                font.weight: Font.Medium
                text: "local_fire_department"
                iconSize: Appearance.font.pixelSize.large
                color: Appearance.colors.colOnSurfaceVariant
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Translation.tr("Antigravity usage")
                font {
                    weight: Font.Medium
                    pixelSize: Appearance.font.pixelSize.normal
                }
                color: Appearance.colors.colOnSurfaceVariant
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("Flame is the 5-hour quota left. Wood is the weekly quota left.")
            color: Appearance.colors.colSubtext
            font.pixelSize: Appearance.font.pixelSize.smaller
            wrapMode: Text.WordWrap
        }

        Column {
            spacing: 4
            visible: !AntigravityUsage.ok
            InfoItem {
                icon: "error"
                label: Translation.tr("Status:")
                value: AntigravityUsage.requesting
                    ? Translation.tr("Requesting…")
                    : (AntigravityUsage.error || Translation.tr("Unavailable"))
            }
        }

        Column {
            spacing: 8
            visible: AntigravityUsage.ok

            InfoItem {
                visible: AntigravityUsage.stale && AntigravityUsage.error.length > 0
                icon: "sync_problem"
                label: Translation.tr("Status:")
                value: AntigravityUsage.error
            }

            Repeater {
                model: AntigravityUsage.groups ? AntigravityUsage.groups.length : 0
                delegate: Column {
                    required property int index
                    readonly property var group: AntigravityUsage.groups[index]
                    spacing: 4
                    width: parent.width

                    StyledText {
                        text: group.name
                        color: Appearance.colors.colOnSurfaceVariant
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                    }
                    InfoItem {
                        icon: "local_fire_department"
                        label: Translation.tr("5-hour left:")
                        value: {
                            void AntigravityUsage._clockTick
                            return AntigravityUsage.formatWindow(group.fiveHour)
                        }
                    }
                    InfoItem {
                        icon: "stacks"
                        label: Translation.tr("Weekly left:")
                        value: {
                            void AntigravityUsage._clockTick
                            return AntigravityUsage.formatWindow(group.weekly)
                        }
                    }
                }
            }

            InfoItem {
                icon: "sync"
                label: Translation.tr("Next refresh:")
                value: {
                    void AntigravityUsage._clockTick
                    if (AntigravityUsage.requesting)
                        return Translation.tr("Requesting…")
                    return AntigravityUsage.formatDuration((AntigravityUsage.nextRequestAt || 0) - Math.floor(Date.now() / 1000))
                }
            }
        }
    }
}
