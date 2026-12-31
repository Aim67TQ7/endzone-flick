import SwiftUI

@main struct ConsoleApp: App {
    var body: some Scene { WindowGroup { Kickoff { ConsoleGame() } } }
}

struct ConsoleGame: View {
    @StateObject private var game = GameModel()
    private let lime = Color(red:0.79, green:0.99, blue:0.27)
    @State private var viewing = false
    var call:String {
        if game.gameOver { return "PLAY AGAIN" }
        if let result=game.result {
            if game.run.ended { return "FINAL SCORE" }
            if game.run.qualified { return "NEXT FIELD" }
            return result.isGood ? "NEXT KICK" : "RETRY"
        }
        return game.busy ? "KICK" : game.lockedDirection == nil ? "LOCK AIM" : "KICK"
    }
    func press() {
        if game.gameOver { game.restart() }
        else if game.result != nil { game.advance() }
        else { game.timedKick(game.aim(at:Date())) }
    }
    var wind:String {
        let wind = game.challenge.wind
        return wind == 0 ? "CALM" : "\(wind < 0 ? "←" : "→") \(Int(abs(wind))) MPH"
    }
    var field:some View {
        StadiumView(field:game.field,challenge:game.challenge,flight:game.flight,time:game.elapsed,ballColor:Color(red:0.57,green:0.25,blue:0.11))
            .overlay {
                if !game.busy {
                    TimelineView(.animation(minimumInterval:1/30)) { tick in
                        TimingBars(aim:game.aim(at:tick.date),challenge:game.challenge,directionLocked:game.lockedDirection != nil)
                        #if os(watchOS)
                            .frame(width:320,height:275).scaleEffect(0.41).frame(width:132,height:113).frame(maxHeight:.infinity,alignment:.bottom)
                        #endif
                    }
                }
            }
            .clipped()
    }
    var body: some View {
        if game.gameOver || viewing {
            ConsoleBoard(score:game.score, round:game.run.round, best:game.best, ended:game.gameOver) {
                if game.gameOver { game.restart() }
                viewing = false
            }
        } else {
            screen.onAppear { game.selectMode(.timing) }
        }
    }
    #if os(watchOS)
    var screen:some View {
        VStack(spacing:0) {
            HStack(spacing:2) {
                Button { viewing = true } label: {
                    Image(systemName:"trophy.fill").frame(width:36,height:34).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Global leaderboard")
                Text("\(game.challenge.yards) YD   \(wind)")
                .font(.system(size:11,weight:.bold)).foregroundStyle(lime)
                    Spacer()
            }.padding(.leading,12).foregroundStyle(lime).frame(height:34)
            VStack(spacing:0) {
            field.overlay {
                if game.result != nil || game.gameOver {
                    VStack(spacing:3) {
                        Text(game.gameOver ? "BEST  \(game.best)" : game.result?.label ?? "").foregroundStyle(lime)
                        Text("\(game.score) PTS  •  \(call)")
                    }.font(.system(size:13,weight:.heavy,design:.rounded)).minimumScaleFactor(0.62).lineLimit(1)
                        .padding(7).background(.black.opacity(0.94),in:RoundedRectangle(cornerRadius:11))
                }
            }
            let step = game.busy ? "K\(game.run.kick)" : game.lockedDirection == nil ? "AIM" : "DISTANCE"
            Text("\(step)  •  \(game.run.points)/25  •  \(game.run.misses) MISS")
                .lineLimit(1).minimumScaleFactor(0.75)
                .font(.system(size:11,weight:.bold)).monospacedDigit().frame(height:30).padding(.bottom,4)
        }
        .contentShape(Rectangle()).onTapGesture { press() }
        .accessibilityElement(children:.combine).accessibilityLabel("\(call), \(game.score) points").accessibilityAction { press() }
        }.ignoresSafeArea()
    }
    #else
    var screen:some View {
        HStack(spacing:48) {
            field.clipShape(RoundedRectangle(cornerRadius:36))
            VStack(alignment:.leading,spacing:14) {
                Text("ENDZONE ")+Text("FLICK").foregroundColor(lime)
                Text(game.field.name.uppercased()).font(.title2.bold()).foregroundStyle(lime)
                Text("\(game.challenge.yards) YD   \(wind)").font(.headline)
                Text(game.field.climate).font(.body)
                Divider()
                Text("\(game.score) PTS").font(.largeTitle.bold())
                Text("Round \(game.run.round)   •   \(game.run.points)/25")
                Text("Kick \(game.run.kick)/10   •   Misses \(game.run.misses)/5")
                Text("Best \(game.best)   •   Coins \(game.coins)").foregroundStyle(.secondary)
                Spacer(minLength:0)
                Text(game.gameOver ? "GAME OVER" : game.result?.label ?? (game.lockedDirection == nil ? "Press Select to lock horizontal aim." : "Press Select to set distance and kick."))
                    .font(.headline).foregroundStyle(lime).minimumScaleFactor(0.7)
                Button(action:press) { Text(call).font(.headline).frame(maxWidth:.infinity) }
                    .disabled(game.flight != nil && game.result == nil)
                Button { viewing = true } label: {
                    Label("Leaderboard",systemImage:"trophy.fill").font(.headline).frame(maxWidth:.infinity)
                }.disabled(game.flight != nil && game.result == nil)
            }.font(.system(size:32,weight:.bold,design:.rounded)).monospacedDigit().frame(width:484)
        }.padding(26).background(Color(red:0.035,green:0.07,blue:0.085).ignoresSafeArea()).preferredColorScheme(.dark)
    }
    #endif
}

struct ConsoleBoard: View {
    let score:Int
    let round:Int
    let best:Int
    let ended:Bool
    let close:()->Void
    @State private var runID = UUID().uuidString.lowercased()
    @State private var rows:[GlobalScore] = []
    @State private var initials = ""
    @State private var loading = true
    @State private var posted = false
    @State private var failed = false
    @State private var pending:GlobalScore?
    private let lime = Color(red:0.79,green:0.99,blue:0.27)

    @MainActor func fetch(post:Bool) async {
        if post {
            guard ended, !posted, !loading, initials.count == 3 else { return }
            pending = pending ?? GlobalScore(id:runID, initials:initials, score:score)
        }
        loading = true
        failed = false
        defer { loading = false }
        do {
            rows = try await GlobalScore.fetch(entry:post ? pending : nil, round:round)
            if post || rows.contains(where:{$0.id == runID}) { posted = true }
        } catch { failed = true }
    }

    var controls:some View {
        VStack(spacing:10) {
            Label("Global top 10",systemImage:"trophy.fill").foregroundStyle(lime).font(.headline)
            if ended {
                Text("\(score) PTS").font(.title.bold())
                Text("Round \(round) • Best \(best)").font(.caption)
                if posted {
                    Text(rows.contains{$0.id == runID} ? "You made the top 10!" : "Posted • Outside top 10").foregroundStyle(lime)
                } else {
                    Text("Share your score publicly with 3 initials").font(.caption).multilineTextAlignment(.center)
                    if pending == nil {
                        TextField("ABC",text:$initials).onChange(of:initials) { _,value in
                            initials = String(value.uppercased().filter{$0.isASCII && $0.isLetter}.prefix(3))
                        }
                    }
                    Button(pending == nil ? "Post score" : "Retry \(initials)") { Task { await fetch(post:true) } }
                        .disabled(loading || initials.count != 3)
                }
            }
            if loading { ProgressView() }
            if failed {
                Text(pending == nil ? "Board unavailable" : "Post unconfirmed").font(.caption)
                Button("Reload board") { Task { await fetch(post:false) } }
            }
            Button(ended ? "Play again" : "Back to game",action:close)
            PrivacyAccess()
        }
    }
    var standings:some View {
        VStack(spacing:8) {
            ForEach(Array(rows.prefix(10).enumerated()),id:\.element.id) { rank,row in
                HStack {
                    Text("\(rank+1)").foregroundStyle(.secondary)
                    Text(row.initials).tracking(2)
                    Spacer()
                    Text("\(row.score)")
                }.font(.headline).monospacedDigit().foregroundStyle(row.id == runID ? lime : .white)
                Divider()
            }
        }
    }
    var body:some View {
        Group {
            #if os(watchOS)
            ScrollView { controls; standings.padding(.horizontal,6) }
            #else
            HStack(spacing:120) {
                controls.frame(width:540)
                standings.frame(width:650)
            }.preferredColorScheme(.dark)
            .onExitCommand { if !ended { close() } }
            #endif
        }.task { await fetch(post:false) }
    }
}
