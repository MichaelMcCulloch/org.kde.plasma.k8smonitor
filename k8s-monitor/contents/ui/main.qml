import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    toolTipMainText: i18n("K8s Monitor")
    toolTipSubText: {
        if (errorText !== "") return errorText
        if (unhealthyData.length > 0)
            return i18n("%1 pods · %2 unhealthy", totalPods, unhealthyData.length)
        return i18n("%1 pods · all healthy", totalPods)
    }

    property string errorText: ""
    property bool loading: false
    property int totalPods: 0
    property string totalCpu: "…"
    property string totalMem: "…"

    // ── Raw data stores (per kubectl call) ──
    property var _nodeTop: []       // from top-nodes: [{name, cpu, cpuPct, mem, memPct}]
    property var _nodeMeta: []      // from meta-nodes: [{name, age, status}]
    property var _podTop: []        // from top-pods: [{namespace, name, cpu, mem}]
    property var _podMeta: []       // from meta-pods: [{name, ns, age, status}]
    property var _deployRaw: []     // from meta-pods: [{name, namespace, pods, status}]

    // ── Derived display data (the View-Model layer) ──
    property var nodeData: []
    property var podData: []
    property var namespaceData: []
    property var deploymentData: []
    property var unhealthyData: []
    property bool k9sAvailable: false

    // ── Pending responses counter ──
    property int _pending: 0

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            var exitCode = data["exit code"]
            var stdout = data["stdout"]
            var stderr = data["stderr"]

            if (exitCode === 0 && stdout.trim()) {
                // Check if this is the k9s availability check
                if (sourceName.indexOf("which k9s") >= 0) {
                    k9sAvailable = true
                    disconnectSource(sourceName)
                    return
                }
                try {
                    var r = JSON.parse(stdout.trim())
                    dispatch(r)
                } catch (e) {
                    // individual parse failure — non-fatal
                }
            }

            _pending--
            if (_pending <= 0) {
                loading = false
                _pending = 0
            }
            disconnectSource(sourceName)
        }

        function exec(cmd) { connectSource(cmd) }
    }

    Timer {
        interval: plasmoid.configuration.refreshInterval * 1000
        running: true
        repeat: true
        onTriggered: fetchStatus()
    }

    Component.onCompleted: {
        executable.exec("which k9s")
        fetchStatus()
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh")
            icon.name: "view-refresh"
            onTriggered: fetchStatus()
        }
    ]

    function fetchStatus() {
        if (loading) return
        loading = true
        errorText = ""
        _pending = 4

        var scriptPath = Qt.resolvedUrl("../scripts/k8s-monitor.sh").toString()
        if (scriptPath.startsWith("file://")) scriptPath = scriptPath.substring(7)
        var kc = plasmoid.configuration.kubeConfig || ""

        // Fire all 4 independently — each returns as soon as its kubectl call completes
        executable.exec("bash '" + scriptPath + "' top-nodes '"   + kc + "'")
        executable.exec("bash '" + scriptPath + "' meta-nodes '"  + kc + "'")
        executable.exec("bash '" + scriptPath + "' top-pods '"    + kc + "'")
        executable.exec("bash '" + scriptPath + "' meta-pods '"   + kc + "'")
    }

    // ── Dispatch incoming results by mode tag ──
    function dispatch(r) {
        switch (r.mode) {
        case "top-nodes":
            _nodeTop = r.nodes || []
            rebuildNodes()
            break

        case "meta-nodes":
            _nodeMeta = r.nodes || []
            rebuildNodes()
            break

        case "top-pods":
            _podTop = r.pods || []
            namespaceData = r.namespaces || []
            totalPods = r.total || 0
            rebuildPods()
            break

        case "meta-pods":
            _podMeta = r.podsMeta || []
            _deployRaw = r.deployments || []
            unhealthyData = r.unhealthy || []
            rebuildPods()
            rebuildDeployments()
            break
        }
    }

    // ── Merge node top + meta ──
    function rebuildNodes() {
        var merged = []
        for (var i = 0; i < _nodeTop.length; i++) {
            var n = _nodeTop[i]
            var meta = findByName(_nodeMeta, n.name)
            var row = {name: n.name, cpu: n.cpu, cpuPct: n.cpuPct, mem: n.mem, memPct: n.memPct,
                       age: meta ? meta.age : "…", status: meta ? meta.status : "…"}
            merged.push(row)
        }
        nodeData = merged

        // Update compact totals
        var cpuSum = 0, memSum = 0
        for (var j = 0; j < _nodeTop.length; j++) {
            cpuSum += parseInt(String(_nodeTop[j].cpu).replace(/[^0-9]/g, "")) || 0
            memSum += parseInt(String(_nodeTop[j].mem).replace(/[^0-9]/g, "")) || 0
        }
        totalCpu = cpuSum >= 1000 ? (cpuSum / 1000).toFixed(1) + "c" : cpuSum + "m"
        totalMem = memSum >= 1024 ? (memSum / 1024).toFixed(1) + "Gi" : memSum + "Mi"
    }

    // ── Merge pod top + meta ──
    function rebuildPods() {
        var merged = []
        for (var i = 0; i < _podTop.length; i++) {
            var p = _podTop[i]
            var meta = findByNameNs(_podMeta, p.name, p.namespace)
            var row = {name: p.name, namespace: p.namespace, cpu: p.cpu, mem: p.mem,
                       age: meta ? meta.age : "…", status: meta ? meta.status : "…"}
            merged.push(row)
        }
        podData = merged
    }

    // ── Merge deployment skeleton with pod CPU/mem from top-pods ──
    function rebuildDeployments() {
        if (_deployRaw.length === 0 || _podTop.length === 0) {
            deploymentData = _deployRaw
            return
        }

        // Build a map: namespace/deployName → aggregated cpu/mem from _podTop + _podMeta
        // _podMeta has per-pod metadata, _deployRaw has deploy→pod grouping
        // But _deployRaw doesn't carry CPU/mem. Match via namespace to aggregate from _podTop.
        // Simpler: join _podTop with _podMeta deploy info
        var podDeploy = {}  // podKey → deployName
        for (var i = 0; i < _podMeta.length; i++) {
            // We don't have deploy mapping in podMeta — it's in _deployRaw
            // _deployRaw already has aggregated pods count per deploy
        }

        // Use _podTop for CPU/mem aggregation per namespace+deploy
        // Match deploy names to pods by checking if pod name starts with deploy name
        var deploys = []
        for (var d = 0; d < _deployRaw.length; d++) {
            var dep = _deployRaw[d]
            var cpuSum = 0, memSum = 0
            for (var p = 0; p < _podTop.length; p++) {
                var pod = _podTop[p]
                if (pod.namespace === dep.namespace && pod.name.indexOf(dep.name) === 0) {
                    cpuSum += parseInt(String(pod.cpu).replace(/[^0-9]/g, "")) || 0
                    memSum += parseInt(String(pod.mem).replace(/[^0-9]/g, "")) || 0
                }
            }
            deploys.push({
                name: dep.name, namespace: dep.namespace, pods: dep.pods, status: dep.status,
                cpu: cpuSum + "m",
                mem: memSum >= 1024 ? (memSum / 1024).toFixed(1) + "Gi" : memSum + "Mi"
            })
        }
        deploymentData = deploys
    }

    // ── Helpers ──
    function findByName(arr, name) {
        for (var i = 0; i < arr.length; i++)
            if (arr[i].name === name) return arr[i]
        return null
    }
    function findByNameNs(arr, name, ns) {
        for (var i = 0; i < arr.length; i++)
            if (arr[i].name === name && arr[i].ns === ns) return arr[i]
        return null
    }
}