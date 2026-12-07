pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Polls `agy usage --output-format json` and publishes Antigravity quota.
 * Each model group has a 5-hour bucket and a weekly bucket. Fractions are
 * remaining quota (1 = full). The bar draws the Gemini group.
 */
Singleton {
    id: root

    readonly property bool enabled: Config.options?.bar?.antigravityUsage?.enable ?? true
    readonly property int requestDelaySeconds: Math.max(15, Config.options?.bar?.antigravityUsage?.requestDelaySeconds ?? 60)
    readonly property int fetchTimeoutSeconds: Math.max(20, Config.options?.bar?.antigravityUsage?.fetchTimeoutSeconds ?? 50)
    readonly property string commandPath: {
        const configured = Config.options?.bar?.antigravityUsage?.command ?? ""
        if (configured && configured.length > 0)
            return configured
        return "/usr/sbin/agy"
    }

    property bool ok: false
    property bool requesting: false
    property bool stale: false
    property string error: ""
    property int checkedAt: 0
    property int nextRequestAt: 0
    property var groups: []

    readonly property var primaryGroup: {
        const list = root.groups || []
        for (let i = 0; i < list.length; i++) {
            if (String(list[i].name || "").toLowerCase().indexOf("gemini") >= 0)
                return list[i]
        }
        return list.length > 0 ? list[0] : null
    }
    readonly property bool hasFiveHour: _hasRemaining(primaryGroup?.fiveHour)
    readonly property bool hasWeekly: _hasRemaining(primaryGroup?.weekly)
    readonly property bool hasQuota: (root.groups || []).length > 0 && (hasFiveHour || hasWeekly)
    readonly property real fiveHourRemaining: hasFiveHour ? Number(primaryGroup.fiveHour.remaining) : 0
    readonly property real weeklyRemaining: hasWeekly ? Number(primaryGroup.weekly.remaining) : 0

    property int _clockTick: 0
    property int _persistentConsumers: 0
    property bool _runningRequested: false
    property bool _aborted: false
    property string _lastLoggedError: ""

    function keepAlive(): void {
        _persistentConsumers++
        _runningRequested = true
        _syncTimers()
        Qt.callLater(() => root._maybeRefresh())
    }

    function releaseKeepAlive(): void {
        _persistentConsumers = Math.max(0, _persistentConsumers - 1)
        if (_persistentConsumers === 0)
            _runningRequested = false
        _syncTimers()
    }

    function ensureRunning(): void {
        _runningRequested = true
        _syncTimers()
        Qt.callLater(() => root._maybeRefresh())
    }

    function _maybeRefresh(): void {
        if (!root.enabled || !Config.ready || fetchProc.running)
            return
        if ((_runningRequested || _persistentConsumers > 0) && Date.now() / 1000 >= nextRequestAt)
            refresh()
    }

    function refresh(): void {
        if (!root.enabled || fetchProc.running)
            return
        root._aborted = false
        root.requesting = true
        const now = Math.floor(Date.now() / 1000)
        root.nextRequestAt = now + root.requestDelaySeconds
        // --output-format json is the stable payload. stderr is the language
        // server log and is discarded so the collector only sees the object.
        fetchProc.command = [
            "/bin/sh", "-c",
            "exec \"$1\" usage --output-format json 2>/dev/null",
            "agy",
            root.commandPath,
        ]
        fetchProc.running = true
        fetchTimeoutTimer.interval = root.fetchTimeoutSeconds * 1000
        fetchTimeoutTimer.start()
    }

    function _abortFetch(reason: string): void {
        if (!root.requesting)
            return
        root._aborted = true
        fetchTimeoutTimer.stop()
        fetchProc.running = false
        root.requesting = false
        root._fail(reason)
    }

    function formatDuration(seconds): string {
        let total = Number(seconds)
        if (!isFinite(total))
            return "--"
        total = Math.max(0, Math.floor(total))
        const days = Math.floor(total / 86400)
        total %= 86400
        const hours = Math.floor(total / 3600)
        total %= 3600
        const minutes = Math.floor(total / 60)
        const secs = total % 60
        if (days > 0)
            return `${days}d ${hours}h`
        if (hours > 0)
            return `${hours}h ${minutes}m`
        if (minutes > 0)
            return `${minutes}m ${secs}s`
        return `${secs}s`
    }

    function formatPercent(fraction): string {
        const n = Number(fraction)
        if (!isFinite(n))
            return "--%"
        return `${Math.round(Math.max(0, Math.min(1, n)) * 100)}%`
    }

    function resetRemainingSeconds(bucket): var {
        root._clockTick
        if (!bucket || bucket.reset_at === undefined || bucket.reset_at === null)
            return null
        const resetAt = Number(bucket.reset_at)
        if (!isFinite(resetAt))
            return null
        return resetAt - Math.floor(Date.now() / 1000)
    }

    function formatWindow(bucket): string {
        if (!_hasRemaining(bucket))
            return "--"
        const left = formatPercent(bucket.remaining)
        const reset = resetRemainingSeconds(bucket)
        if (reset === null)
            return left
        return `${left} · ${formatDuration(reset)}`
    }

    function _hasRemaining(bucket): bool {
        return !!bucket && bucket.remaining !== undefined && bucket.remaining !== null && isFinite(Number(bucket.remaining))
    }

    function _trim(message): string {
        const text = String(message || "").replace(/\s+/g, " ").trim()
        if (text.length <= 180)
            return text
        return text.slice(0, 177) + "..."
    }

    function _fail(message): void {
        root.error = root._trim(message) || "unknown error"
        root.stale = root.hasQuota
        if (!root.hasQuota)
            root.ok = false
        root._syncTimers()
        if (root.error !== root._lastLoggedError) {
            root._lastLoggedError = root.error
            console.warn("[AntigravityUsage] failed:", root.error)
        }
    }

    function _bucket(buckets, windowName): var {
        if (!buckets)
            return null
        for (let i = 0; i < buckets.length; i++) {
            const bucket = buckets[i]
            if (!bucket || bucket.window !== windowName)
                continue
            const remaining = Number(bucket.remaining_fraction)
            if (!isFinite(remaining))
                return null
            let resetAt = null
            if (bucket.reset_time) {
                const ms = Date.parse(String(bucket.reset_time))
                // 1970-01-01 means the window has not started.
                if (isFinite(ms) && ms >= Date.UTC(2000, 0, 1))
                    resetAt = Math.floor(ms / 1000)
            }
            return {
                remaining: Math.max(0, Math.min(1, remaining)),
                reset_at: resetAt,
            }
        }
        return null
    }

    function _readGroups(data): var {
        const raw = data?.command?.data?.groups || data?.groups || []
        const out = []
        for (let i = 0; i < raw.length; i++) {
            const group = raw[i]
            if (!group)
                continue
            out.push({
                name: group.name ? String(group.name) : "",
                fiveHour: root._bucket(group.buckets, "5h"),
                weekly: root._bucket(group.buckets, "weekly"),
            })
        }
        return out
    }

    function _parseStdout(payload): var {
        const start = payload.indexOf("{")
        const end = payload.lastIndexOf("}")
        if (start < 0 || end <= start)
            return null
        return JSON.parse(payload.slice(start, end + 1))
    }

    function _applyPayload(data): void {
        const status = String(data.status || "")
        const groups = root._readGroups(data)
        let usable = false
        for (let i = 0; i < groups.length; i++) {
            if (root._hasRemaining(groups[i].fiveHour) || root._hasRemaining(groups[i].weekly)) {
                usable = true
                break
            }
        }
        if ((!status || status === "SUCCESS") && usable) {
            root.groups = groups
            root.ok = true
            root.stale = false
            root.error = ""
            root._lastLoggedError = ""
            root.checkedAt = Math.floor(Date.now() / 1000)
            root._syncTimers()
            return
        }
        root._fail(data.response || status || "No quota data")
    }

    function _syncTimers(): void {
        const shouldRun = root.enabled && Config.ready && (_runningRequested || _persistentConsumers > 0)
        pollTimer.running = shouldRun
        clockTimer.running = shouldRun
    }

    Process {
        id: fetchProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                fetchTimeoutTimer.stop()
                if (root._aborted)
                    return
                root.requesting = false
                const payload = text.trim()
                if (payload.length === 0) {
                    root._fail("empty usage response")
                    return
                }
                try {
                    const data = root._parseStdout(payload)
                    if (!data) {
                        root._fail(payload)
                        return
                    }
                    root._applyPayload(data)
                } catch (e) {
                    root._fail(`parse error: ${e.message || e}`)
                }
            }
        }
        onExited: (code) => {
            fetchTimeoutTimer.stop()
            if (root._aborted)
                return
            if (!root.requesting)
                return
            root.requesting = false
            if (code !== 0)
                root._fail(code === 127 ? "agy not found" : `agy exited with code ${code}`)
            else if (!root.ok && root.error.length === 0)
                root._fail("empty usage response")
        }
    }

    Timer {
        id: fetchTimeoutTimer
        interval: 50000
        repeat: false
        running: false
        onTriggered: root._abortFetch(`agy timed out after ${root.fetchTimeoutSeconds}s`)
    }

    Component.onCompleted: root._syncTimers()

    Timer {
        id: pollTimer
        interval: 1000
        repeat: true
        running: false
        onTriggered: {
            if (!root.enabled || fetchProc.running)
                return
            if (Date.now() / 1000 >= root.nextRequestAt)
                root.refresh()
        }
    }

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: false
        onTriggered: root._clockTick++
    }

    Connections {
        target: Config
        function onReadyChanged() {
            root._syncTimers()
            if (Config.ready && root.enabled && root._persistentConsumers > 0)
                root.refresh()
        }
    }

    onEnabledChanged: {
        root._syncTimers()
        if (root.enabled && root._persistentConsumers > 0)
            root.refresh()
    }
}
