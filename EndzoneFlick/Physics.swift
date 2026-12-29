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
    var coinX: Double { offset + Self.spots[spot].x }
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
    static func level(_ level: Int) -> Challenge {
        let n = max(0, level - 1)
        let yards = min(57, 20 + n * 3 + (n / 5) * 2)
        let ballSpots = [0.0, 1.20, -1.25, 1.72, -1.86, -0.58, 2.14, -2.14]
        let ballX = ballSpots[n % ballSpots.count]
        let winds = [0.0, 3, -5, 7, -8, 10, -12, 14, -15]
        let wind = n == 0 ? 0 : winds[n % winds.count]
        return Challenge(yards: yards, offset: -ballX,
                         wind: wind, spot: n % Self.spots.count)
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
        let c = Challenge.level(level)
        let wind: Double
        switch self {
        case .dome,.neon: wind = 0
        case .sunset: wind = c.wind
        case .rain: wind = c.wind == 0 ? 11 : c.wind * 1.2
        case .alpine: wind = c.wind == 0 ? -7 : c.wind * 1.1
        }
        return Challenge(yards:c.yards,offset:c.offset,wind:wind.rounded(),spot:c.spot)
    }
}

struct KickFlight {
    let speed: Double
    let yaw: Double
    let wind: Double
    var drag = 0.095
    var elevation: Double? = nil
    let gravity = 9.81
    var angle: Double { elevation ?? (0.79 - min(1,max(0,(speed-13.5)/15.2))*0.13) }
    var vz: Double { speed * cos(angle) * cos(yaw) }
    var vx: Double { speed * cos(angle) * sin(yaw) }
    var vy: Double { speed * sin(angle) }
    // Linear drag relative to moving air. Broadside drag is higher during tumbling.
    func position(at t: Double) -> (x: Double, y: Double, z: Double) {
        let travel = -expm1(-drag*t)/drag
        let lateral = -expm1(-2*drag*t)/(2*drag)
        let x = vx * lateral + wind * 0.44704 * (t-lateral)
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
    static let shoes = [
        Gear(id: "rookie", name: "Rookie", detail: "Standard power", cost: 0, bonus: 0),
        Gear(id: "speed", name: "Velocity", detail: "+0.8 m/s", cost: 5, bonus: 0.8),
        Gear(id: "pro", name: "Pro Strike", detail: "+1.6 m/s", cost: 10, bonus: 1.6)
    ]
}

struct RunScore {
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
    var ended: Bool { eliminated || (completed && points < 25) }
    var difficulty: Int { kick + min(8,(round-1)*2) }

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
    // Clear the inside edges with the full width and length of the tumbling ball.
    func classify(x: Double, y: Double) -> KickResult {
        let lateral = fieldX(x)
        let side = abs(lateral)
        let clearance = ballRadius + 0.085
        let vertical = ballRadius * 1.57 + 0.085
        if abs(y-3.05) <= vertical && side <= 2.77+clearance { return .crossbar }
        if y < 3.05 { return .short }
        if abs(side-2.77) <= clearance && y <= 10.7+vertical { return .upright }
        if side >= 2.77-clearance { return lateral < 0 ? .left : .right }
        return .good(coin:touchesCoin(x:x,y:y))
    }
    func swipe(dx:Double,dy:Double,width:Double,bonus:Double,drag:Double) -> KickFlight? {
        guard let input = KickFlight.flick(dx:dx,dy:dy,predictedX:dx,predictedY:dy,width:width,shoeBonus:bonus) else { return nil }
        return KickFlight(speed:input.speed,yaw:input.yaw,wind:wind,drag:drag)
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
    static func swing(elapsed:Double,run:RunScore,field:Field,challenge c:Challenge) -> Self {
        let rate = min(1.38,0.80+Double(c.yards-20)*0.012+Double(run.round-1)*0.02)
        let phase = elapsed*rate*(0.90+0.05*Double(field.rank))-1.45-0.13*Double((run.kick+run.round-2)%4)
        return Self(horizontal:sin(phase*2+asin((c.coinX-c.offset)/6.3)),
                    vertical:sin(phase*3+asin((c.coinY-6.35)/7.1)))
    }
    func outcome(_ c:Challenge) -> KickResult {
        c.classify(x:c.offset+horizontal*6.3,y:6.35+vertical*7.1)
    }
    // Solve the launch velocity for the two locked positions in moving air.
    func shot(_ c:Challenge, drag k:Double) -> KickFlight {
        let t = 1.02+c.distance*0.039
        let a = -expm1(-k*t)/k, b = -expm1(-2*k*t)/(2*k)
        let vx = (c.offset+horizontal*6.3-c.wind*0.44704*(t-b))/b
        let vy = (6.35+vertical*7.1-0.145+9.81*(t-a)/k)/a
        let vz = c.distance/a
        let planar = hypot(vx,vz)
        return KickFlight(speed:hypot(planar,vy),yaw:atan2(vx,vz),wind:c.wind,drag:k,elevation:atan2(vy,planar))
    }
}
