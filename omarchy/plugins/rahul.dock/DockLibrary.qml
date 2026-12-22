import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// The app library the dock and its app grid use. The shell hands a cloned
// plugin a reduced library (`host`), without the click modes and versions the
// built-in dock reads, so those two are read here the way the shell does.
Item {
  id: root

  property var host: null

  readonly property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  // Desktop id -> X-Omarchy-Dock-Click.
  property var clickModes: ({})
  // Desktop id -> the version of the package that owns it.
  property var versions: ({})
  property bool clickScanQueued: false

  signal appsChanged()
  signal removalNeedsTerminal()

  function entryName(entry) { return root.host ? root.host.entryName(entry) : "" }
  function entrySubtext(entry) { return root.host ? root.host.entrySubtext(entry) : "" }
  function sortedEntries(query) { return root.host ? root.host.sortedEntries(query) : [] }
  function iconSource(icon) { return root.host ? root.host.iconSource(icon) : "" }
  function refreshIcons() { if (root.host) root.host.refreshIcons() }
  function launch(desktopId, name) { if (root.host) root.host.launch(desktopId, name) }
  function remove(desktopId, name) { if (root.host) root.host.remove(desktopId, name) }

  function dockClickMode(desktopId) {
    var id = String(desktopId || "").trim().replace(/\.desktop$/, "")
    return root.clickModes[id] || ""
  }

  function version(entry) {
    return String(root.versions[String((entry && entry.id) || "")] || "")
  }

  function refreshVersions() {
    if (!versionScan.running) versionScan.running = true
  }

  function refreshClickModes() {
    if (clickScan.running) root.clickScanQueued = true
    else clickScan.running = true
  }

  Component.onCompleted: refreshClickModes()

  Connections {
    target: root.host
    function onAppsChanged() {
      root.refreshClickModes()
      root.appsChanged()
    }
    function onRemovalNeedsTerminal() { root.removalNeedsTerminal() }
  }

  Process {
    id: clickScan
    command: [root.omarchyPath + "/shell/services/desktop-entries.sh", Quickshell.env("XDG_CURRENT_DESKTOP") || ""]
    stdout: StdioCollector {
      onStreamFinished: {
        var modes = {}
        text.split("\n").forEach(function(line) {
          var fields = line.split("\t")
          if (fields[0] === "dock-click" && fields.length === 3) modes[fields[2]] = fields[1]
        })
        root.clickModes = modes
      }
    }
    // Deferred: the process still reports running while it signals exit.
    onExited: Qt.callLater(function() {
      if (!root.clickScanQueued) return
      root.clickScanQueued = false
      clickScan.running = true
    })
  }

  Process {
    id: versionScan
    command: [root.omarchyPath + "/bin/omarchy-launch-versions"]
    stdout: StdioCollector {
      onStreamFinished: {
        var found = {}
        text.split("\n").forEach(function(line) {
          var tab = line.indexOf("\t")
          if (tab > 0) found[line.slice(0, tab)] = line.slice(tab + 1)
        })
        root.versions = found
      }
    }
  }
}
