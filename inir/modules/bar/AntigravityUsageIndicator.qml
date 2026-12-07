import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick

MouseArea {
    id: root
    property bool borderless: Config.options?.bar?.borderless ?? false
    property bool alwaysShow: false
    property int useShortenedForm: 0

    readonly property bool enabled: Config.options?.bar?.antigravityUsage?.enable ?? true
    readonly property int artH: {
        const textH = Appearance.font.pixelSize.smallest + 2
        const available = Appearance.sizes.baseBarHeight - textH - 2
        return Math.round(Math.max(22, Math.min(32, available)))
    }
    readonly property int artW: Math.round(root.artH * 24 / 16)
    readonly property string caption: {
        if (!AntigravityUsage.hasFiveHour && !AntigravityUsage.hasWeekly)
            return "5h -- · 周 --"
        const hour = AntigravityUsage.hasFiveHour
            ? `${Math.round(AntigravityUsage.fiveHourRemaining * 100)}%` : "--"
        const week = AntigravityUsage.hasWeekly
            ? `${Math.round(AntigravityUsage.weeklyRemaining * 100)}%` : "--"
        return `5h ${hour} · 周 ${week}`
    }
    // Bound so the campfire eases when a new sample arrives.
    readonly property real targetFire: AntigravityUsage.hasFiveHour ? AntigravityUsage.fiveHourRemaining : 0
    readonly property real targetWood: AntigravityUsage.hasWeekly
        ? AntigravityUsage.weeklyRemaining
        : (AntigravityUsage.ok ? 0 : 0.35)
    property real fireLevel: targetFire
    property real woodLevel: targetWood

    Behavior on fireLevel {
        enabled: Appearance.animationsEnabled
        NumberAnimation { duration: 650; easing.type: Easing.OutCubic }
    }
    Behavior on woodLevel {
        enabled: Appearance.animationsEnabled
        NumberAnimation { duration: 650; easing.type: Easing.OutCubic }
    }

    implicitWidth: captionText.implicitWidth + 10
    implicitHeight: Appearance.sizes.barHeight
    hoverEnabled: true
    visible: enabled && (alwaysShow || useShortenedForm < 2)

    Component.onCompleted: AntigravityUsage.keepAlive()
    Component.onDestruction: AntigravityUsage.releaseKeepAlive()

    Column {
        anchors.centerIn: parent
        spacing: 1

        AntigravityCampfire {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.artW
            height: root.artH
            fire: root.fireLevel
            wood: root.woodLevel
            opacity: (AntigravityUsage.hasFiveHour || AntigravityUsage.hasWeekly) ? 1 : 0.45
        }

        StyledText {
            id: captionText
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.caption
            color: Appearance.inirEverywhere ? Appearance.inir.colText : Appearance.colors.colOnLayer1
            font.pixelSize: Appearance.font.pixelSize.smallest
        }
    }

    AntigravityUsagePopup {
        hoverTarget: root
    }
}
