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
    var nextField: Field { field.next }
    var canChoose: Bool { !busy && score == 0 && run.misses == 0 }
    @Published private(set) var coins = 0
    @Published private(set) var best = 0
    @Published private(set) var unlocked: Set<String> = ["classic", "rookie"]
    @Published private(set) var ball = "classic"
    @Published private(set) var shoes = "rookie"
    @Published private(set) var flight: KickFlight?
    @Published private(set) var elapsed = 0.0
    @Published private(set) var result: KickResult?
    @Published private(set) var gameOver = false
    @Published private(set) var field = Field.dome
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
        launch(TimingAim(horizontal:lockedDirection,vertical:aim.vertical).shot(challenge,drag:field.drag))
    }
    func choose(_ f: Field) {
        guard canChoose else { return }
        field = f
        resetTiming()
    }
    private var start: TimeInterval?
    private var timer: AnyCancellable?
    private let defaults = UserDefaults.standard
    private var flightChallenge: Challenge?
    @Published private var spot = 0
    var challenge: Challenge {
        var c = field.challenge(level)
        c.spot = spot
        return c
    }
    private func moveCoin() { spot = (spot + 1) % Challenge.spots.count }
    var busy: Bool { flight != nil || result != nil || gameOver }
    var shoeBonus: Double { Gear.shoes.first(where: { $0.id == shoes })?.bonus ?? 0 }

    init() {
        mode = ControlMode(rawValue:defaults.string(forKey:"controlMode") ?? "") ?? .flick
        coins = max(0, defaults.integer(forKey: "coins"))
        best = max(0, defaults.integer(forKey: "best"))
        if let values = defaults.stringArray(forKey: "unlocked") { unlocked.formUnion(values) }
        if let value = defaults.string(forKey: "ball"), unlocked.contains(value), Gear.balls.contains(where: { $0.id == value }) { ball = value }
        if let value = defaults.string(forKey: "shoes"), unlocked.contains(value), Gear.shoes.contains(where: { $0.id == value }) { shoes = value }
    }
    func kick(dx: Double, dy: Double, predictedX: Double, predictedY: Double, width: Double) {
        guard mode == .flick, !busy, let shot = challenge.swipe(dx:dx,dy:dy,width:width,bonus:shoeBonus,drag:field.drag) else { return }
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
            run.record(outcome)
            if outcome.isGood {
                if outcome.hasCoin { coins += 1 }
                best = max(best, score)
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
    func advance() {
        guard let result else { return }
        if run.ended {
            gameOver = true
        } else if result.isGood {
            if run.qualified {
                field = nextField

            }
            run.next()
            moveCoin()
        }
        resetTiming()
        self.result = nil; flight = nil; elapsed = 0; flightChallenge = nil
    }
    func restart() {
        moveCoin()
        timer?.cancel(); timer = nil
        field = .dome
        resetTiming()
        run = RunScore(); flight = nil; elapsed = 0
        result = nil; gameOver = false; flightChallenge = nil
    }
    func equip(_ gear: Gear, isBall: Bool) {
        guard !busy else { return }
        if !unlocked.contains(gear.id) {
            guard coins >= gear.cost else { return }
            coins -= gear.cost; unlocked.insert(gear.id)
        }
        if isBall { ball = gear.id } else { shoes = gear.id }
        save()
#if os(iOS)
        UISelectionFeedbackGenerator().selectionChanged()
#endif
    }
    private func save() {
        defaults.set(coins, forKey: "coins")
        defaults.set(best, forKey: "best")
        defaults.set(Array(unlocked), forKey: "unlocked")
        defaults.set(ball, forKey: "ball")
        defaults.set(shoes, forKey: "shoes")
    }
}

struct GlobalScore: Codable, Identifiable {
    let id:String
    let initials:String
    let score:Int

    static func fetch(entry:GlobalScore?, round:Int, session:URLSession = .shared) async throws -> [GlobalScore] {
        var request = URLRequest(url:URL(string:"https://flick.n0v8v.com/api/scores")!,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:9)
        if let entry {
            request.httpMethod = "POST"
            request.setValue("application/json",forHTTPHeaderField:"Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject:[
                "id":entry.id,"score":entry.score,"round":round,"initials":entry.initials
            ])
        }
        let (data,response) = try await session.data(for:request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode([GlobalScore].self,from:data)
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
                            Text("Your best score and coins stay on this device. No login, advertising or tracking.")
                            Text("Opening standings contacts flick.n0v8v.com. Netlify handles requests and uses IP addresses to limit abuse.")
                            Text("Posting is optional. Three letters, points and a random run ID are stored until removal and may appear publicly. Your round is sent to validate the score. Choose Play again to skip.")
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
