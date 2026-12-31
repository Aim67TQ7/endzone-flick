import SwiftUI
#if os(iOS)
import UIKit
#endif
import Combine

@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var run = RunScore()
    var level: Int { run.difficulty }
    var attempts: Int { run.attempts }
    var score: Int { run.total }
    @Published private(set) var career = Career()
    @Published private(set) var stage = 1
    @Published private(set) var reward = 0
    @Published private(set) var streak = 0
    private(set) var runID = UUID().uuidString.lowercased()
    private(set) var day = Int(Date().timeIntervalSince1970/86400)
    var venue:Venue { Venue(number:stage) }
    var field:Field { venue.field }
    var nextField:Venue { Venue(number:stage+1) }
    var active:Career { run.play == .daily ? Career():career }
    var boots:String { run.play == .daily ? "rookie":shoes }
    var canShop:Bool { !busy && lockedDirection == nil && run.play != .daily }
    var isPractice:Bool { run.play == .practice }
    var strengthHint:String {
        if run.play == .daily { return "Use more distance" }
        let cost = career.cost(.power)
        if cost == 0 { return "Try a stronger kick" }
        return "Leg strength +1 · \(cost) coins"
    }
    var windText:String {
        let c = challenge, l = active.level(.read), mph = Int(abs(c.wind).rounded())
        if mph == 0 { return "Calm" }
        if l < 3 { return mph < 10 ? "Light" : mph < 17 ? "Brisk":"Strong" }
        if l < 5 { return "~\(max(5,5*Int((Double(mph)/5).rounded()))) MPH" }
        var text = "\(mph) MPH"
        if l >= 8 { text += " · +\(c.gust) gust" }
        if l >= 12 { text += c.gust > 1 ? " now":" steady" }
        if l >= 16 { text += " · loft ×\(String(format:"%.1f",1+1.25*c.loftFactor))" }
        if l >= 20 { text += " · \(String(format:"%.1f",abs(c.timingDrift)))m drift" }
        return text
    }
    var preview:String {
        let l = active.level(.scout)
        guard l > 1, run.kick < 10 else { return "" }
        let c = venue.make(level+1,career:active,shoes:boots)
        var text = "Next · \(c.yards) yd"
        if l>=5 { text += c.offset > 0 ? " · left":" · right" }
        if l>=10 { text += " · "+venue.surface.rawValue }
        if l>=15 { text += c.wind == 0 ? " · calm":c.wind>0 ? " →":" ←" }
        if l>=20 { text += " \(Int(abs(c.wind))) mph" }
        return text
    }
    func upgrade(_ skill:Skill) {
        guard canShop else { return }
        var wallet = coins
        career.buy(skill,wallet:&wallet)
        coins = wallet
        save()
    }
    var canChoose: Bool { !busy && lockedDirection == nil && score == 0 && run.misses == 0 }
    @Published private(set) var coins = 0
    @Published private(set) var best = 0
    @Published private(set) var unlocked: Set<String> = ["classic", "rookie"]
    @Published private(set) var ball = "classic"
    @Published private(set) var shoes = "rookie"
    @Published private(set) var flight: KickFlight?
    @Published private(set) var elapsed = 0.0
    @Published private(set) var result: KickResult?
    @Published private(set) var gameOver = false

    @Published private(set) var mode = ControlMode.flick
    @Published private(set) var aimStart = Date()
    @Published private(set) var lockedDirection: Double?
    private func resetTiming() {
        lockedDirection = nil
        aimStart = Date()
    }
    func selectMode(_ selection: ControlMode) {
        guard !busy, mode != selection else { return }
        mode = selection
        defaults.set(mode.rawValue,forKey:"controlMode")
        resetTiming()
    }
    func aim(at date: Date) -> TimingAim {
        TimingAim.swing(elapsed:max(0,date.timeIntervalSince(aimStart)),run:run,
                        field:field,challenge:challenge,lockedDirection:lockedDirection)
    }
    func timedKick(_ aim:TimingAim) {
        guard mode == .timing, !busy else { return }
        guard let lockedDirection else {
            self.lockedDirection = aim.horizontal
            aimStart = Date()
#if os(iOS)
            UISelectionFeedbackGenerator().selectionChanged()
#endif
            return
        }
        launch(TimingAim(horizontal:lockedDirection,vertical:aim.vertical).shot(challenge,drag:challenge.airDrag))
    }
    func choose(_ play:Play, practice:Int = 1) {
        guard canChoose, practice >= 1, practice <= career.highest else { return }
        resetRun(play,practice)
    }
    private var start: TimeInterval?
    private var timer: AnyCancellable?
    private let defaults = UserDefaults.standard
    private var flightChallenge: Challenge?
    @Published private var motionTime = 0.0
    private var motionTimer:AnyCancellable?
    private func animateCoin() {
        motionTimer = nil
        motionTime = 0
        guard challenge.moving else { return }
        let origin = ProcessInfo.processInfo.systemUptime
        motionTimer = Timer.publish(every:1/24.0,on:.main,in:.common).autoconnect().sink { [weak self] _ in
            guard let self, !self.busy else { return }
            self.motionTime = ProcessInfo.processInfo.systemUptime-origin
        }
    }
    var challenge: Challenge {
        if let flightChallenge { return flightChallenge }
        var c = venue.make(level,career:active,shoes:boots)
        if isPractice { c.prize = 0 }
        if run.play == .daily { c.speedLimit = 30; c.spot = (day+level)%Challenge.spots.count }
        if c.moving { c.motion = 1.65*sin(motionTime*1.75) }
        return c
    }

    var busy: Bool { flight != nil || result != nil || gameOver }
    var shoeBonus: Double { Gear.shoes.first(where: { $0.id == boots })?.bonus ?? 0 }

    init() {
        mode = ControlMode(rawValue:defaults.string(forKey:"controlMode") ?? "") ?? .flick
        coins = max(0, defaults.integer(forKey: "coins"))
        best = max(0, defaults.integer(forKey: "best"))
        if let values = defaults.stringArray(forKey: "unlocked") { unlocked.formUnion(values) }
        if let value = defaults.string(forKey: "ball"), unlocked.contains(value), (Gear.balls+Gear.trophies).contains(where: { $0.id == value }) { ball = value }
        if let value = defaults.string(forKey: "shoes"), unlocked.contains(value), Gear.shoes.contains(where: { $0.id == value }) { shoes = value }
        if let data = defaults.data(forKey:"career.v2"),let saved = try? JSONDecoder().decode(Snapshot.self,from:data) {
            career = saved.career
            coins = saved.coins
            unlocked.formUnion(saved.unlocked)
            stage = saved.stage
            run = saved.run
            streak = saved.streak
            runID = saved.id
            day = saved.day
            if run.ended { gameOver = true }
            else if run.awarded > 0 { proceed() }
            if run.play == .daily && !gameOver && day != Int(Date().timeIntervalSince1970/86400) { resetRun(.daily,1) }
        }
        animateCoin()
    }
    func kick(dx: Double, dy: Double, predictedX: Double, predictedY: Double, width: Double) {
        guard mode == .flick, !busy, let shot = challenge.swipe(dx:dx,dy:dy,width:width,bonus:shoeBonus,drag:challenge.airDrag) else { return }
        launch(shot)
    }
    private func launch(_ shot:KickFlight) {
        flight = shot
        flightChallenge = challenge
        elapsed = 0
        start = ProcessInfo.processInfo.systemUptime
#if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
#endif
        timer = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect().sink { [weak self] _ in
            self?.tick()
        }
    }
    private func tick() {
        guard let flight, let start, let flightChallenge else { return }
        elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1.18
        let end = min(flight.landingTime, flight.crossingTime(flightChallenge)) + 0.44
        if elapsed >= end {
            elapsed = end
            timer?.cancel(); timer = nil
            let outcome = flight.result(flightChallenge)
            withAnimation(.spring(duration: 0.34)) { result = outcome }
            settle(outcome)
            if outcome.isGood {
#if os(iOS)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
#endif
            } else {
#if os(iOS)
                UINotificationFeedbackGenerator().notificationOccurred(.error)
#endif
            }
            save()
        }
    }
    private func settle(_ outcome:KickResult) {
        run.record(outcome)
        reward = 0
        if !outcome.isGood { streak = 0; return }
        streak += 1
        guard !isPractice else { return }
        career.made += 1
        career.longest = max(career.longest,challenge.yards)
        career.streak = max(career.streak,streak)
        reward = outcome.coins(in:run.play,prize:challenge.prize)
        best = max(best,score)
        if run.qualified {
            if run.points == 30 { career.perfect += 1 }
            if run.play == .career {
                career.highest = max(career.highest,stage+1)
                if stage <= 30 && stage%5 == 0 { unlocked.insert("award\(stage/5)") }
            }
            if run.won && run.play == .cup { career.cups += 1 }
        }
        coins += reward
    }
    private func proceed() {
        if run.qualified { stage += 1 }
        run.next()
    }
    func advance() {
        guard let result else { return }
        if run.ended { gameOver = true }
        else if result.isGood { proceed() }
        resetTiming()
        self.result = nil; flight = nil; elapsed = 0; flightChallenge = nil
        animateCoin()
        save()
    }
    func restart() { resetRun(run.play,stage) }
    private func resetRun(_ play:Play,_ practice:Int) {
        timer?.cancel(); timer = nil
        day = Int(Date().timeIntervalSince1970/86400)
        switch play {
        case .career:stage = career.highest
        case .daily:stage = 1+day%30
        case .practice:stage = practice
        case .cup:stage = max(1,career.highest-2)
        default:stage = 1
        }
        resetTiming()
        run = RunScore(play:play); flight = nil; elapsed = 0
        streak = 0; reward = 0
        runID = UUID().uuidString.lowercased()
        result = nil; gameOver = false; flightChallenge = nil
        animateCoin()
        save()
    }
    func equip(_ gear: Gear, isBall: Bool) {
        guard canShop else { return }
        if !unlocked.contains(gear.id) {
            guard gear.cost > 0, coins >= gear.cost else { return }
            coins -= gear.cost; unlocked.insert(gear.id)
        }
        if isBall { ball = gear.id } else { shoes = gear.id }
        save()
#if os(iOS)
        UISelectionFeedbackGenerator().selectionChanged()
#endif
    }
    private struct Snapshot:Codable {
        var career:Career, run:RunScore, stage:Int, streak:Int, day:Int, id:String, coins:Int, unlocked:Set<String>
    }
    private func save() {
        let snap = Snapshot(career:career,run:run,stage:stage,streak:streak,day:day,id:runID,coins:coins,unlocked:unlocked)
        if let data = try? JSONEncoder().encode(snap) { defaults.set(data,forKey:"career.v2") }

        defaults.set(coins, forKey: "coins")
        defaults.set(best, forKey: "best")
        defaults.set(Array(unlocked), forKey: "unlocked")
        defaults.set(ball, forKey: "ball")
        defaults.set(shoes, forKey: "shoes")
    }
}

struct GlobalScore:Decodable,Identifiable {
    let id:String, initials:String, score:Int
    var field:Int?, device:String?, mine:Bool?
}
struct PlayerBoard:View {
    @ObservedObject var game:GameModel
    let browsing:Bool
    let close:()->Void
    @State private var view = "Career"
    @State private var rows:[GlobalScore] = []
    @State private var initials = ""
    @State private var loading = false; @State private var posted = false; @State private var failed = false
    private let views = ["Career","Best","Weekly","Daily","Longest","Streak","High scores"]
    private var device:String {
#if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad":"iPhone"
#elseif os(tvOS)
        "TV"
#else
        "Watch"
#endif
    }
    @MainActor func load(_ post:Bool = false) async {
        guard !loading else {return}
        loading = true; failed = false; rows = []
        defer { loading = false }
        if post { view = "Career" }
        let path = view=="High scores" ? "scores":"rankings?view="+view
        var req = URLRequest(url:URL(string:"https://flick.n0v8v.com/api/"+path)!,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:12)
        do {
            if post {
                guard !browsing,!game.isPractice,!posted,initials.count==3 else {return}
                let key = UserDefaults.standard.string(forKey:"rankKey") ?? UUID().uuidString.lowercased()
                UserDefaults.standard.set(key,forKey:"rankKey")
                req.httpMethod = "POST"
                req.setValue("application/json",forHTTPHeaderField:"Content-Type")
                let payload:[String:Any] = ["player":key,"id":game.runID,"initials":initials,"score":game.score,"round":game.run.round,"field":game.career.highest,"device":device,"mode":game.run.play.rawValue,"longest":game.career.longest,"streak":game.career.streak,"date":game.day]
                req.httpBody = try JSONSerialization.data(withJSONObject:payload)
            }
            let (data,response) = try await URLSession.shared.data(for:req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {throw URLError(.badServerResponse)}
            rows = try JSONDecoder().decode([GlobalScore].self,from:data)
            if post {posted = true}
        } catch {failed = true}
    }
    private var boardSummary: String {
        let count = rows.count
        if view == "High scores" {
            return "Original scores · Showing \(count) of up to 10"
        }
        let metric = ["Career":"Highest field, then best score", "Best":"Best score",
                      "Weekly":"Last 7 days", "Daily":"Daily challenge (UTC)",
                      "Longest":"Longest kick", "Streak":"Best streak"][view] ?? view
        return "\(metric) · \(count) \(count == 1 ? "player" : "players") · Top 100"
    }
    var body:some View {
        VStack {
            ScrollView {
                VStack(spacing:12) {
                    Label("Player rankings",systemImage:"trophy.fill").font(.headline).foregroundStyle(.yellow)
                    #if os(iOS)
                    RankingLinks(game: game)
                    #endif
                    if !browsing {
                        Text("\(game.score) pts · Best \(game.best)").font(.headline)
                        if game.isPractice { Text("Practice complete") }
                        else if posted { Text("Posted").foregroundStyle(.green) }
                        else {
                            Text("Share initials, score, career field, records and device type with a random player ID per install.").font(.caption)
                            TextField("ABC",text:$initials).multilineTextAlignment(.center).padding(8).background(.gray.opacity(0.2),in:Capsule())
                                .onChange(of:initials) { _,s in initials = String(s.uppercased().filter{$0.isASCII && $0.isLetter}.prefix(3)) }
                            Button("Post score") { Task { await load(true) } }.disabled(loading || initials.count != 3)
                        }
                    }
                    PrivacyAccess()
                    Button(view=="High scores" ? "Career rankings":"View original high scores") {
                        view = view=="High scores" ? "Career":"High scores"
                    }.disabled(loading)
                    Picker("Standings",selection:$view) {
                        ForEach(views,id:\.self) { Text($0).tag($0) }
                    }.disabled(loading).onChange(of:view) { _,_ in if !loading {Task {await load()} } }
                    if !loading && !failed {
                        Text(boardSummary).font(.caption).multilineTextAlignment(.center)
                    }
                    if loading { ProgressView() }
                    else if failed { Button("Connection failed · Retry") { Task { await load() } } }
                    else if rows.isEmpty { Text(view=="Career" ? "No career entries yet. Your original high scores are still available above.":"No entries yet") }
                    ForEach(Array(rows.enumerated()),id:\.offset) { i,r in
                        HStack {
                            Text("\(i+1)  "+r.initials).bold()
                            if let device=r.device {Text(device).font(.caption)}
                            Spacer()
                            if view=="Career",let f=r.field {Text("F\(f)").foregroundStyle(.green)}
                            Text("\(r.score)"+(view=="Longest" ? " yd":"")).bold()
                        }.minimumScaleFactor(0.6).lineLimit(1).monospacedDigit().padding(6).background(.gray.opacity(0.15),in:RoundedRectangle(cornerRadius:10))
                        #if os(tvOS)
                        .focusable()
                        #endif
                    }
                }.padding()
            }
            Button(browsing ? "Back to game":"Play again",action:close).buttonStyle(.borderedProminent).disabled(loading && !browsing)
        }.preferredColorScheme(.dark).task { await load() }
    }
}

struct PrivacyAccess: View {
    @State private var showing = false
    var body: some View {
        #if os(iOS)
        Link("Privacy policy", destination: URL(string:"https://flick.n0v8v.com/privacy/")!)
            .font(.footnote.bold()).frame(minHeight:36)
        #else
        Button("Privacy policy") { showing = true }
            .sheet(isPresented:$showing) {
                VStack {
                    ScrollView {
                        VStack(alignment:.leading,spacing:12) {
                            Text("Endzone Flick privacy").font(.headline)
                            Text("Your gear and coins stay on this device. No login, advertising or tracking.")
                            Text("Opening standings contacts flick.n0v8v.com. Netlify handles requests and uses IP addresses to limit abuse.")
                            Text("Posting is optional. Initials, points, field, records, mode, device type and random IDs are retained until removal. Rankings link submissions per installation. Choose Play again to skip.")
                            Text("For support or removal, email arpyc@icloud.com with the letters and points.")
                            Text("flick.n0v8v.com/privacy/")
                        }.padding()
                    }
                    #if os(tvOS)
                    .focusable()
                    #endif
                    Button("Done") { showing = false }
                }
            }
        #endif
    }
}

extension GameModel {
    var selectedColor:Color {
        if let i = Gear.trophies.firstIndex(where:{$0.id == ball}) {
            return [Color.brown,.mint,.cyan,.red,.purple,.orange][i]
        }
        switch ball {
        case "white":return .white
        case "gold":return .yellow
        case "blue":return .blue
        default:return Color(red:0.57,green:0.25,blue:0.11)
        }
    }
}

struct Training: View {
    @ObservedObject var game:GameModel
    private let accent = Color(red:0.79,green:0.99,blue:0.27)
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("KICKER  •  LV \(1+game.career.levels.values.reduce(0){$0+$1-1})").font(.headline).foregroundStyle(accent)
            Text("\(game.career.made) makes   ·   \(game.career.longest) yd best   ·   \(game.career.streak) streak").font(.caption)
            if !game.career.titles.isEmpty {
                Text(game.career.titles.joined(separator:"  •  ")).font(.caption.bold()).foregroundStyle(.yellow)
            }
            if game.run.play == .daily { Text("Daily uses standard gear and skills.").font(.caption) }
            Text("Only coin hits pay. Stars give 5, gold targets 10 and diamonds 25. Practice earns no coins.").font(.caption).foregroundStyle(.secondary)
            ForEach(Skill.allCases,id:\.self) { skill in
                let level = game.career.level(skill)
                let price = game.career.cost(skill)
                VStack(alignment:.leading,spacing:6) {
                    HStack {
                        Text(skill.rawValue).font(.headline)
                        Spacer()
                        Text("\(level)/20").monospacedDigit().font(.caption.bold())
                    }
                    ProgressView(value:Double(level),total:20).tint(accent)
                    Text(skill.effect).font(.caption).foregroundStyle(.secondary)
                    Button(price == 0 ? "MAX LEVEL" : "Upgrade to \(level+1)  ·  \(price) coins") { game.upgrade(skill) }
                        .font(.caption.bold()).buttonStyle(.bordered).tint(accent)
                        .disabled(!game.canShop || price == 0 || price > game.coins)
                }.padding(12).background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:15))
            }
        }
    }
}

struct TourMenu: View {
    @ObservedObject var game:GameModel
    var previewOnly = false
    let close:()->Void
    @State private var choice:Play = .career
    private let accent = Color(red:0.79,green:0.99,blue:0.27)
    var body:some View {
        LazyVStack(alignment:.leading,spacing:12) {
            Text("FIELD \(game.career.highest)   /   \(Venue(number:game.career.highest).division.uppercased())").font(.headline).foregroundStyle(accent)
            if previewOnly {
                Text("Earn 25 points in a career field to unlock the next stadium. Choose an unlocked field under Play to practice.").font(.subheadline)
            } else {
                if !game.canChoose { Text("Restart your run to switch modes.").font(.caption) }
                ForEach(Play.allCases,id:\.self) { item in
                    Button {
                        choice = item
                        if item != .practice { game.choose(item); close() }
                    } label: {
                        HStack {
                            VStack(alignment:.leading,spacing:4) {
                                Text(item.rawValue).font(.headline)
                                Text(item.help).font(.caption).fixedSize(horizontal:false,vertical:true)
                            }
                            Spacer()
                            Image(systemName:item == choice ? "checkmark.circle.fill":"chevron.right")
                        }.padding(10).background(accent.opacity(item == choice ? 0.2:0.06),in:RoundedRectangle(cornerRadius:14))
                    }.disabled(!game.canChoose)
                }
                Text("PRACTICE FIELDS").font(.headline).foregroundStyle(accent)
            }
            ForEach(1...max(30,game.career.highest),id:\.self) { number in
                let venue = Venue(number:number)
                let locked = number > game.career.highest
                if number%5 == 1 { Text(venue.division.uppercased()).font(.caption.bold()).foregroundStyle(.secondary) }
                Button { game.choose(.practice,practice:number); close() } label: {
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text("\(number)  ·  \(venue.name)").font(.headline)
                            Text(venue.surface.rawValue+"  ·  "+venue.climate+(venue.wide ? "  ·  Wide hashes":"")).font(.caption)
                        }
                        Spacer()
                        Image(systemName:locked ? "lock.fill" : (previewOnly ? "lock.open.fill" : "play.circle.fill"))
                            .foregroundStyle(locked ? Color.yellow : accent)
                            .accessibilityLabel(locked ? "Locked" : "Unlocked")
                    }.padding(12)
                    #if os(iOS)
                    .frame(minHeight:92).background {
                        GeometryReader { geo in
                            Image(uiImage:venue.field.photo).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped()
                                .overlay(.black.opacity(0.58))
                        }
                    }.clipShape(RoundedRectangle(cornerRadius:14))
                    #endif
                }.disabled(previewOnly || locked || !game.canChoose)
            }
        }
        #if os(iOS)
        .buttonStyle(.plain)
        #endif
        .onAppear { choice = game.run.play }
    }
}
