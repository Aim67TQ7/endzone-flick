import Foundation

struct Challenge: Equatable {
    let yards: Int
    let offset: Double // Goal center measured from the ball, in meters.
    static let hashDistance = 2.82
    // Physics starts at the ball. Field coordinates start midway between the hashes.
    func fieldX(_ kickX: Double) -> Double { kickX - offset }
    let wind: Double // crosswind in mph, positive moves right
    var spot: Int
    static let spots: [(x:Double,y:Double)] = [
        (-1.54,6.35),(1.65,4.55),(-0.25,7.85),(1.50,6.95),
        (-1.72,4.45),(0.54,5.67),(-1.34,7.62),(1.75,5.85),(0,4.55)
    ]
    var venue = 0, prize = 1, gust = 0
    var speedLimit = Double.infinity
    var nearLimit:Bool {
        let t = timingDuration, k = airDrag
        let a = -expm1(-k*t)/k
        return hypot(distance/a,(6.35-0.145+9.81*(t-a)/k)/a) >= speedLimit-0.35
    }
    var moving = false
    var motion = 0.0, hashWidth = 2.82, powerDelta = 0.0, precision = 1.0, tempo = 1.0, loftFactor = 1.0, liftRate = 1.0
    var stadium:Venue { Venue(number:max(1,venue)) }
    var coinX: Double { offset + (moving ? motion : Self.spots[spot].x) }
    var coinY: Double {
        Self.spots[spot].y
    }
    let coinRadius = 0.79
    // Match the slightly enlarged football as rendered at the goal plane.
    var ballRadius: Double { max(0.16,(distance+2.45)*0.0105) }
    func touchesCoin(x:Double,y:Double) -> Bool {
        hypot(x-coinX,y-coinY) <= coinRadius + ballRadius + 1e-9
    }
    var goalLine: Double { distance - 9.144 }
    var supportDepth: Double { distance + 1.85 }
    var distance: Double { Double(yards) * 0.9144 }
    // Relative to the line of sight from the ball. Increase the angle
    // itself as the distance grows, keeping the ball between the hashes.
    static func level(_ level:Int, stadium:Field = .dome) -> Challenge {
        let n = max(0,level-1)
        let step = min(n,9)
        let rank = stadium.rank
        let yards = min(57,20+2*rank+3*min(n,13)+(step >= 5 ? 2 : 0))
        let side = step.isMultiple(of:2) ? -1.0 : 1.0
        let distance = Double(yards)*0.9144
        let angle = (0.0015*Double(rank)) + (step == 0 ? 0 : 0.008+0.00355*Double(step))
        let offset = -side * min(2.47,distance*tan(angle))
        // Crosswinds push away from center. A retry keeps the same conditions.
        let base = [0,0,3,5,7][rank]
        let wind = base == 0 ? 0 : side*Double(base+step)
        return Challenge(yards:yards,offset:offset,wind:wind,spot:n % spots.count,airDrag:stadium.drag)
    }
    var airDrag = 0.095
    var swipeSensitivity: Double { (1.18 + Double(yards-20)*0.004)*precision }
    var timingDuration: Double { 1.02+distance*0.039 }
    var timingDrift: Double { KickFlight.drift(wind:wind,drag:airDrag,time:timingDuration) }
    var timingSpan: Double {
        let normal = (6.3+Double(yards-20)*0.058+abs(timingDrift)*0.75)/0.72
        return venue == 0 ? normal : max(normal*precision,abs(offset-timingDrift)+3.1)
    }
    static let safeHeight = 8.0
    static func loft(_ height: Double) -> Double {
        min(1,max(0,(height-safeHeight)/5.45))
    }
    // At full loft, amplify aim error by 85% and add another 125% of normal drift.
    func lateralAtGoal(_ x: Double, drift: Double, height: Double) -> Double {
        x + loftFactor*Self.loft(height)*(0.85*fieldX(x)+1.25*drift)
    }
    func marker(for x:Double, height:Double = 6.35) -> Double {
        let loft = loftFactor*Self.loft(height)
        let error = (fieldX(x)-1.25*loft*timingDrift)/(1+0.85*loft)
        return (offset+error-timingDrift)/timingSpan
    }

}

enum Field: Int, CaseIterable, Identifiable {
    case sunset, dome, alpine, neon, rain
    var id: Int { rawValue }
    var name: String { ["Sunset Park","Copper Dome","Alpine Bowl","Pulse Arena","Storm Bay"][id] }
    var climate: String { ["Clear · 76°F","Indoor · 72°F","Snow · 24°F","Indoor · 66°F","Rain · 49°F"][id] }
    var symbol: String { ["sunset.fill","building.2.fill","snowflake","light.beacon.max.fill","cloud.rain.fill"][id] }
    var drag: Double { [0.095,0.093,0.114,0.097,0.11][id] }
    func challenge(_ level:Int) -> Challenge {
        Challenge.level(level,stadium:self)
    }
}

struct KickFlight {
    let speed: Double
    let yaw: Double
    let wind: Double
    var drag = 0.095
    var elevation: Double? = nil
    var extraAcceleration = 0.0
    // Apply the extra bend throughout the animation, including at the scoring plane.
    func accountingForLoft(_ c: Challenge) -> Self {
        let t = crossingTime(c)
        guard t.isFinite else { return self }
        let p = position(at:t)
        let drift = Self.drift(wind:wind,drag:drag,time:t)
        var shot = self
        shot.extraAcceleration = 2*(c.lateralAtGoal(p.x,drift:drift,height:p.y)-p.x)/(t*t)
        return shot
    }
    let gravity = 9.81
    var angle: Double { elevation ?? (0.79 - min(1,max(0,(speed-13.5)/15.2))*0.13) }
    var vz: Double { speed * cos(angle) * cos(yaw) }
    var vx: Double { speed * cos(angle) * sin(yaw) }
    var vy: Double { speed * sin(angle) }
    static func drift(wind:Double,drag:Double,time:Double) -> Double {
        let lateral = -expm1(-2*drag*time)/(2*drag)
        return wind*0.44704*1.14*(time-lateral)
    }
    // Linear drag relative to moving air. Broadside drag is higher during tumbling.
    func position(at t: Double) -> (x: Double, y: Double, z: Double) {
        let travel = -expm1(-drag*t)/drag
        let lateral = -expm1(-2*drag*t)/(2*drag)
        let x = vx * lateral + 0.5*extraAcceleration*t*t + Self.drift(wind:wind,drag:drag,time:t)
        return (x, 0.145 + vy*travel - gravity*(t-travel)/drag, vz*travel)
    }
    var landingTime: Double {
        var lo = 0.0, hi = 8.0
        for _ in 0..<24 {
            let m = (lo+hi)/2
            if position(at:m).y > 0.09 { lo=m } else { hi=m }
        }
        return hi
    }
    func crossingTime(_ challenge: Challenge) -> Double {
        let ratio = challenge.distance * drag / vz
        return ratio >= 1 ? .infinity : -log1p(-ratio)/drag
    }
    func result(_ challenge: Challenge) -> KickResult {
        let t = crossingTime(challenge)
        guard t.isFinite, t < landingTime else { return .short }
        let p = position(at:t)
        return challenge.classify(x:p.x,y:p.y)
    }
    static func power(dy: Double, predictedY: Double, width: Double) -> Double {
        min(1,max(0,-dy/(max(1,width)*0.76)))
    }
    static func flick(dx: Double, dy: Double, predictedX: Double, predictedY: Double,
                      width: Double, shoeBonus: Double) -> KickFlight? {
        guard width > 0, dy < -18 else { return nil }
        let strength = power(dy:dy,predictedY:predictedY,width:width)
        let yaw = dx/width*1.18
        return KickFlight(speed:13.5 + 15.2*strength + shoeBonus,yaw:min(0.65,max(-0.65,yaw)),wind:0)
    }
}
enum KickResult: Equatable {
    case good(coin: Bool), short, left, right, upright, crossbar
    func coins(in mode:Play, prize:Int) -> Int {
        mode != .practice && hasCoin ? prize : 0
    }
    var hitFrame: Bool { self == .upright || self == .crossbar }
    var isGood: Bool { if case .good = self { return true }; return false }
    var hasCoin: Bool { if case .good(true) = self { return true }; return false }
    var label: String {
        switch self {
        case .good(true): return "COIN HIT!"
        case .good(false): return "IT’S GOOD!"
        case .upright: return "OFF THE POST"
        case .crossbar: return "CROSSBAR"
        case .short: return "TOO SHORT"
        case .left: return "WIDE LEFT"
        case .right: return "WIDE RIGHT"
        }
    }
}

struct Gear: Identifiable {
    let id: String
    let name: String
    let detail: String
    let cost: Int
    let bonus: Double
    static let balls = [
        Gear(id: "classic", name: "Classic", detail: "Leather", cost: 0, bonus: 0),
        Gear(id: "white", name: "Ice", detail: "Pearl white", cost: 3, bonus: 0),
        Gear(id: "gold", name: "Gold Rush", detail: "Metallic gold", cost: 8, bonus: 0),
        Gear(id: "blue", name: "Midnight", detail: "Electric blue", cost: 12, bonus: 0)
    ]
    static let trophies = (1...6).map { Gear(id:"award\($0)",name:["Bronze","Jade","Sapphire","Ruby","Amethyst","Legend"][$0-1],detail:"Clear field \($0*5)",cost:0,bonus:0) }
    static let shoes = [
        Gear(id:"turf",name:"Turf Pros",detail:"Finer aim on artificial surfaces",cost:30,bonus:0),
        Gear(id:"grass",name:"Grass Kings",detail:"Grass and dirt grip",cost:45,bonus:0),
        Gear(id:"mud",name:"Mud Dogs",detail:"Wet grass and mud grip",cost:65,bonus:0),
        Gear(id:"ice",name:"Ice Spikes",detail:"Snow, ice and frozen ground",cost:80,bonus:0),
        Gear(id:"all",name:"All-Terrain",detail:"Moderate grip on all surfaces",cost:100,bonus:0),
        Gear(id: "rookie", name: "Rookie", detail: "Standard power", cost: 0, bonus: 0),
        Gear(id: "speed", name: "Velocity", detail: "+0.8 m/s", cost: 5, bonus: 0.8),
        Gear(id: "pro", name: "Pro Strike", detail: "+1.6 m/s", cost: 10, bonus: 1.6)
    ]
}

struct RunScore: Codable {
    var play:Play = .career
    var round = 1
    var kick = 1
    var misses = 0
    var failedHere = 0
    var total = 0
    var points = 0
    var awarded = 0
    var attempts: Int { 3-failedHere }
    var eliminated: Bool { failedHere >= 3 || misses >= 5 }
    var completed: Bool { kick == 10 && awarded > 0 }
    var qualified: Bool { completed && points >= 25 }
    var won:Bool { qualified && (play == .daily || play == .practice || (play == .cup && round == 3)) }
    var ended: Bool { won || (play == .sudden && misses>0) || eliminated || (completed && points < 25) }
    var difficulty: Int { kick }

    mutating func record(_ result: KickResult) {
        guard !ended, awarded == 0 else { return }
        if result.isGood {
            awarded = attempts
            total += awarded
            points += awarded
        } else {
            misses += 1
            failedHere += 1
        }
    }
    mutating func next() {
        guard !ended, awarded > 0 else { return }
        if qualified {
            round += 1
            kick = 1
            misses = 0
            points = 0
        } else {
            kick += 1
        }
        failedHere = 0
        awarded = 0
    }
}

extension Challenge {
    func distanceRate(_ run: RunScore) -> Double {
        3 * min(1.38,0.80+Double(yards-20)*0.012+Double(run.round-1)*0.02)
    }
    // Clear the inside edges with the full width and length of the tumbling ball.
    func classify(x: Double, y: Double) -> KickResult {
        let lateral = fieldX(x)
        let side = abs(lateral)
        let clearance = ballRadius + 0.085
        let vertical = ballRadius * 1.57 + 0.085
        if abs(y-3.05) <= vertical && side <= 2.77+clearance { return .crossbar }
        if y < 3.05 { return .short }
        if abs(side-2.77) <= clearance && y <= 10.7+vertical { return .upright }
        // Above the tips there is no metal to graze. Judge the center at the plane.
        if side >= 2.77 { return lateral < 0 ? .left : .right }
        return .good(coin:touchesCoin(x:x,y:y))
    }
    func swipe(dx:Double,dy:Double,width:Double,bonus:Double,drag:Double) -> KickFlight? {
        guard let input = KickFlight.flick(dx:dx*swipeSensitivity/1.18,dy:dy,predictedX:dx,predictedY:dy,width:width,shoeBonus:bonus) else { return nil }
        return KickFlight(speed:min(speedLimit,input.speed + powerDelta),yaw:input.yaw,wind:wind,drag:drag).accountingForLoft(self)
    }
}

enum ControlMode: String, CaseIterable { case timing = "Timing", flick = "Flick" }

extension Field {
    // Keep raw values stable for stored preferences and the stadium art.
    static let tour: [Field] = [.dome, .neon, .sunset, .alpine, .rain]
    var rank: Int { Self.tour.firstIndex(of:self)! }
    var next: Field { Self.tour[(rank+1)%Self.tour.count] }
}

struct TimingAim {
    let horizontal: Double
    let vertical: Double
    static func swing(elapsed:Double,run:RunScore,field:Field,challenge c:Challenge,lockedDirection:Double?) -> Self {
        if let lockedDirection {
            return Self(horizontal:lockedDirection,vertical:-cos(elapsed*c.distanceRate(run)*c.tempo*c.liftRate))
        }
        let rate = c.distanceRate(run)*c.tempo/3
        let phase = elapsed*rate*(0.90+0.05*Double(field.rank))-1.45-0.13*Double((run.kick+run.round-2)%4)
        return Self(horizontal:sin(phase*2+asin(min(1,max(-1,c.marker(for:c.moving ? c.offset:c.coinX))))),
                    vertical:-1)
    }
    var height: Double { 6.35+vertical*7.1 }
    func outcome(_ c:Challenge) -> KickResult {
        if c.speedLimit.isFinite { return shot(c,drag:c.airDrag).result(c) }
        let x = c.timingDrift + horizontal*c.timingSpan
        return c.classify(x:c.lateralAtGoal(x,drift:c.timingDrift,height:height),y:height)
    }
    // Solve the launch velocity for the two locked positions in moving air.
    func shot(_ c:Challenge, drag k:Double) -> KickFlight {
        let t = c.timingDuration
        let a = -expm1(-k*t)/k, b = -expm1(-2*k*t)/(2*k)
        let vx = horizontal*c.timingSpan/b
        let vy = (height-0.145+9.81*(t-a)/k)/a
        let vz = c.distance/a
        let planar = hypot(vx,vz)
        return KickFlight(speed:min(c.speedLimit,hypot(planar,vy)),yaw:atan2(vx,vz),wind:c.wind,drag:k,elevation:atan2(vy,planar)).accountingForLoft(c)
    }
}

enum Play: String, CaseIterable, Codable {
    case career = "Career", endless = "Endless", daily = "Daily", practice = "Practice", cup = "Championship", sudden = "Sudden death"
    var help:String {
        switch self {
        case .career: return "Earn 25 points in 10 kicks to unlock the next field. Replay from your furthest field."
        case .daily: return "One shared field and standard equipment. A new challenge every UTC day."
        case .practice: return "Repeat any unlocked field. No rewards, rankings or career changes."
        case .cup: return "Clear three consecutive fields to win a cup."
        case .endless: return "Start at field 1. Play through the tour and beyond for a single high score."
        case .sudden: return "One miss ends your run."
        }
    }
}
enum Skill:String,CaseIterable {
    case power = "Leg strength", aim = "Accuracy", read = "Wind reading", grip = "Footing", control = "Ball control", calm = "Composure", weather = "Weather resistance", angle = "Angle control", arc = "Trajectory", scout = "Scouting"
    var effect:String {
        switch self {
        case .power:return "Extend your range in both Flick and Timing. Level 2 helps you clear Pulse Arena."
        case .aim:return "Wider green zone and finer swipe control"
        case .read:return "Direction → estimate → exact speed → gust and loft reports"
        case .grip:return "Recover power and control on loose ground"
        case .control:return "Steadier ball flight above the crossbar"
        case .calm:return "Slow the bars under late-round pressure"
        case .weather:return "Reduce crosswind drift in exposed fields"
        case .angle:return "Reduce sensitivity from wide hashes"
        case .arc:return "Reduce high-kick drift and slow vertical timing"
        case .scout:return "Preview distance, side, footing and wind for your next kick"
        }
    }
}
struct Career:Codable {
    var levels:[String:Int] = [:]
    var highest = 1, made = 0, longest = 0, streak = 0, cups = 0, perfect = 0, lastDaily = -1
    func level(_ s:Skill)->Int { levels[s.rawValue] ?? 1 }
    func boost(_ s:Skill)->Double { Double(level(s)-1)/19 }
    func cost(_ s:Skill)->Int {
        [5,10,15,20,25,35,45,60,75,100,125,150,200,250,300,400,500,600,750,0][level(s)-1]
    }
    mutating func buy(_ s:Skill, wallet:inout Int) {
        let price = cost(s)
        guard price > 0, wallet >= price else { return }
        wallet -= price
        levels[s.rawValue] = level(s)+1
    }
    var titles:[String] {
        [(made >= 1,"First down"),(streak >= 5,"Hot foot"),(longest >= 50,"Long range"),(perfect > 0,"Perfect ten"),(cups > 0,"Cup winner"),(highest > 30,"Legend")].compactMap{$0.0 ? $0.1:nil}
    }
}
enum Ground:String,CaseIterable {
    case turf = "Pro turf", artificial = "Turf", grass = "Grass", worn = "Worn grass", wet = "Wet grass", dirt = "Dirt", mud = "Mud", frozen = "Frozen", snow = "Snow", ice = "Ice"
    var penalty:Double {
        switch self {
        case .turf:return 0
        case .artificial:return 0.05
        case .grass:return 0.13
        case .worn:return 0.35
        case .wet:return 0.45
        case .dirt:return 0.52
        case .mud:return 0.85
        case .frozen:return 0.66
        case .snow:return 0.72
        case .ice:return 1
        }
    }
    var cleat:String {
        switch self {
        case .turf,.artificial:return "turf"
        case .grass,.worn,.dirt:return "grass"
        case .wet,.mud:return "mud"
        default:return "ice"
        }
    }
}
struct Venue {
    let number:Int
    private static let names = [
        "Copper Dome","Pulse Arena","Union Green","Metro Park","Sunset Park",
        "Cedar Green","Harbor Field","The Farm","Prairie Bowl","Bayfront",
        "College Hill","Thunder Valley","Red Canyon","Pine Ridge","Riverbend",
        "Mile High","North Point","Storm Bay","Alpine Bowl","Lakefront",
        "The Wind Tunnel","Death Valley","Ice House","The Swamp","Frozen North",
        "Mountain Pass","Breakwater","The Coliseum","Whiteout","Last Stand"]
    private static let grounds:[Ground] = [
        .turf,.artificial,.grass,.worn,.grass,.grass,.artificial,.worn,.grass,.wet,
        .worn,.wet,.dirt,.grass,.mud,.grass,.frozen,.wet,.snow,.worn,
        .dirt,.dirt,.ice,.mud,.snow,.frozen,.wet,.worn,.snow,.ice]
    var index:Int { number <= 30 ? number-1 : 10 + ((number-31)*7 % 20) }
    var name:String { number <= 30 ? Self.names[index] : "Circuit \(number-30) · "+Self.names[index] }
    var division:String { ["Rookie","Amateur","Collegiate","Professional","Elite","Legendary","Championship"][min(6,(number-1)/5)] }
    var surface:Ground { Self.grounds[index] }
    var wide:Bool { [4,8,11,15,20,24,28,30].contains(index+1) || (number>30 && number%3 == 0) }
    var field:Field {
        if index < 2 { return index%2 == 0 ? .dome:.neon }
        switch surface {
        case .wet,.mud:return .rain
        case .snow,.ice,.frozen:return .alpine
        default:return .sunset
        }
    }
    var climate:String { index == 21 ? "Heat · 104°F" : field.climate }
    func make(_ kick:Int, career p:Career, shoes:String) -> Challenge {
        let k = max(0,min(9,kick-1)), n = number-1
        let difficulty = Double(n)/(Double(n)+6)
        let first = [20,28,31,33,34,35,36,37]
        let start = n < first.count ? first[n] : min(40,38+(n-8)/7)
        let yards = start + 2*k + (n == 0 ? k/3 : 0)
        let side:Double = (number+kick)%2 == 0 ? 1 : -1
        let width = wide ? 4.75 : Challenge.hashDistance
        let offset = side * (width-0.24) * (0.24*difficulty + Double(k)*0.083)
        let exposed = [9,20,25,26].contains(index)
        let base = index<2 ? 0 : 1+Int(13*difficulty)+k+(exposed ? 3:0)
        let gust = base == 0 ? 0 : min(3,(number%3+k)/4)
        let breeze = -side * Double(base+gust) * (1-0.21*p.boost(.weather))
        let traction = shoes==surface.cleat ? 0.80 : shoes=="all" ? 0.35 : 0
        let loss = surface.penalty*(1-traction)*(1-0.8*p.boost(.grip))
        var c = Challenge(yards:yards,offset:offset,wind:breeze,spot:(n*3+k)%Challenge.spots.count,airDrag:index==15 ? 0.078:field.drag)
        c.venue = number
        c.hashWidth = width
        c.gust = gust
        let strength = p.level(.power)
        let cap = strength == 1 ? 22.95 : strength == 2 ? 24.85 : 26.1+Double(strength-3)*0.32
        let bonus = Gear.shoes.first{$0.id==shoes}?.bonus ?? 0
        c.speedLimit = cap + bonus - loss*1.35
        c.powerDelta = min(0.0,c.speedLimit-28.7-bonus) * 0.22 + 2.8*p.boost(.power)-loss*1.35
        c.precision = (1+loss*0.17+0.24*difficulty+Double(k)*0.012)*(1-0.19*p.boost(.aim))*(1-0.16*p.boost(.angle)*abs(offset)/width)
        if shoes=="turf" && surface.cleat=="turf" { c.precision *= 0.93 }
        c.tempo = (1+difficulty*0.3+loss*0.1+Double(k)*0.019)*(1-0.23*p.boost(.calm)*Double(k+1)/10)
        c.liftRate = (1-0.15*p.boost(.arc))*(1-0.008*(c.powerDelta+(Gear.shoes.first{$0.id==shoes}?.bonus ?? 0))*Double(yards)/10)
        c.loftFactor = 1-0.42*p.boost(.control)-0.32*p.boost(.arc)
        c.prize = (k==9 && number%5==0) ? 25 : (k==5 ? 10:5)
        c.moving = k==7 && number>=3
        return c
    }
}
