import Foundation

@main struct Tests {
  static func main() throws {
    if let i = CommandLine.arguments.firstIndex(of: "-trainerLanguage") {
      let zh = CommandLine.arguments[i + 1] == "zh"
      precondition(useChinese == zh)
      precondition(Stat.life.title == (zh ? "生命" : "Lives"))
      precondition(Stat.challenge.title == (zh ? "挑战轮数" : "Challenge round"))
      precondition(Set(Stat.allCases.map { $0.title }).count == Stat.allCases.count)
      print("PASS language", zh ? "zh" : "en")
    }
    let base = Vitals(base: 123, id: 1, owner: 2, num: 2, cap: 2)
    let raised = try base.updated(.life, 3)
    precondition(raised.num == 3 && raised.cap == 3)
    let reduced = try raised.updated(.life, 1)
    precondition(reduced.num == 1 && reduced.cap == 3)
    let cash = try base.updated(.coins, 999)
    precondition(cash.num == 999)
    let combat = Vitals(base: 123, id: 1, owner: 2, num: 11, cap: 15)
    let sober = try combat.updated(.alcohol, 0)
    let ten = try combat.updated(.alcohol, 10)
    let big = try combat.updated(.limit, 30)
    precondition(
      sober.num == 0 && sober.percent == 0 && ten.cap == 15
        && Float(bitPattern: ten.percent) == Float(10) / 15 && big.num == 11 && big.cap == 30)
    let rival = Vitals(base: 321, id: 2, owner: 3, num: 0, cap: 78)
    let near = try rival.updated(.opponent, 77)
    precondition(
      near.num == 77 && near.cap == 78 && near.owner == 3
        && Float(bitPattern: near.percent) == Float(77) / 78)
    let clear = try near.updated(.opponent, 0)
    precondition(clear == rival && (try? rival.updated(.opponent, 78)) == nil)
    for (k, v) in [
      (Stat.opponent, -1), (.opponent, 15), (.life, 0), (.life, 100), (.coins, -1),
      (.coins, 1_000_000), (.limit, 11), (.alcohol, 15), (.alcohol, -1),
    ] {
      precondition((try? combat.updated(k, v)) == nil)
    }
    let c = Change(kind: .alcohol, old: combat, new: ten)
    precondition(c.old == combat && c.new == ten && c.old != c.new)
    for active in [false, true] {
      let challenge = Challenge(save: 1, battle: 2, internalRound: 4, cleared: 3, active: active)
      let start = Vitals(base: 3, id: 1, owner: 2, num: 35, cap: 99, challenge: challenge)
      for n in 1...99 {
        let next = try start.updated(.challenge, n)
        let counters = challenge.counters(next.num)
        precondition(counters.wins == n - 1 && counters.battleRound == (active ? n : 0))
        precondition(
          Challenge.number(level: 5, wins: counters.wins, battleRound: counters.battleRound) == n)
        let restored = try next.updated(.challenge, 35)
        precondition(restored == start)
      }
      for invalid in [0, 100, -1] { precondition((try? start.updated(.challenge, invalid)) == nil) }
    }
    precondition(Challenge.number(level: 4, wins: 3, battleRound: 0) == nil)
    precondition(Challenge.number(level: 5, wins: 33, battleRound: 35) == nil)
    precondition(Challenge.number(level: 5, wins: 99, battleRound: 0) == nil)
    precondition((try? base.updated(.challenge, 99)) == nil)
    print(
      "PASS 1...99, intermission, battle, mode guards, opponent, life, limits, coins, percent, undo state and boundaries"
    )
  }
}
