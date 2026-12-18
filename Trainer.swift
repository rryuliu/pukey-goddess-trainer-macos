import AppKit
import SwiftUI

let backups = home.appendingPathComponent("Documents/PUKEY-GODDESS-Backups")
let saves = root.appendingPathComponent(
  "prefix/drive_c/users/Sikarugir/AppData/LocalLow/AllianceArts/PUKEY_GODDESS_SHOT_TRICK")
func backup(requireChallenge: Bool = false) throws -> URL {
  let fmt = DateFormatter()
  fmt.dateFormat = "yyyyMMdd-HHmmss"
  let folder = backups.appendingPathComponent(fmt.string(from: Date()))
  var names = ["GameData.sav", "SystemData.sav"]
  if requireChallenge
    || FileManager.default.fileExists(
      atPath: saves.appendingPathComponent("ChallengeData.sav").path)
  {
    names.append("ChallengeData.sav")
  }
  let files = try names.map { n in
    (n, try Data(contentsOf: saves.appendingPathComponent(n)))
  }
  guard files.allSatisfy({ $0.1.starts(with: Data("GVAS".utf8)) }) else {
    throw Problem.msg(tr("找不到有效存档", "Invalid save file."))
  }
  guard !FileManager.default.fileExists(atPath: folder.path) else {
    throw Problem.msg(tr("本秒已经备份", "Already backed up this second. Try again shortly."))
  }
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  for (n, d) in files {
    let dest = folder.appendingPathComponent(n)
    try d.write(to: dest, options: .atomic)
    guard try Data(contentsOf: dest) == d,
      try Data(contentsOf: saves.appendingPathComponent(n)) == d
    else { throw Problem.msg(tr("存档正在更新，稍后再备份", "Save in progress. Try again in a moment.")) }
  }
  return folder
}
class Monitor: ObservableObject {
  @Published var live: [Stat: Vitals] = [:]
  @Published var status = tr("等待连接", "Waiting to connect")
  @Published var note = tr(
    "修改前建议按 Esc 暂停。操作后可重新打开菜单刷新显示。", "Pause with Esc before editing. Reopen the menu to refresh.")
  @Published var last: Change?
  @Published var busy = false
  @Published var pin = false
  @Published var board: Score?
  @Published var overlay = true
  private let hud = ScorePanel()
  var widget: A = 0
  var rival: A = 0, rivalWidget: A = 0
  @Published var rivalScore: Score?
  var warnings: [String] {
    [Stat.alcohol, .opponent].compactMap { k in
      guard let v = live[k], let b = (k == .opponent ? rivalScore : board),
        b.current != v.num || b.max != v.cap
      else { return nil }
      let side = k == .opponent ? "FEMME" : "YOU"
      return tr(
        "\(side)  数据 \(v.num)/\(v.cap) · 牌面 \(b.text)",
        "\(side)  Live \(v.num)/\(v.cap) · Board \(b.text)")
    }
  }
  var mismatch: Bool { !warnings.isEmpty }
  var noteUntil = Date.distantPast
  var session: Session?
  var progress: A = 0, player: A = 0
  var timer: Timer?
  var lastLocate = Date.distantPast
  var nextConnect = Date.distantPast
  var tried: Int32?
  var level = 0, round = 0
  func start() {
    if timer != nil { return }
    timer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
      self?.refresh()
    }
    refresh()
  }
  func failure(_ e: Error) -> String {
    if case Problem.msg(let s) = e { return s }
    return e.localizedDescription
  }
  func reconnect() {
    guard !busy else { return }
    hud.hide()
    board = nil
    widget = 0
    rival = 0
    rivalWidget = 0
    rivalScore = nil
    session = nil
    live = [:]
    last = nil
    tried = nil
    nextConnect = .distantPast
    lastLocate = .distantPast
    refresh()
  }
  func connect() {
    guard !busy, Date() >= nextConnect else { return }
    nextConnect = Date().addingTimeInterval(3)
    guard let pid = gamePID() else {
      status = tr("请先启动游戏", "Start the game first")
      tried = nil
      return
    }
    guard tried != pid else { return }
    tried = pid
    busy = true
    status = tr("正在核对游戏版本…", "Checking game version…")
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let s = try Session(pid)
        let pair = s.locate()
        DispatchQueue.main.async {
          self.session = s
          self.progress = pair.0
          self.player = pair.1
          self.widget = pair.2
          self.rival = pair.rival
          self.rivalWidget = pair.rivalBoard
          self.lastLocate = Date()
          self.busy = false
          self.refresh()
        }
      } catch {
        DispatchQueue.main.async {
          self.status = self.failure(error)
          self.busy = false
        }
      }
    }
  }
  func refresh() {
    guard let s = session else {
      connect()
      return
    }
    guard s.name(0x37823) == "BCS_PlayerProgressSubsystem" else {
      hud.hide()
      board = nil
      widget = 0
      rival = 0
      rivalWidget = 0
      rivalScore = nil
      session = nil
      tried = nil
      last = nil
      live = [:]
      status = tr("等待游戏", "Waiting for game")
      return
    }
    var data = [Stat: Vitals]()
    for k in Stat.allCases {
      data[k] = s.snapshot(k, k == .opponent ? rival : (k.combat ? player : progress))
    }
    if data[.coins] != nil {
      let r = s.i(progress + 0x270)
      if round != r { last = nil }
      round = r
      level = s.i(progress + 0x24c)
    }
    if !s.boardValid(rivalWidget, rival, true) { data[.opponent] = nil }
    if let c = last, data[c.kind] != c.new { last = nil }
    if data != live { live = data }
    let score = s.score(widget, player)
    let other = s.score(rivalWidget, rival, true)

    if rivalScore != other { rivalScore = other }
    if board != score { board = score }
    if noteUntil != .distantPast && Date() > noteUntil {
      note = tr(
        "修改前建议按 Esc 暂停。数值可能在换局时被游戏重算。",
        "Pause with Esc. The game may recalculate values between rounds.")
      noteUntil = .distantPast
    }
    if overlay && mismatch {
      hud.show(s.pid, warnings.joined(separator: "\n"))
    } else {
      hud.hide()
    }
    let stateText =
      data[.challenge] != nil
      ? tr("已连接  ·  地狱 99 场  ·  改轮数前自动备份", "Connected · 99 Showdowns · Auto-backup before jumps")
      : data[.coins] == nil
        ? tr("等待进入游戏", "Waiting for game")
        : tr("已连接  ·  等级 \(level)", "Connected · Level \(level)")
          + (data[.alcohol] == nil
            ? tr("  ·  等待对战", " · Waiting for battle") : tr("  ·  对战数值可用", " · Battle ready"))
    if status != stateText { status = stateText }
    if !busy
      && (data[.coins] == nil || data[.opponent] == nil || data[.alcohol] == nil
        || !s.boardValid(widget, player))
      && Date().timeIntervalSince(lastLocate)
        > (data[.coins] == nil || data[.opponent] == nil || data[.alcohol] == nil ? 8 : 12)
    {
      busy = true
      lastLocate = Date()
      DispatchQueue.global(qos: .utility).async {
        let pair = s.locate()
        DispatchQueue.main.async {
          self.progress = pair.0
          self.player = pair.1
          self.widget = pair.2
          self.rival = pair.rival
          self.rivalWidget = pair.rivalBoard
          self.busy = false
        }
      }
    }
  }
  func set(_ k: Stat, _ number: Int) {
    noteUntil = Date().addingTimeInterval(6)
    guard let s = session, let old = live[k] else { return }
    do {
      let target = try old.updated(k, number)
      if target == old {
        note = tr("当前已是该数值", "Already at that value.")
        return
      }
      let c = Change(kind: k, old: old, new: target)
      if k == .challenge { _ = try backup(requireChallenge: true) }
      try s.apply(c, rivalBoard: rivalWidget)
      last = c
      note =
        tr(
          "已写入游戏数据 · \(k.title)  \(k == .limit ? old.cap:old.num) → \(number)",
          "Updated · \(k.title)  \(k == .limit ? old.cap:old.num) → \(number)")
        + (k == .life && number > old.cap ? tr("，生命上限同步提高", ". Life cap raised too.") : "")
      if k == .challenge {
        note = tr(
          "已备份 · \(old.num) → \(number) 场，结算以游戏为准",
          "Backed up · Round \(old.num) → \(number). Check the result in game.")
      }
    } catch { note = failure(error) }
    refresh()
  }
  func undo() {
    noteUntil = Date().addingTimeInterval(6)
    guard let c = last, let s = session else { return }
    do {
      try s.apply(c, undo: true, rivalBoard: rivalWidget)
      note = tr("已撤销上次\(c.kind.title)修改", "Undid change to \(c.kind.title)")
      last = nil
    } catch { note = failure(error) }
    refresh()
  }
  func save() {
    noteUntil = Date().addingTimeInterval(6)
    do {
      let f = try backup()
      note = tr("已备份最近落盘的存档  ·  ", "Backed up latest save · ") + f.lastPathComponent
    } catch { note = failure(error) }
  }
}
struct Row: View {
  @ObservedObject var m: Monitor
  let k: Stat
  @State var input = ""
  var item: Vitals? { m.live[k] }
  var mainText: String {
    guard let v = item else { return "—" }
    return k == .limit ? "\(v.cap)" : "\(v.num)"
  }
  var symbol: String {
    switch k {
    case .challenge: return "flag.checkered"
    case .life: return "heart.fill"
    case .coins: return "circle.circle.fill"
    case .opponent: return "person.fill"
    case .alcohol: return "wineglass.fill"
    case .limit: return "gauge.with.dots.needle.67percent"
    }
  }
  var color: Color {
    switch k {
    case .challenge: return .blue
    case .life: return .pink
    case .coins: return .orange
    case .opponent: return .indigo
    case .alcohol: return .purple
    case .limit: return .teal
    }
  }
  var options: [Int] {
    switch k {
    case .challenge: return [98, 99]
    case .life: return [3, 5]
    case .coins: return [500, 999]
    case .opponent: return [0, max(1, (item?.cap ?? 1) - 1)]
    case .alcohol: return [0, 10]
    case .limit: return [30, 60]
    }
  }
  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(color).frame(
        width: 34, height: 34
      ).background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
      VStack(alignment: .leading, spacing: 3) {
        Text(
          k == .challenge
            ? (item == nil
              ? tr("仅限 99 场挑战", "Challenge only")
              : (item?.challenge?.active == true
                ? tr("挑战 · 当前场", "Current round") : tr("挑战 · 下一场", "Next round")))
            : k.title
        ).foregroundStyle(.secondary).font(.system(size: 12))
        HStack(alignment: .firstTextBaseline, spacing: 2) {
          Text(mainText).font(.system(size: 21, weight: .semibold, design: .rounded))
            .monospacedDigit()
          if let v = item, k == .challenge || k == .life || k == .alcohol || k == .opponent {
            Text("/ \(v.cap)").font(.system(size: 13)).foregroundStyle(.secondary)
          }
        }
      }.frame(width: useChinese ? 94 : 120, alignment: .leading)
      Spacer()
      HStack(spacing: 6) {
        ForEach(options, id: \.self) { v in
          Button(k == .opponent && v > 0 ? tr("上限−1", "Max − 1") : "\(v)") { m.set(k, v) }.frame(
            minWidth: 36
          )
          .disabled(
            (k == .alcohol || k == .opponent) && v >= (item?.cap ?? 0)
          ).help(tr("直接将\(k.title)设为 \(v)", "Set \(k.title) to \(v)"))
        }
        TextField(tr("自定", "Custom"), text: $input).textFieldStyle(.roundedBorder).frame(
          width: useChinese ? 67 : 78
        ).onSubmit {
          if let v = Int(input) { m.set(k, v) }
        }
        Button(tr("设定", "Set")) { if let v = Int(input) { m.set(k, v) } }.disabled(
          Int(input) == nil)
      }.disabled(item == nil || m.busy)
    }.padding(.horizontal, 15).frame(height: 68)
  }
}
struct Content: View {
  @StateObject var m = Monitor()
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        VStack(alignment: .leading, spacing: 6) {
          Text(tr("酒鬼女神的酒诡", "Pukey Goddess Shot Trick")).font(.system(size: 21, weight: .bold))
          HStack(spacing: 6) {
            Circle().fill(m.live.isEmpty ? Color.orange : .green).frame(width: 8, height: 8)
            Text(m.status).font(.system(size: 12)).foregroundStyle(.secondary)
          }
        }
        Spacer()
        Button {
          m.pin.toggle()
          NSApp.windows.first(where: { $0.title == tr("酒诡修改器", "Goddess Trainer") })?.level =
            m.pin ? .floating : .normal
        } label: {
          Image(systemName: m.pin ? "pin.fill" : "pin")
        }.help(tr("窗口置顶", "Keep on top"))
        Button(tr("重连", "Reconnect")) { m.reconnect() }.disabled(m.busy)
      }.padding(.bottom, 2)
      VStack(spacing: 0) {
        ForEach(
          Stat.allCases.filter { $0 != .life || m.live[.challenge] == nil || m.live[.life] != nil },
          id: \.self
        ) { k in
          if k != .life && !(k == .alcohol && m.live[.life] == nil && m.live[.challenge] != nil) {
            Divider().padding(.horizontal, 14)
          }
          Row(m: m, k: k)
        }
      }.background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 15))
      if m.live[.alcohol] != nil || m.live[.opponent] != nil {
        VStack(alignment: .leading, spacing: 5) {
          HStack {
            Text(tr("游戏记分牌", "Scoreboard")).bold()
            Spacer()
            Text("YOU  " + (m.board?.text ?? tr("未读取", "N/A")))
            Spacer()
            Text("FEMME  " + (m.rivalScore?.text ?? tr("未读取", "N/A")))
          }.monospacedDigit()
          HStack {
            Text(
              m.mismatch
                ? tr("牌面与战斗数据不同，结算未验证", "Values differ. Outcome unverified.")
                : (m.board == nil || m.rivalScore == nil
                  ? tr("部分记分牌暂时无法核对", "Some scores unavailable.")
                  : tr("双方读数均与牌面一致", "Both scores match."))
            ).font(.caption)
            Spacer()
            Toggle(tr("不一致时浮窗提示", "Show overlay on mismatch"), isOn: $m.overlay).toggleStyle(
              .switch
            ).controlSize(.small).font(
              .caption)
          }
        }.padding(10).background(
          (m.mismatch ? Color.orange : Color.secondary).opacity(0.09),
          in: RoundedRectangle(cornerRadius: 9))
      }
      HStack {
        Text(m.note).font(.system(size: 12)).lineLimit(2).fixedSize(
          horizontal: false, vertical: true)
        Spacer()
        Button(tr("撤销一次", "Undo")) { m.undo() }.disabled(m.last == nil || m.busy).help(
          tr("仅在该项尚未发生变化时可撤销", "Available until the value changes."))
      }.frame(height: 36)
      Divider()
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text(tr("结局分支备份", "Save backups")).font(.headline)
          Text(
            tr("保存最近一次自动存档，不含未保存的战斗。", "Copies the latest autosave. Unsaved battles are excluded.")
          ).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Button {
          NSWorkspace.shared.open(
            FileManager.default.fileExists(atPath: backups.path)
              ? backups : home.appendingPathComponent("Documents"))
        } label: {
          Image(systemName: "folder")
        }.help(tr("打开备份目录", "Open backups"))
        Button(tr("备份存档", "Back up")) { m.save() }
      }
    }.padding(20).frame(width: useChinese ? 476 : 570).onAppear { m.start() }
  }
}
final class Delegate: NSObject, NSApplicationDelegate {
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
@main struct Trainer: App {
  init() {
    if CommandLine.arguments.contains("--check") {
      do {
        guard let pid = gamePID() else {
          print("Game offline")
          exit(2)
        }
        let s = try Session(pid)
        let (a, b, w, r, rw) = s.locate()
        print("FEMME", s.score(rw, r, true)?.text ?? "unavailable")
        print("YOU", s.score(w, b)?.text ?? "unavailable")
        for k in Stat.allCases {
          guard let state = s.snapshot(k, k == .opponent ? r : (k.combat ? b : a)) else {
            print(k.title, "unavailable")
            continue
          }
          if k == .challenge {
            print(
              "challenge fields", s.challengeFields(a), "active", state.challenge?.active == true)
          }
          print(k.title, state.num, state.cap)
        }
        print("Done, read only")
        exit(0)
      } catch {
        print(error)
        exit(1)
      }
    }
  }
  @NSApplicationDelegateAdaptor(Delegate.self) var delegate
  var body: some Scene {
    Window(tr("酒诡修改器", "Goddess Trainer"), id: "main") { Content() }.windowResizability(
      .contentSize)
  }
}

final class ScorePanel {
  private var panel: NSPanel?
  private var label: NSTextField?
  func hide() { panel?.orderOut(nil) }
  func show(_ pid: Int32, _ message: String) {
    guard let front = NSWorkspace.shared.frontmostApplication?.processIdentifier,
      front == pid || front == ProcessInfo.processInfo.processIdentifier,
      let screen = NSScreen.screens.first,
      let list = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
      let g = list.compactMap({ w -> CGRect? in
        guard w["kCGWindowOwnerPID"] as? Int32 == pid,
          let bounds = w["kCGWindowBounds"] as? [String: Any],
          let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary), rect.width > 480,
          rect.height > 300
        else { return nil }
        return rect
      }).max(by: { $0.width * $0.height < $1.width * $1.height })
    else {
      hide()
      return
    }
    if panel == nil {
      let p = NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 330, height: 56),
        styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
      p.hidesOnDeactivate = false
      p.isOpaque = false
      p.backgroundColor = .clear
      p.level = .floating
      p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
      p.ignoresMouseEvents = true
      let view = NSView(frame: p.frame)
      view.wantsLayer = true
      view.layer?.backgroundColor = NSColor(white: 0.07, alpha: 0.91).cgColor
      view.layer?.cornerRadius = 10
      let l = NSTextField(labelWithString: "")
      l.frame = NSRect(x: 8, y: 5, width: 314, height: 46)
      l.maximumNumberOfLines = 2
      l.alignment = .center
      l.textColor = .white
      l.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
      view.addSubview(l)
      p.contentView = view
      label = l
      panel = p
    }
    label?.stringValue = message
    panel?.setFrameOrigin(NSPoint(x: g.maxX - 350, y: screen.frame.maxY - g.minY - 154))
    if panel?.isVisible != true { panel?.orderFrontRegardless() }
  }
}
