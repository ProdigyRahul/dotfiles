import QtQuick

// The plugin's menu: summoning it opens the dock's app grid. The shell gives
// its app library only to plugins that have a menu.
Item {
  property var shell: null
  property var manifest: null
  property var service: null

  function open() {
    if (service) service.openApps()
    // The grid closes itself, so the shell need not keep this one open.
    if (shell && manifest) Qt.callLater(function() { shell.hide(manifest.id) })
  }
}
