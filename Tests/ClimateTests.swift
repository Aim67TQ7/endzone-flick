import UIKit
@main struct Regression {
 @MainActor static func main() async throws {
  let g = GameModel()
  precondition(g.field == .dome)
  g.selectMode(.flick)
  g.choose(.sunset)
  g.equip(Gear.balls[1],isBall:true)
  precondition(g.ball=="classic")
  func shoot(_ dx:Double,_ dy:Double) async throws {
   g.kick(dx:dx,dy:dy,predictedX:dx,predictedY:dy,width:390)
   for _ in 0..<60 {
    if g.result != nil {return}
    try await Task.sleep(nanoseconds:50000000)
   }
   fatalError("timeout")
  }
  let initial = g.challenge
  let shot = initial.coinShot(drag:g.field.drag)
  try await shoot(shot.yaw*390/initial.swipeSensitivity,-(shot.speed-13.5)*390*0.76/15.2)
  precondition(g.score==3 && g.coins==1 && g.best==3)
  g.advance()
  precondition(g.challenge.spot != initial.spot && g.level==2 && g.attempts==3)
  for remaining in [2,1,0] {
   let old = g.challenge.spot
   try await shoot(240,-160)
   precondition(g.attempts==remaining)
   g.advance()
   precondition(old == g.challenge.spot)
  }
  precondition(g.gameOver)
  g.restart()
  precondition(g.level==1 && g.score==0 && g.attempts==3 && !g.busy)
  UserDefaults.standard.set(8,forKey:"coins")
  let shop=GameModel()
  shop.equip(Gear.balls[1],isBall:true)
  shop.equip(Gear.shoes[1],isBall:false)
  let saved=GameModel()
  precondition(saved.coins==0 && saved.best==3 && saved.ball=="white" && saved.shoeBonus==0.8)
  for f in Field.allCases {
   saved.choose(f)
   precondition(saved.field == f)
   saved.kick(dx:0,dy:-200,predictedX:0,predictedY:-270,width:390)
   saved.choose(f == .rain ? .dome : .rain)
   precondition(saved.field == f && saved.flight?.drag == f.drag && saved.flight?.wind == f.challenge(1).wind)
   saved.restart()
   precondition(saved.ball=="white" && saved.shoeBonus==0.8)
  }
  precondition(saved.field == .dome)
  saved.selectMode(.timing)
  precondition(GameModel().mode == .timing)
  saved.kick(dx:0,dy:-100,predictedX:0,predictedY:-100,width:390)
  precondition(!saved.busy)
  saved.timedKick(TimingAim(horizontal:1,vertical:0))
  precondition(!saved.busy && saved.lockedDirection == 1)
  saved.timedKick(TimingAim(horizontal:0,vertical:0))
  saved.selectMode(.flick)
  precondition(saved.mode == .timing)
  try await Task.sleep(nanoseconds:2400000000)
  precondition(saved.run.misses == 1)
  saved.advance()
  saved.selectMode(.flick)
  precondition(saved.run.misses == 1 && saved.attempts == 2)
  saved.selectMode(.timing)
  precondition(saved.lockedDirection == nil)
  saved.timedKick(TimingAim(horizontal:0,vertical:-1))
  saved.timedKick(TimingAim(horizontal:1,vertical:0))
  try await Task.sleep(nanoseconds:2400000000)
  saved.advance()
  saved.selectMode(.flick)
  precondition(saved.score == 2 && saved.run.kick == 2 && saved.run.misses == 1)
  print("PASS mode switching, timing, score and attempts")
  print("PASS field order, weather, in-flight lock and equipment retention")
  print("PASS scoring, coin, progression, three misses, replay, shop, persistence")
 }
}
