import Foundation

var count = 0
func check(_ condition: @autoclosure () -> Bool, _ label: String) {
    guard condition() else { fatalError("FAIL: " + label) }
    count += 1
}
let first = Challenge.level(1)
check(first.yards == 20 && first.wind == 0, "first level")
check(Challenge.level(2).offset < 0 && Challenge.level(3).offset > 0, "alternating angles")
check(Challenge.level(100).yards == 57, "distance ceiling")
check(KickFlight.flick(dx: 0, dy: 20, predictedX: 0, predictedY: 30, width: 390, shoeBonus: 0) == nil, "down swipe rejected")
let low = KickFlight.flick(dx: 0, dy: -30, predictedX: 0, predictedY: -40, width: 390, shoeBonus: 0)!
let high = KickFlight.flick(dx: 0, dy: -230, predictedX: 0, predictedY: -300, width: 390, shoeBonus: 0)!
check(low.speed < high.speed, "swipe power")
check(KickFlight(speed: 9, yaw: 0, wind: 0).result(first) == .short, "short kick")
check(KickFlight(speed: 22, yaw: -0.35, wind: 0).result(first) == .left, "wide left")
check(KickFlight(speed: 22, yaw: 0.35, wind: 0).result(first) == .right, "wide right")
check(KickFlight(speed: 22, yaw: 0, wind: 0).result(first).isGood, "good kick")
check(KickFlight(speed: 22, yaw: 0, wind: 10).position(at: 2).x > 0, "crosswind direction")
let coin = (150...280).map { Double($0)/10 }.contains { KickFlight(speed: $0, yaw: atan2(first.coinX,first.distance), wind: 0).result(first).hasCoin }
check(coin, "coin is reachable")
for lvl in 1...40 {
    let c = Challenge.level(lvl)
    let possible = stride(from: 13.5, through: 28.7, by: 0.2).contains { speed in
        stride(from: -0.65, through: 0.65, by: 0.01).contains { yaw in
            KickFlight(speed: speed, yaw: yaw, wind: c.wind).result(c).isGood
        }
    }
    check(possible, "level \(lvl) beatable with starter gear")
}
print("PASS: \(count) physics/progression checks")
for field in Field.allCases {
    for level in 1...100 {
        let c = field.challenge(level)
        let possible = stride(from: -0.65, through: 0.65, by: 0.005).contains { yaw in
            KickFlight(speed:28.7,yaw:yaw,wind:c.wind,drag:field.drag).result(c).isGood
        }
        check(possible, "\(field.name) level \(level)")
        let shot = KickFlight(speed:25,yaw:0.15,wind:c.wind,drag:field.drag)
        check(abs(shot.position(at:shot.crossingTime(c)).z-c.distance)<0.0001,"goal plane")
        check(abs(shot.position(at:shot.landingTime).y-0.09)<0.0001,"landing")
        if field == .dome || field == .neon { check(c.wind==0,"indoor wind") }
    }
}
print("PASS: \(count) total checks including all five fields")
for field in Field.allCases {
    for level in 1...84 {
        var c = field.challenge(level)
        check(c.supportDepth > c.distance && abs(c.distance-c.goalLine-9.144)<0.00001,"end zone depth")
        for spot in Challenge.spots.indices {
            c.spot = spot
            check(abs(c.coinX-c.offset)+c.coinRadius<2.77 && c.coinY-c.coinRadius>3.05 && c.coinY+c.coinRadius<10.7,"inside uprights")
            let edge = c.coinX+c.coinRadius+c.ballRadius
            check(c.touchesCoin(x:edge,y:c.coinY) && !c.touchesCoin(x:edge+0.01,y:c.coinY),"contact boundary")
            var lo=13.5, hi=28.7
            var hit=false
            for _ in 0..<13 {
                var a = -0.65, b = 0.65
                let speed = (lo+hi)/2
                for _ in 0..<12 {
                    let f = KickFlight(speed:speed,yaw:(a+b)/2,wind:c.wind,drag:field.drag)
                    if f.position(at:f.crossingTime(c)).x < c.coinX { a=f.yaw } else { b=f.yaw }
                }
                let f = KickFlight(speed:speed,yaw:(a+b)/2,wind:c.wind,drag:field.drag)
                if f.result(c).hasCoin { hit=true; break }
                if f.position(at:f.crossingTime(c)).y < c.coinY { lo=speed } else { hi=speed }
            }
            check(hit,"coin \(spot), \(field.name) level \(level)")
        }
    }
}
print("PASS: \(count) checks including coin contact and end zones")
var run = RunScore()
let good = KickResult.good(coin:false)
for index in 1...10 {
    if index == 2 { run.record(.short) }
    if index == 3 { run.record(.left); run.record(.right) }
    run.record(good)
    check(run.awarded == (index == 2 ? 2 : index == 3 ? 1 : 3),"attempt score")
    if index < 10 { run.next() }
}
check(run.qualified && run.points==27 && run.misses==3,"qualifies")
run.next()
check(run.kick==1 && run.total==27 && run.points==0 && run.misses==0 && run.round==2,"carry total only")
for i in 1...5 {
    run.record(.short)
    if i < 5 {run.record(good);run.next()}
}
check(run.ended && run.misses==5 && run.failedHere==1,"five total")
var loss=RunScore()
for _ in 1...3 {loss.record(.left)}
check(loss.ended && loss.misses==3,"three on one kick")
var perfect=RunScore()
for _ in 1...50 {perfect.record(good); perfect.next()}
check(perfect.total==150 && perfect.round==6,"full cycle")
for field in Field.allCases {
    for level in 1...18 {
        var c = field.challenge(level)
        for spot in Challenge.spots.indices {
            c.spot=spot
            let shot=c.coinShot(drag:field.drag)
            for width in [320.0,390.0,430.0] {
                for bonus in [0.0,1.6] {
                    let dx=(shot.yaw*width/c.swipeSensitivity).rounded()
                    let dy = -((shot.speed-13.5-bonus)*width*0.76/15.2).rounded()
                    let f=c.swipe(dx:dx,dy:dy,width:width,bonus:bonus,drag:field.drag)
                    let input = c.swipe(dx:dx+4,dy:dy-4,width:width,bonus:bonus,drag:field.drag)!
                    check(abs(input.yaw-(dx+4)/width*c.swipeSensitivity)<1e-8 && abs(input.speed-(13.5+min(1,(4-dy)/(width*0.76))*15.2+bonus))<1e-8,"no correction near coin")
                    check(f?.result(c).hasCoin == true,"swipe \(level) \(spot) \(width) \(bonus) \(field)")
                }
            }
        }
    }
}
print("PASS: \(count) including touch coordinates, retries and run scoring")
for venue in Field.allCases {
    for level in 1...100 {
        let c = venue.challenge(level)
        check(c.fieldX(c.offset)==0, "support stays centered")
        check(abs(c.fieldX(c.offset-2.77)+c.fieldX(c.offset+2.77))<1e-8,"symmetrical uprights")
        check(abs(c.fieldX(0)) < Challenge.hashDistance,"ball inside hashes")
        check(abs(c.fieldX(c.coinX)-Challenge.spots[c.spot].x)<1e-8,"coin stays aligned")
    }
}
print("PASS: \(count) including field alignment")
for i in 1...18 {
    let c = Challenge.level(i)
    for side in [-1.0,1.0] {
        check(c.classify(x:c.offset+side*2.65,y:12).isGood,"inside above tip")
        check(c.classify(x:c.offset+side*2.85,y:12) == (side > 0 ? .right : .left),"outside above tip")
        check(c.classify(x:c.offset+side*2.65,y:5.0) == .upright,"grazing post")
        check(c.classify(x:c.offset+side*2.77,y:5.0) == .upright,"post center")
        check(c.classify(x:c.offset+side*1.9,y:5.0).isGood,"clean goal")
        check(!c.classify(x:c.offset+side*3.6,y:5.0).isGood,"wide")
    }
    check(c.classify(x:c.offset,y:3.2) == .crossbar,"crossbar clip")
    check(c.classify(x:c.offset,y:2) == .short,"under bar")
}
print("PASS: \(count) including unassisted flicks and post contact")
let route:[Field] = [.dome,.neon,.sunset,.alpine,.rain]
for (i,field) in route.enumerated() {
    check(field.next == route[(i+1)%5] && field.rank == i,"stadium order")
    for kick in 1...10 {
        let run=RunScore(round:i+1,kick:kick)
        var c=field.challenge(run.difficulty)
        c.spot=(i*10+kick-1)%Challenge.spots.count
        if kick > 1 {
            let prev = field.challenge(kick-1)
            check(c.distance > prev.distance && abs(c.offset)/c.distance > abs(prev.offset)/prev.distance,"progressive angle")
            check(c.timingSpan > prev.timingSpan && c.swipeSensitivity > prev.swipeSensitivity,"aim difficulty")
            check(i < 2 ? c.wind == 0 : abs(c.wind) > abs(prev.wind),"stadium wind")
        }
        for spot in Challenge.spots.indices {
            var target = c
            target.spot = spot
            check(abs(target.marker(for:target.coinX)) < 1,"coin on bar")
        }
        var reachable=false
        for frame in 0..<360 {
            let direction=TimingAim.swing(elapsed:Double(frame)/60,run:run,field:field,challenge:c,lockedDirection:nil)
            check(direction.vertical == -1,"distance waits for direction")
            let aim=TimingAim.swing(elapsed:Double(frame%120)/60,run:run,field:field,challenge:c,lockedDirection:direction.horizontal)
            check(aim.horizontal == direction.horizontal,"direction stays locked")
            let result=aim.shot(c,drag:field.drag).result(c)
            check(result == aim.outcome(c),"timing matches flight \(field.name) \(kick) \(frame)")
            if !reachable && abs(direction.horizontal*c.timingSpan+c.timingDrift-c.coinX) < 0.35 {
                for tick in 0..<120 {
                    let second=TimingAim.swing(elapsed:Double(tick)/60,run:run,field:field,challenge:c,lockedDirection:direction.horizontal)
                    if second.shot(c,drag:field.drag).result(c).hasCoin { reachable=true; break }
                }
            }
        }
        check(reachable,"timed coin reachable \(field) \(kick)")
    }
}
print("PASS: \(count) including timed flights and tour")

// Pulse Arena, round 2, kick 1. A high ball can overlap the projected
// upright without hitting metal. Score the crossing, not the later drift.
let pulse = Challenge(yards:26,offset:1.25,wind:0,spot:2,airDrag:Field.neon.drag)
for (sideX,expected) in [(2.65,true),(2.90,false),(-2.65,true),(-2.90,false)] {
    let highShot = TimingAim(horizontal:pulse.marker(for:pulse.offset+sideX,height:12),vertical:(12-6.35)/7.1).shot(pulse,drag:Field.neon.drag)
    let plane = highShot.position(at:highShot.crossingTime(pulse))
    check(abs(pulse.fieldX(plane.x)-sideX)<1e-8 && abs(plane.z-pulse.distance)<1e-8,"26 yard crossing")
    check(highShot.result(pulse).isGood == expected,"26 yard high shot")
}
print("PASS: \(count) including Pulse Arena high kicks")

for field in Field.allCases {
    for kick in 1...10 {
        let c = field.challenge(kick)
        let center = c.marker(for:c.offset)
        func crossing(_ marker: Double, _ vertical: Double) -> Double {
            let shot = TimingAim(horizontal:marker,vertical:vertical).shot(c,drag:field.drag)
            return c.fieldX(shot.position(at:shot.crossingTime(c)).x)
        }
        check(abs(crossing(center,0)) < 1e-8,"normal trajectory")
        check(abs(crossing(center,1)-1.25*c.timingDrift) < 1e-8,"extra crosswind both directions")
        check(abs(crossing(center+1/c.timingSpan,1)-crossing(center,1)-1.85) < 1e-8,"high angular error")
        check(abs(crossing(c.marker(for:c.offset,height:13.45),1)) < 1e-8,"high kick can compensate")
        for spot in Challenge.spots {
            check(spot.y <= Challenge.safeHeight,"coin stays below loft penalty")
        }
    }
}
let windy = Field.rain.challenge(6)
let lofted = windy.swipe(dx:15,dy:-310,width:390,bonus:0,drag:windy.airDrag)!
let impact = lofted.position(at:lofted.crossingTime(windy))
check(impact.y > Challenge.safeHeight && lofted.extraAcceleration > 0,"high flick bends downwind")
check(lofted.result(windy) == windy.classify(x:impact.x,y:impact.y),"high flick matches scoring")
print("PASS: \(count) including high kick drift and angle sensitivity")

var veteran = Career()
for skill in Skill.allCases {
    var wallet = 0
    veteran.buy(skill,wallet:&wallet)
    check(veteran.level(skill)==1,"No free skills")
    wallet = 20000
    for _ in 0..<21 { veteran.buy(skill,wallet:&wallet) }
    check(veteran.level(skill)==20 && veteran.cost(skill)==0,"Level cap")
}
for n in 1...100 {
    let v=Venue(number:n)
    for profile in [Career(),veteran] {
        for k in 1...10 {
            let c=v.make(k,career:profile,shoes:"rookie")
            check(abs(c.offset)<c.hashWidth,"inside hashes")
            let aim=TimingAim(horizontal:c.marker(for:c.coinX),vertical:(c.coinY-6.35)/7.1)
            let flight = aim.shot(c,drag:c.airDrag)
            check(abs(aim.horizontal)<1 && flight.speed <= c.speedLimit,"marker and speed bounds")
            check(aim.outcome(c) == flight.result(c),"preview follows limited flight")
            if profile.level(.power)==20 || n==1 { check(flight.result(c).hasCoin,"reachable at sufficient strength") }
            check(c == v.make(k,career:profile,shoes:"rookie"),"consistent retries")
        }
    }
}
var suddenRun = RunScore(play:.sudden)
suddenRun.record(.left)
check(suddenRun.ended,"sudden death")
for play in Play.allCases {
    var game = RunScore(play:play)
    for _ in 0..<300 {
        game.record(.good(coin:false))
        if game.ended { break }
        game.next()
    }
    switch play {
    case .daily,.practice:check(game.won && game.total==30,"single field")
    case .cup:check(game.won && game.total==90,"cup")
    default:check(!game.ended && game.round==31,"continues beyond 30")
    }
}
print("PASS: \(count) including skills, career progression and target reachability")

for mode in Play.allCases {
    for prize in [5,10,25] {
        for result:KickResult in [.good(coin:false),.short,.left,.right,.upright,.crossbar] {
            check(result.coins(in:mode,prize:prize)==0,"only target contact pays")
        }
        check(KickResult.good(coin:true).coins(in:mode,prize:prize)==(mode == .practice ? 0:prize),"pay face value only")
    }
}
print("PASS: \(count) including coin-only rewards")

let early = [41,46,49,51,52,53,54,55]
for (index,yards) in early.enumerated() {
    let venue = Venue(number:index+1)
    let kicks = (1...10).map { venue.make($0,career:Career(),shoes:"rookie") }
    check(kicks.last!.yards==yards,"early ramp")
    for (a,b) in zip(kicks,kicks.dropFirst()) {
        check(b.yards>a.yards && abs(b.offset)>abs(a.offset) && b.tempo>a.tempo,"harder each kick")
    }
}
for strength in 1...2 {
    var player = Career()
    player.levels[Skill.power.rawValue] = strength
    let c = Venue(number:2).make(10,career:player,shoes:"rookie")
    let a = TimingAim(horizontal:c.marker(for:c.offset),vertical:0)
    print("Power",strength,c.yards,c.speedLimit,a.outcome(c))
    check(strength==1 ? a.outcome(c) == .short : a.outcome(c).isGood,"level two makes Pulse reachable")
    let dx = atan2(c.offset,c.distance)*390/c.swipeSensitivity
    let f = c.swipe(dx:dx,dy:-310,width:390,bonus:0,drag:c.airDrag)!
    print("Flick",strength,f.result(c))
    check(strength==1 ? f.result(c) == .short : f.result(c).isGood,"flick range")
}
print("PASS: \(count) including early power gates")
