import CryptoKit
import Foundation

let home = FileManager.default.homeDirectoryForCurrentUser
let root = home.appendingPathComponent(
  "Applications/Sikarugir/PUKEY GODDESS SHOT TRICK.app/Contents/SharedSupport")
let gamePath =
  "Program Files (x86)/Steam/steamapps/common/PUKEY_GODDESS_SHOT_TRICK/PUKEY_GODDESS_SHOT_TRICK/Binaries/Win64/PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe"
func shell(_ cmd: String, _ args: [String]) -> String {
  let p = Process()
  let pipe = Pipe()
  p.executableURL = URL(fileURLWithPath: cmd)
  p.arguments = args
  p.standardOutput = pipe
  do { try p.run() } catch { return "" }
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit()
  return String(decoding: data, as: UTF8.self)
}
func gamePID() -> Int32? {
  let end = "C:\\" + gamePath.replacingOccurrences(of: "/", with: "\\")
  let rows = shell("/bin/ps", ["-axo", "pid=,comm="]).split(separator: "\n").compactMap {
    s -> Int32? in
    let row = s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
    guard row.count == 2, row[1] == end else { return nil }
    return Int32(row[0])
  }
  return rows.count == 1 ? rows.first : nil
}
enum Problem: Error { case msg(String) }
typealias A = UInt64
class Session {
  let pid: Int32
  var task: mach_port_t = 0
  init(_ p: Int32) throws {
    pid = p
    let exe = root.appendingPathComponent("prefix/drive_c/" + gamePath)
    guard let data = try? Data(contentsOf: exe, options: .mappedIfSafe),
      SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined()
        == "9c657b7870bdf0cb08d55b69c1507cf6adcf12938b225bd1109d7616cc5aa082"
    else { throw Problem.msg(tr("游戏版本不同，已停止连接", "Unsupported game build. Disconnected.")) }
    guard gamePID() == p, task_for_pid(mach_task_self_, p, &task) == 0 else {
      throw Problem.msg(tr("请允许 macOS 调试授权后重连", "Allow debugger access in macOS, then reconnect."))
    }
    guard name(0x37823) == "BCS_PlayerProgressSubsystem", name(0x37881) == "BCS_SaveGame" else {
      throw Problem.msg(
        tr("尚未识别游戏，请进入主菜单后重连", "Game not ready. Reach the main menu and reconnect."))
    }
  }
  deinit { if task != 0 { mach_port_deallocate(mach_task_self_, task) } }
  func read(_ a: A, _ n: Int) -> Data {
    guard a > 65535, a < 0x8000_0000_0000, n > 0, n <= 2_097_152 else { return Data() }
    var buf = Data(count: n)
    var size: A = 0
    let ok = buf.withUnsafeMutableBytes {
      mach_vm_read_overwrite(task, a, A(n), A(UInt(bitPattern: $0.baseAddress!)), &size)
    }
    return ok == 0 && size == n ? buf : Data()
  }
  func q(_ a: A) -> A {
    let d = read(a, 8)
    return d.count == 8 ? d.withUnsafeBytes { $0.loadUnaligned(as: A.self) } : 0
  }
  func i(_ a: A) -> Int {
    let d = read(a, 4)
    return d.count == 4 ? d.withUnsafeBytes { Int($0.loadUnaligned(as: Int32.self)) } : Int.min
  }
  func name(_ id: Int) -> String {
    guard id > 0, id < 0x400000 else { return "" }
    let b = q(0x1_4884_db10 + A(id >> 16) * 8)
    guard b > 0, b < 0x8000_0000_0000 else { return "" }
    let x = b + A(id & 65535) * 2
    let l = (i(x) & 65535) >> 6
    guard l > 0, l < 100 else { return "" }
    return String(decoding: read(x + 2, l), as: UTF8.self)
  }
  func obj(_ a: A) -> String {
    guard a < 0x8000_0000_0000 else { return "" }
    return name(i(a + 24))
  }
  func props(_ c: A) -> [Int: String] {
    var x = q(c + 80)
    var out = [Int: String]()
    for _ in 0..<160 {
      guard x > 65535, x < 0x8000_0000_0000 else { break }
      out[i(x + 68)] = name(i(x + 32))
      x = q(x + 24)
    }
    return out
  }
}
extension Session {
  func findObjects() -> ([A], [A], [A]) {
    var boards = [A]()
    var addr: A = 0x7000_0000_0000
    var prog = [A]()
    var actors = [A]()
    while addr < 0x7ff0_0000_0000 {
      var size: A = 0
      var info = vm_region_basic_info_data_64_t()
      var count = mach_msg_type_number_t(MemoryLayout<vm_region_basic_info_data_64_t>.size / 4)
      var objport: mach_port_t = 0
      let kr = withUnsafeMutablePointer(to: &info) { ptr in
        ptr.withMemoryRebound(to: Int32.self, capacity: Int(count)) {
          mach_vm_region(task, &addr, &size, VM_REGION_BASIC_INFO_64, $0, &count, &objport)
        }
      }
      if objport != 0 { mach_port_deallocate(mach_task_self_, objport) }
      if kr != 0 || size == 0 || addr >= 0x7ff0_0000_0000 { break }
      defer { addr += size }
      guard info.protection == 3, size >= 512, size <= 0x4000000 else { continue }
      for base in stride(from: addr, to: addr + size, by: 1_048_576) {
        let d = read(base, Int(min(addr + size - base, 1_048_576)))
        d.withUnsafeBytes { ptr in
          for j in stride(from: 0, to: ptr.count, by: 16) {
            let v = ptr.loadUnaligned(fromByteOffset: j, as: A.self)
            if v == 0x1_4790_b3c0 { prog.append(base + A(j)) }
            if v == 0x1_473c_6188 { boards.append(base + A(j)) }
            if v == 0x1_478c_05b8 { actors.append(base + A(j)) }
          }
        }
      }
    }
    return (prog, actors, boards)
  }
}
let useChinese: Bool = {
  switch UserDefaults.standard.string(forKey: "trainerLanguage") {
  case "en": return false
  case "zh": return true
  default: return Locale.preferredLanguages.first?.hasPrefix("zh") == true
  }
}()
func tr(_ chinese: String, _ english: String) -> String {
  useChinese ? chinese : english
}
enum Stat: String, CaseIterable {
  case life = "生命"
  case alcohol = "我的醉酒度"
  case opponent = "对手醉酒度"
  case coins = "金币"
  case challenge = "挑战轮数"
  case limit = "酒量上限"
  var title: String {
    if useChinese { return rawValue }
    switch self {
    case .life: return "Lives"
    case .alcohol: return "Your drink level"
    case .opponent: return "Rival drink level"
    case .coins: return "Coins"
    case .challenge: return "Challenge round"
    case .limit: return "Drink limit"
    }
  }
  var combat: Bool { self == .opponent || self == .alcohol || self == .limit }
  var range: ClosedRange<Int> {
    switch self {
    case .life, .challenge: return 1...99
    case .coins: return 0...999999
    case .alcohol, .opponent: return 0...999
    case .limit: return 1...999
    }
  }
}
struct Challenge: Equatable {
  let save: A
  let battle: A
  let internalRound: Int
  let cleared: Int
  let active: Bool
  static func number(level: Int, wins: Int, battleRound: Int) -> Int? {
    guard level == 5, (0..<99).contains(wins), battleRound == 0 || battleRound == wins + 1 else {
      return nil
    }
    return wins + 1
  }
  func counters(_ number: Int) -> (wins: Int, battleRound: Int) {
    (number - 1, active ? number : 0)
  }
}
struct Vitals: Equatable {
  var base: A
  var id: Int
  var owner: A
  var num: Int
  var cap: Int
  var challenge: Challenge? = nil
  var percent: UInt32 = 0
  func updated(_ k: Stat, _ value: Int) throws -> Vitals {
    guard k.range.contains(value) else {
      throw Problem.msg(
        tr(
          "请输入 \(k.range.lowerBound) 到 \(k.range.upperBound) 之间的整数",
          "Enter a whole number from \(k.range.lowerBound) to \(k.range.upperBound)."))
    }
    var t = self
    switch k {
    case .life:
      t.num = value
      t.cap = max(cap, value)
    case .challenge:
      guard challenge != nil else {
        throw Problem.msg(tr("仅限地狱 99 场挑战", "Available only in 99 Showdowns in Hell."))
      }
      t.num = value
    case .coins: t.num = value
    case .alcohol, .opponent: t.num = value
    case .limit: t.cap = value
    }
    if k.combat {
      guard t.num < t.cap else {
        throw Problem.msg(tr("醉酒度必须低于酒量上限", "Drink level must stay below the limit."))
      }
      t.percent = (Float(t.num) / Float(t.cap)).bitPattern
    }
    return t
  }
}
struct Change {
  let kind: Stat
  let old: Vitals
  let new: Vitals
}
extension Session {
  func valid(_ a: A, _ combat: Bool, _ rival: Bool = false) -> Bool {
    guard a >= 0x7000_0000_0000, a < 0x7ff0_0000_0000,
      q(a) == (combat ? 0x1_478c_05b8 : 0x1_4790_b3c0), i(a + 8) & 0x18031 == 0, i(a + 12) > 0
    else { return false }
    let owner = q(a + 32)
    let c = q(a + 16)
    guard owner >= 0x7000_0000_0000, owner < 0x7ff0_0000_0000, c >= 0x7000_0000_0000,
      c < 0x7ff0_0000_0000
    else { return false }
    if combat {
      let cls = q(owner + 16)
      guard cls >= 0x7000_0000_0000, cls < 0x7ff0_0000_0000 else { return false }
      return obj(c) == "BCS_DrinkerStatusComponent" && obj(a) == "DrinkerStatus"
        && obj(owner) == (rival ? "BP_BT0000_C" : "BP_PL0000_C")
        && obj(q(cls + 64)) == (rival ? "BCS_Drinker_Bartender" : "BCS_Drinker_Player")
        && i(owner + 8) & 0x18031 == 0
    }
    return obj(c) == "BCS_PlayerProgressSubsystem" && obj(a) == "BCS_PlayerProgressSubsystem"
      && obj(owner) == "GameInstance"
  }
  func fieldsOK(_ a: A, _ combat: Bool, _ rival: Bool = false) -> Bool {
    guard valid(a, combat, rival) else { return false }
    let fields = props(q(a + 16))
    return combat
      ? fields[0x124] == "AlcoholCurrent" && fields[0x12c] == "AlcoholMax"
        && fields[0x130] == "AlcoholCurrentPercent"
      : fields[0x244] == "CurrentLP" && fields[0x248] == "CurrentMaxLP"
        && fields[0x238] == "CurrentCoins"
  }
  func locate() -> (A, A, A, rival: A, rivalBoard: A) {
    let (progress, actors, boards) = findObjects()
    let g = progress.filter { fieldsOK($0, false) }
    let p = actors.filter { fieldsOK($0, true) }
    let a = p.count == 1 ? p[0] : 0
    let bound = boards.filter { boardValid($0, a) }
    let rivals = actors.filter { fieldsOK($0, true, true) }
    let matches = boards.filter { w in rivals.contains { boardValid(w, $0, true) } }
    let w = matches.count == 1 ? matches[0] : 0
    return (
      g.count == 1 ? g[0] : 0, a, bound.count == 1 ? bound[0] : 0, w == 0 ? 0 : q(w + 0x388), w
    )
  }
  func challengeFields(_ p: A) -> Bool {
    let f = props(q(p + 16))
    guard f[0x19c] == "CurrentGameLevel", f[0x274] == "CurrentLevelWinCount",
      f[0x3d8] == "SaveData",
      f[0x3e0] == "NormalSaveData", f[0x3e8] == "ChallengeSaveData"
    else { return false }
    let g = props(q(q(p + 0x3e8) + 16))
    return g[0x30] == "GameLevel" && g[0x34] == "LevelWinCount" && g[0x3c] == "ChallengeBattleRound"
  }
  func snapshot(_ k: Stat, _ a: A) -> Vitals? {
    guard valid(a, k.combat, k == .opponent) else { return nil }
    var t = Vitals(base: a, id: i(a + 12), owner: q(a + 32), num: 0, cap: 0)
    switch k {
    case .life:
      t.num = i(a + 0x244)
      t.cap = i(a + 0x248)
    case .challenge:
      let save = q(a + 0x3e8)
      let battle = q(a + 0x1c0)
      let current = i(a + 0x1dc)
      guard
        let number = Challenge.number(
          level: i(a + 0x19c), wins: i(a + 0x274), battleRound: current),
        save > 0x7000_0000_0000, save < 0x7ff0_0000_0000, save == q(a + 0x3d8),
        save != q(a + 0x3e0),
        obj(save) == "BCS_SaveGame", i(save + 0x30) == 5
      else { return nil }
      if current != 0 {
        guard battle > 0x7000_0000_0000, battle < 0x7ff0_0000_0000, obj(battle) == "BCS_SaveGame",
          i(battle + 0x30) == 5, (1...99).contains(i(battle + 0x3c)),
          i(battle + 0x3c) == i(battle + 0x34) + 1
        else { return nil }
      }
      t.num = number
      t.cap = 99
      t.challenge = Challenge(
        save: save, battle: battle, internalRound: i(a + 0x26c), cleared: i(a + 0x270),
        active: current != 0)
    case .coins: t.num = i(a + 0x238)
    case .alcohol, .opponent, .limit:
      t.num = i(a + 0x124)
      t.cap = i(a + 0x12c)
      t.percent = UInt32(truncatingIfNeeded: i(a + 0x130))
    }
    guard (0...9_999_999).contains(t.num), (0...99999).contains(t.cap), k == .coins || t.cap > 0
    else { return nil }
    return t
  }
  func apply(_ change: Change, undo: Bool = false, rivalBoard: A = 0) throws {
    let k = change.kind
    let old = undo ? change.new : change.old
    let new = undo ? change.old : change.new
    let a = old.base
    guard old.id == new.id, old.base == new.base, old.owner == new.owner, gamePID() == pid,
      k != .opponent || boardValid(rivalBoard, a, true), fieldsOK(a, k.combat, k == .opponent),
      k != .challenge || challengeFields(a), snapshot(k, a) == old
    else { throw Problem.msg(tr("游戏状态已变化，操作已取消", "Game state changed. Update cancelled.")) }
    if k.combat && (i(a + 0x120) & 255 != 0 || old.num >= old.cap) {
      throw Problem.msg(tr("当前已进入结算，不能修改", "Scoring in progress. Changes are disabled."))
    }
    func put(_ offset: A, _ data: [UInt32]) throws {
      let result = data.withUnsafeBytes { raw in
        mach_vm_write(
          task, a + offset, vm_offset_t(UInt(bitPattern: raw.baseAddress!)),
          mach_msg_type_number_t(raw.count))
      }
      if result != 0 { throw Problem.msg(tr("写入失败，请重新连接", "Write failed. Please reconnect.")) }
    }
    switch k {
    case .challenge:
      guard let context = old.challenge, context == new.challenge, (1...99).contains(new.num) else {
        throw Problem.msg(tr("挑战状态已变化", "Challenge state changed."))
      }
      let target = context.counters(new.num)
      let before = context.counters(old.num)
      // Only live progress. Leave the retry snapshot and disk saves to the game.
      if context.active {
        try put(0x1dc, [UInt32(target.battleRound)])
      }
      do {
        guard i(a + 0x1dc) == target.battleRound, i(a + 0x274) == before.wins,
          q(a + 0x3d8) == context.save, i(a + 0x19c) == 5, q(a + 0x1c0) == context.battle
        else { throw Problem.msg(tr("已切换场次，请暂停后重试", "Round changed. Pause and try again.")) }
        try put(0x274, [UInt32(target.wins)])
      } catch {
        if context.active && valid(a, false) && q(a + 0x3d8) == context.save
          && q(a + 0x1c0) == context.battle && i(a + 0x1dc) == target.battleRound
          && i(a + 0x274) == before.wins
        {
          try put(0x1dc, [UInt32(before.battleRound)])
        }
        throw error
      }
    case .life: try put(0x244, [UInt32(new.num), UInt32(new.cap)])
    case .coins: try put(0x238, [UInt32(new.num)])
    case .alcohol, .opponent:
      try put(0x124, [UInt32(new.num)])
      if i(a + 0x124) == new.num && i(a + 0x12c) == new.cap && valid(a, true, k == .opponent) {
        try put(0x130, [new.percent])
      }
    case .limit: try put(0x12c, [UInt32(new.cap), new.percent])
    }
    guard snapshot(k, a) == new else {
      throw Problem.msg(
        tr("读回值有变化，请看实时数值并暂停后重试", "Value changed. Check the live value and retry while paused."))
    }
  }
}

struct Score: Equatable {
  let current: Int
  let max: Int
  var text: String { "\(current) / \(max)" }
}
extension Session {
  func boardValid(_ w: A, _ a: A, _ rival: Bool = false) -> Bool {
    guard a != 0, w > 0, w < 0x7ff0_0000_0000, q(w) == 0x1_473c_6188, i(w + 8) & 0x18031 == 0,
      obj(w) == (rival ? "Score_Fam" : "Score_Player"),
      obj(q(w + 16)) == "WB_MainGame_Board_Score_C",
      q(w + 0x388) == a, valid(a, true, rival)
    else { return false }
    let listeners = q(a + 0xe0)
    let count = i(a + 0xe8)
    guard listeners > 0, listeners < 0x7ff0_0000_0000, (1...24).contains(count) else {
      return false
    }
    return (0..<count).contains { j in
      i(listeners + A(j * 16)) == i(w + 12)
        && name(i(listeners + A(j * 16 + 8))) == "OnUpdatedAlcoholMax_Event"
    }
  }
  // Read the score text only. Never overwrite Unreal's shared text objects.
  func score(_ w: A, _ a: A, _ rival: Bool = false) -> Score? {
    guard boardValid(w, a, rival) else { return nil }
    func value(_ offset: A, _ id: String) -> Int? {
      let b = q(w + offset)
      guard obj(b) == id, obj(q(b + 16)) == "TextBlock" else { return nil }
      let t = q(b + 416)
      guard t > 65535, t < 0x7ff0_0000_0000 else { return nil }
      let n = i(t + 32)
      guard (2...7).contains(n),
        let text = String(data: read(q(t + 24), 2 * (n - 1)), encoding: .utf16LittleEndian)
      else { return nil }
      return Int(text)
    }
    guard let current = value(0x330, "TextBlock_Score"), let max = value(0x340, "TextBlock_MAX"),
      max > 0
    else { return nil }
    return Score(current: current, max: max)
  }
}
