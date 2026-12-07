import qs.modules.common
import QtQuick

// Pixel campfire matched to the reference sprite.
// Wood is a count of separate logs (weekly quota left). Flame size is the
// 5-hour quota left. Nothing is drawn behind the sprite.
Canvas {
    id: root

    property real fire: 0
    property real wood: 0
    property int tick: 0

    onFireChanged: requestPaint()
    onWoodChanged: requestPaint()
    onTickChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    Component.onCompleted: requestPaint()

    Timer {
        interval: 140
        repeat: true
        running: root.visible && Appearance.animationsEnabled && root.fire > 0.03
        onTriggered: root.tick = (root.tick + 1) % 10000
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        const cols = 24
        const rows = 16
        const ps = Math.max(1, Math.floor(Math.min(width / cols, height / rows)))
        const ox = Math.floor((width - ps * cols) / 2)
        const oy = Math.floor((height - ps * rows) / 2)
        const wood = Math.max(0, Math.min(1, root.wood))
        const fire = Math.max(0, Math.min(1, root.fire))
        const tick = root.tick
        const sway = Math.round(Math.sin(tick * 0.55))

        const woodBody = "#966747"
        const woodShade = "#634737"
        const woodEnd = "#d8ad78"
        const flameOut = "#e2683f"
        const flameMid = "#ff9a45"
        const flameCore = "#ffe59b"

        function dot(x, y, color, alpha) {
            const a = alpha === undefined ? 1 : alpha
            if (a < 0.04 || x < 0 || y < 0 || x >= cols || y >= rows)
                return
            ctx.globalAlpha = a
            ctx.fillStyle = color
            ctx.fillRect(ox + x * ps, oy + y * ps, ps, ps)
        }

        function smooth(edge0, edge1, value) {
            const t = Math.max(0, Math.min(1, (value - edge0) / (edge1 - edge0)))
            return t * t * (3 - 2 * t)
        }

        function drawLog(x, y, length, alpha) {
            if (alpha < 0.04)
                return
            for (let dx = 0; dx < length; dx++) {
                const body = dx >= length - 2 ? woodEnd : woodBody
                dot(x + dx, y, body, alpha)
                dot(x + dx, y + 1, body, alpha)
                dot(x + dx, y + 2, woodShade, alpha)
            }
        }

        function stamp(cells, alpha, shiftY) {
            const dy = shiftY || 0
            for (let i = 0; i < cells.length; i++) {
                const cell = cells[i]
                const shift = cell[1] <= 6 ? sway : 0
                dot(cell[0] + shift, cell[1] + dy, cell[2], alpha)
            }
        }

        // Separate logs. Count falls as weekly quota falls:
        // one short log, then a left/right pair, then a second log on each side.
        const sides = smooth(0.30, 0.50, wood)
        const upper = smooth(0.62, 0.86, wood)
        const upperRight = smooth(0.74, 0.96, wood)
        const single = 1 - sides
        drawLog(6, 13, 12, single * smooth(0.04, 0.16, wood))
        drawLog(1, 13, 9, sides)
        drawLog(14, 13, 9, sides)
        drawLog(2, 10, 8, upper)
        drawLog(14, 10, 8, upperRight)

        // Flames from the reference: tiny, medium campfire, then the tall one.
        const smallA = fire < 0.08 ? 0 : (fire < 0.42 ? 1 : 1 - smooth(0.42, 0.58, fire))
        const midA = smooth(0.22, 0.42, fire) * (1 - smooth(0.62, 0.78, fire))
        const largeA = smooth(0.55, 0.78, fire)
        const core = Math.sin(tick * 0.9) > 0 ? flameCore : "#ffd27a"

        if (smallA > 0.04) {
            stamp([
                [11, 7, flameOut], [12, 7, flameMid], [13, 7, flameOut],
                [10, 8, flameOut], [11, 8, flameMid], [12, 8, core], [13, 8, flameMid], [14, 8, flameOut],
                [10, 9, flameOut], [11, 9, flameMid], [12, 9, core], [13, 9, flameMid], [14, 9, flameOut],
                [11, 10, flameMid], [12, 10, flameMid], [13, 10, flameOut],
            ], smallA, 0)
        }
        if (midA > 0.04) {
            stamp([
                [12, 4, flameMid],
                [11, 5, flameOut], [12, 5, flameMid], [13, 5, flameMid],
                [10, 6, flameOut], [11, 6, flameMid], [12, 6, core], [13, 6, flameMid], [14, 6, flameOut],
                [9, 7, flameOut], [10, 7, flameMid], [11, 7, flameMid], [12, 7, core], [13, 7, core], [14, 7, flameMid], [15, 7, flameOut],
                [9, 8, flameOut], [10, 8, flameMid], [11, 8, core], [12, 8, core], [13, 8, core], [14, 8, flameMid], [15, 8, flameOut],
                [8, 9, flameOut], [9, 9, flameMid], [10, 9, flameMid], [11, 9, core], [12, 9, core], [13, 9, core], [14, 9, flameMid], [15, 9, flameOut], [16, 9, flameOut],
                [9, 10, flameOut], [10, 10, flameMid], [11, 10, core], [12, 10, core], [13, 10, core], [14, 10, flameMid], [15, 10, flameOut],
                [10, 11, flameOut], [11, 11, flameMid], [12, 11, flameMid], [13, 11, flameMid], [14, 11, flameOut],
                [11, 12, flameOut], [12, 12, flameMid], [13, 12, flameOut],
            ], midA, 0)
        }
        if (largeA > 0.04) {
            stamp([
                [12, 0, flameOut],
                [12, 1, flameMid], [13, 1, flameOut],
                [11, 2, flameOut], [12, 2, flameMid], [13, 2, flameMid],
                [11, 3, flameMid], [12, 3, flameMid], [13, 3, flameOut],
                [10, 4, flameOut], [11, 4, flameMid], [12, 4, core], [13, 4, flameMid], [14, 4, flameOut],
                [6, 5, flameOut], [7, 5, flameMid], [10, 5, flameMid], [11, 5, core], [12, 5, core], [13, 5, flameMid], [14, 5, flameOut],
                [5, 6, flameOut], [6, 6, flameMid], [7, 6, flameMid], [8, 6, flameOut], [10, 6, flameMid], [11, 6, core], [12, 6, core], [13, 6, flameMid], [14, 6, flameMid], [15, 6, flameOut], [18, 6, flameOut],
                [5, 7, flameOut], [6, 7, flameMid], [7, 7, core], [8, 7, flameMid], [9, 7, flameOut], [10, 7, flameMid], [11, 7, core], [12, 7, core], [13, 7, core], [14, 7, flameMid], [15, 7, flameMid], [16, 7, flameOut], [17, 7, flameMid], [18, 7, flameOut],
                [4, 8, flameOut], [5, 8, flameMid], [6, 8, core], [7, 8, core], [8, 8, flameMid], [9, 8, flameMid], [10, 8, core], [11, 8, core], [12, 8, core], [13, 8, core], [14, 8, core], [15, 8, flameMid], [16, 8, flameMid], [17, 8, flameOut], [18, 8, flameOut],
                [4, 9, flameOut], [5, 9, flameMid], [6, 9, core], [7, 9, core], [8, 9, core], [9, 9, core], [10, 9, core], [11, 9, core], [12, 9, core], [13, 9, core], [14, 9, core], [15, 9, flameMid], [16, 9, flameMid], [17, 9, flameOut],
                [5, 10, flameOut], [6, 10, flameMid], [7, 10, core], [8, 10, core], [9, 10, core], [10, 10, core], [11, 10, core], [12, 10, core], [13, 10, core], [14, 10, flameMid], [15, 10, flameOut], [16, 10, flameOut],
                [6, 11, flameOut], [7, 11, flameMid], [8, 11, core], [9, 11, core], [10, 11, core], [11, 11, core], [12, 11, flameMid], [13, 11, flameMid], [14, 11, flameOut], [15, 11, flameOut],
                [7, 12, flameOut], [8, 12, flameMid], [9, 12, flameMid], [10, 12, flameMid], [11, 12, flameMid], [12, 12, flameOut], [13, 12, flameOut],
            ], largeA, 0)
        }
        ctx.globalAlpha = 1
    }
}
