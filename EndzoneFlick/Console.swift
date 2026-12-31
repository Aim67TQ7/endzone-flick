import SwiftUI

@main struct ConsoleApp: App {
    var body: some Scene { WindowGroup { Kickoff { ConsoleGame() } } }
}

struct ConsoleGame: View {
    @StateObject private var game = GameModel()
    private let lime = Color(red:0.79, green:0.99, blue:0.27)
    @State private var viewing = false
    @State private var menu = false
    var locker:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Button("Back to field") { menu = false }
                Text("\(game.coins) coins · \(game.venue.name)").font(.headline)
                TourMenu(game:game) { menu=false }
                Training(game:game)
                ForEach(Gear.shoes+Gear.balls+Gear.trophies) { item in
                    let owned = game.unlocked.contains(item.id)
                    let selected = item.id == game.ball || item.id == game.shoes
                    Button(item.name + (selected ? " ✓":owned ? " · Equip":item.cost==0 ? " · Locked":" · \(item.cost) coins")) {
                        game.equip(item,isBall:!Gear.shoes.contains{$0.id == item.id})
                    }.disabled(selected || !game.canShop || (!owned && (item.cost==0 || item.cost>game.coins)))
                    Text(item.detail).font(.caption)
                }
            }.padding()
        }
    }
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
        return wind == 0 ? "CALM" : "\(wind < 0 ? "←" : "→") \(game.windText)"
    }
    var field:some View {
        StadiumView(field:game.field,challenge:game.challenge,flight:game.flight,time:game.elapsed,ballColor:game.selectedColor)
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
            PlayerBoard(game:game,browsing:!game.gameOver) {
                if game.gameOver { game.restart() }
                viewing = false
            }
        } else {
            screen.sheet(isPresented:$menu) { locker }.onAppear { game.selectMode(.timing) }
        }
    }
    #if os(watchOS)
    var screen:some View {
        VStack(spacing:0) {
            HStack(spacing:2) {
                Button { viewing = true } label: {
                    Image(systemName:"trophy.fill").frame(width:36,height:34).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Global leaderboard")
                Button { menu = true } label: { Text("\(game.challenge.yards) YD \(wind) ☰").lineLimit(1).minimumScaleFactor(0.6) }.buttonStyle(.plain).disabled(game.busy)
                .font(.system(size:11,weight:.bold)).foregroundStyle(lime)
                    Spacer()
            }.padding(.leading,12).foregroundStyle(lime).frame(height:34)
            VStack(spacing:0) {
            field.overlay {
                if game.result != nil || game.gameOver {
                    VStack(spacing:3) {
                        Text(game.gameOver ? "BEST  \(game.best)" : (game.result == .short && game.challenge.nearLimit ? game.strengthHint : game.result?.label) ?? "").foregroundStyle(lime)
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
                Text(game.venue.name.uppercased()).font(.title2.bold()).foregroundStyle(lime)
                Text("\(game.challenge.yards) YD   \(wind)").font(.headline)
                Text(game.venue.surface.rawValue+" · "+game.run.play.rawValue).font(.body)
                Divider()
                Text("\(game.score) PTS").font(.largeTitle.bold())
                Text("Round \(game.run.round)   •   \(game.run.points)/25")
                Text("Kick \(game.run.kick)/10   •   Misses \(game.run.misses)/5")
                Text("Best \(game.best)   •   Coins \(game.coins)").foregroundStyle(.secondary)
                Spacer(minLength:0)
                Text(game.gameOver ? "GAME OVER" : (game.result == .short && game.challenge.nearLimit ? game.strengthHint : game.result?.label) ?? (game.lockedDirection == nil ? "Press Select to lock horizontal aim." : "Press Select to set distance and kick."))
                    .font(.headline).foregroundStyle(lime).minimumScaleFactor(0.7)
                Button(action:press) { Text(call).font(.headline).frame(maxWidth:.infinity) }
                    .disabled(game.flight != nil && game.result == nil)
                Button("Play & upgrades") { menu = true }.disabled(game.busy)
                Button { viewing = true } label: {
                    Label("Rankings",systemImage:"trophy.fill").font(.headline).frame(maxWidth:.infinity)
                }.disabled(game.flight != nil && game.result == nil)
            }.font(.system(size:32,weight:.bold,design:.rounded)).monospacedDigit().frame(width:484)
        }.padding(26).background(Color(red:0.035,green:0.07,blue:0.085).ignoresSafeArea()).preferredColorScheme(.dark)
    }
    #endif
}
