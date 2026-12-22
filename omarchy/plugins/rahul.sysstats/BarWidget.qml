import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// CPU, memory, GPU and network speed, refreshed every 2 seconds.
// Left click: details card. Right click: btop.
BarWidget {
  id: root
  moduleName: "rahul.sysstats"

  readonly property int intervalMs: 2000

  // ---------------------------------------------------------------- state
  property real cpuPercent: 0
  property real cpuTemp: -1
  property real memPercent: 0
  property real memUsedKb: 0
  property real memTotalKb: 0
  property real swapUsedKb: 0
  property real swapTotalKb: 0
  property bool gpuOk: false
  property real gpuPercent: 0
  property real gpuTemp: -1
  property real vramUsedMb: 0
  property real vramTotalMb: 0
  property string gpuName: ""
  property string iface: ""
  property real rxRate: 0
  property real txRate: 0

  property real prevCpuTotal: -1
  property real prevCpuIdle: -1
  property real prevCpuTime: 0
  property real prevRx: -1
  property real prevTx: -1
  property real prevNetTime: 0
  property string prevIface: ""
  property string tempPath: ""

  property bool popupOpen: false
  function close() { popupOpen = false }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---------------------------------------------------------------- formatting
  function pct(value) { return Commons.I18n.formatNumber(Math.round(value), 0) + "%" }

  function rate(bytesPerSecond) {
    var k = Math.max(0, bytesPerSecond) / 1024
    if (k < 1000) return Commons.I18n.formatNumber(k, k < 10 ? 1 : 0) + "K"
    var m = k / 1024
    if (m < 1000) return Commons.I18n.formatNumber(m, m < 10 ? 1 : 0) + "M"
    return Commons.I18n.formatNumber(m / 1024, 1) + "G"
  }

  function gib(kb) { return Commons.I18n.formatNumber(kb / 1048576, 1) + " GiB" }
  function temp(c) { return c < 0 ? strings.t("unavailable") : Commons.I18n.formatNumber(Math.round(c), 0) + " °C" }

  function levelColor(value, base) {
    if (value >= 90) return root.bar ? root.bar.urgent : Commons.Color.urgent
    if (value >= 75) return Commons.Color.warning
    return base
  }

  // ---------------------------------------------------------------- parsing
  function parseStat(text) {
    var line = String(text).split("\n")[0]
    var f = line.trim().split(/\s+/)
    if (f[0] !== "cpu" || f.length < 8) return
    var total = 0
    for (var i = 1; i <= 8 && i < f.length; i++) total += Number(f[i]) || 0
    var idle = (Number(f[4]) || 0) + (Number(f[5]) || 0)
    // FileView also loads on its own at startup; a second read moments later
    // would give a noisy figure, so compare samples at least half a second apart.
    var now = Date.now()
    if (root.prevCpuTotal >= 0 && now - root.prevCpuTime < 500) return
    root.prevCpuTime = now
    if (root.prevCpuTotal >= 0 && total > root.prevCpuTotal) {
      var dt = total - root.prevCpuTotal
      var di = idle - root.prevCpuIdle
      root.cpuPercent = Math.max(0, Math.min(100, (1 - di / dt) * 100))
    }
    root.prevCpuTotal = total
    root.prevCpuIdle = idle
  }

  function parseMeminfo(text) {
    var v = {}
    var lines = String(text).split("\n")
    for (var i = 0; i < lines.length; i++) {
      var m = lines[i].match(/^(\w+):\s+(\d+)/)
      if (m) v[m[1]] = Number(m[2])
    }
    if (!v.MemTotal) return
    var avail = v.MemAvailable !== undefined ? v.MemAvailable : (v.MemFree || 0)
    root.memTotalKb = v.MemTotal
    root.memUsedKb = Math.max(0, v.MemTotal - avail)
    root.memPercent = root.memUsedKb / v.MemTotal * 100
    root.swapTotalKb = v.SwapTotal || 0
    root.swapUsedKb = Math.max(0, (v.SwapTotal || 0) - (v.SwapFree || 0))
  }

  // The interface carrying the default route.
  function parseRoute(text) {
    var lines = String(text).split("\n")
    for (var i = 1; i < lines.length; i++) {
      var f = lines[i].trim().split(/\s+/)
      if (f.length > 2 && f[1] === "00000000" && /^[A-Za-z0-9._-]{1,32}$/.test(f[0])) {
        root.iface = f[0]
        return
      }
    }
    root.iface = ""
  }

  function parseNetDev(text) {
    if (root.iface === "") { root.rxRate = 0; root.txRate = 0; return }
    var lines = String(text).split("\n")
    for (var i = 2; i < lines.length; i++) {
      var parts = lines[i].split(":")
      if (parts.length < 2 || parts[0].trim() !== root.iface) continue
      var f = parts[1].trim().split(/\s+/)
      var rx = Number(f[0]) || 0
      var tx = Number(f[8]) || 0
      var now = Date.now()
      var sameIface = root.prevIface === root.iface && root.prevRx >= 0
      // Too close to the last sample: a tiny time base turns a few bytes into a
      // huge rate. Keep the older sample as the baseline.
      if (sameIface && now - root.prevNetTime < 500) return
      if (sameIface) {
        var secs = (now - root.prevNetTime) / 1000
        root.rxRate = Math.max(0, (rx - root.prevRx) / secs)
        root.txRate = Math.max(0, (tx - root.prevTx) / secs)
      }
      root.prevRx = rx
      root.prevTx = tx
      root.prevNetTime = now
      root.prevIface = root.iface
      return
    }
  }

  // "16, 55.89, 747, 8151, NVIDIA GeForce RTX 5060"
  function parseGpu(line) {
    var f = String(line).split(",")
    if (f.length < 5) return
    var util = parseFloat(f[0]), t = parseFloat(f[1]), used = parseFloat(f[2]), total = parseFloat(f[3])
    if (!isFinite(util)) return
    root.gpuPercent = util
    root.gpuTemp = isFinite(t) ? t : -1
    root.vramUsedMb = isFinite(used) ? used : 0
    root.vramTotalMb = isFinite(total) ? total : 0
    root.gpuName = f.slice(4).join(",").trim().slice(0, 64)
    root.gpuOk = true
  }

  // ---------------------------------------------------------------- sources
  FileView { id: statFile; path: "/proc/stat"; printErrors: false; onLoaded: root.parseStat(text()) }
  FileView { id: memFile; path: "/proc/meminfo"; printErrors: false; onLoaded: root.parseMeminfo(text()) }
  FileView { id: routeFile; path: "/proc/net/route"; printErrors: false; onLoaded: { root.parseRoute(text()); netFile.reload() } }
  FileView { id: netFile; path: "/proc/net/dev"; printErrors: false; onLoaded: root.parseNetDev(text()) }
  FileView {
    id: tempFile
    path: root.tempPath
    printErrors: false
    onLoaded: { var v = Number(text().trim()); root.cpuTemp = isFinite(v) && v > 0 ? v / 1000 : -1 }
  }

  // Find the CPU package sensor once (hwmon numbers change between boots).
  Process {
    id: findTemp
    running: true
    command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do n=$(cat \"$h/name\" 2>/dev/null); if [ \"$n\" = coretemp ] || [ \"$n\" = k10temp ] || [ \"$n\" = zenpower ]; then echo \"$h/temp1_input\"; break; fi; done"]
    stdout: SplitParser {
      onRead: function(data) {
        var p = String(data).trim()
        if (/^\/sys\/class\/hwmon\/hwmon\d+\/temp1_input$/.test(p)) root.tempPath = p
      }
    }
  }

  // One long-running nvidia-smi that prints a line every 2 seconds.
  Process {
    id: gpuProc
    running: true
    command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,name",
              "--format=csv,noheader,nounits", "-lms", String(root.intervalMs)]
    stdout: SplitParser { onRead: function(data) { root.parseGpu(data) } }
    onExited: function(exitCode) { root.gpuOk = false; gpuRetry.start() }
  }

  // nvidia-smi can exit (driver reload, suspend); try again a little later.
  Timer { id: gpuRetry; interval: 15000; repeat: false; onTriggered: gpuProc.running = true }

  Timer {
    interval: root.intervalMs
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      statFile.reload()
      memFile.reload()
      routeFile.reload()
      if (root.tempPath !== "") tempFile.reload()
    }
  }

  // ---------------------------------------------------------------- bar
  implicitWidth: row.implicitWidth + Style.space(8)
  implicitHeight: barSize

  // Fixed widths, so the bar doesn't shift as numbers change.
  TextMetrics { id: pctMetrics; font.family: root.bar ? root.bar.fontFamily : Style.font.family; font.pixelSize: Style.font.body; text: "99%" }
  TextMetrics { id: rateMetrics; font.family: root.bar ? root.bar.fontFamily : Style.font.family; font.pixelSize: Style.font.body; text: "999M" }

  component Segment: Row {
    id: seg
    property string icon: ""
    property string value: ""
    property real valueWidth: 0
    property color tint: root.bar ? root.bar.barForeground : Commons.Color.foreground
    spacing: Style.space(3)
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: seg.icon
      color: seg.tint
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
    }
    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(implicitWidth, Math.ceil(seg.valueWidth))
      horizontalAlignment: Text.AlignLeft
      text: seg.value
      color: seg.tint
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
    }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(5)

    Segment {
      icon: "󰻠"
      value: root.pct(root.cpuPercent)
      valueWidth: pctMetrics.advanceWidth
      tint: root.levelColor(root.cpuPercent, root.bar ? root.bar.barForeground : Commons.Color.foreground)
    }
    Segment {
      icon: "󰍛"
      value: root.pct(root.memPercent)
      valueWidth: pctMetrics.advanceWidth
      tint: root.levelColor(root.memPercent, root.bar ? root.bar.barForeground : Commons.Color.foreground)
    }
    Segment {
      visible: root.gpuOk
      icon: "󰢮"
      value: root.pct(root.gpuPercent)
      valueWidth: pctMetrics.advanceWidth
      tint: root.levelColor(root.gpuPercent, root.bar ? root.bar.barForeground : Commons.Color.foreground)
    }
    Segment {
      icon: "󰇚"
      value: root.rate(root.rxRate)
      valueWidth: rateMetrics.advanceWidth
    }
    Segment {
      icon: "󰕒"
      value: root.rate(root.txRate)
      valueWidth: rateMetrics.advanceWidth
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: function(mouse) {
      if (root.bar) root.bar.hideTooltip(root)
      if (mouse.button === Qt.RightButton) {
        root.popupOpen = false
        root.openBtop()
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
    onEntered: if (root.bar && !root.popupOpen) root.bar.showTooltip(root, strings.t("tooltip"))
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }

  function openBtop() {
    if (root.bar) root.bar.run("omarchy-launch-or-focus-tui btop")
  }

  // ---------------------------------------------------------------- card
  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Column {
      id: card
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Repeater {
        model: [
          { icon: "󰻠", title: strings.t("cpu"), rows: [
              [strings.t("usage"), root.pct(root.cpuPercent)],
              [strings.t("temperature"), root.temp(root.cpuTemp)] ] },
          { icon: "󰍛", title: strings.t("memory"), rows: [
              [strings.t("used"), strings.t("usedOf").arg(root.gib(root.memUsedKb)).arg(root.gib(root.memTotalKb)) + "  (" + root.pct(root.memPercent) + ")"],
              [strings.t("swap"), root.swapTotalKb > 0 ? strings.t("usedOf").arg(root.gib(root.swapUsedKb)).arg(root.gib(root.swapTotalKb)) : strings.t("unavailable")] ] },
          { icon: "󰢮", title: root.gpuOk && root.gpuName !== "" ? root.gpuName : strings.t("gpu"), rows: root.gpuOk ? [
              [strings.t("usage"), root.pct(root.gpuPercent)],
              [strings.t("temperature"), root.temp(root.gpuTemp)],
              [strings.t("vram"), strings.t("usedOf").arg(root.gib(root.vramUsedMb * 1024)).arg(root.gib(root.vramTotalMb * 1024))] ]
            : [[strings.t("usage"), strings.t("unavailable")]] },
          { icon: "󰈀", title: strings.t("network"), rows: [
              [strings.t("interface"), root.iface !== "" ? root.iface : strings.t("unavailable")],
              [strings.t("download"), root.rate(root.rxRate) + "B/s"],
              [strings.t("upload"), root.rate(root.txRate) + "B/s"] ] }
        ]

        delegate: Column {
          required property var modelData
          width: card.width
          spacing: Style.space(3)

          Row {
            spacing: Style.space(6)
            Text {
              textFormat: Text.PlainText
              text: modelData.icon
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            Text {
              textFormat: Text.PlainText
              text: modelData.title
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
              elide: Text.ElideRight
              width: card.width - Style.space(24)
            }
          }

          Repeater {
            model: modelData.rows
            delegate: Item {
              required property var modelData
              width: card.width
              height: label.implicitHeight
              Text {
                id: label
                textFormat: Text.PlainText
                x: Style.space(20)
                text: modelData[0]
                color: Qt.darker(Commons.Color.popups.text, 1.3)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                text: modelData[1]
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }
            }
          }
        }
      }

      PanelSeparator { width: card.width; foreground: Commons.Color.popups.text }

      Button {
        anchors.horizontalCenter: parent.horizontalCenter
        iconText: "󰄪"
        text: strings.t("openBtop")
        foreground: Commons.Color.popups.text
        onClicked: { root.popupOpen = false; root.openBtop() }
      }
    }
  }
}
