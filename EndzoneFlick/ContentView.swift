import SwiftUI

private let lime = Color(red: 0.79, green: 0.99, blue: 0.27)
private let panel = Color(red: 0.08, green: 0.13, blue: 0.15)

struct ContentView: View {
    @StateObject private var game = GameModel()
    @State private var confirmRestart = false
    @State private var showBoard = false
    @State private var showFields = false
    @State private var showShop = false

    var body: some View {
        GeometryReader { area in
            let wide = area.size.width > area.size.height * 1.12 && area.size.width > 660
            if wide {
                HStack(spacing:18) {
                    playfield
                    VStack(spacing:14) {
                        header
                        stats
                        if area.size.height > 490 {
                            Spacer()
                            Text(game.field.name.uppercased()).font(.title.bold()).foregroundStyle(lime)
                            Text(game.field.climate).foregroundStyle(.secondary)
                            Text("Score 25 in 10 kicks to advance.").font(.headline)
                        }
                        Spacer(minLength:0)
                        controls
                        footer
                    }.frame(width:min(420,max(333,area.size.width*0.34)))
                }.padding(.horizontal,14).padding(.vertical,6)
            } else {
                VStack(spacing:8) {
                    header
                    stats
                    playfield
                    controls
                    footer
                }.padding(.horizontal,14).padding(.vertical,8)
            }
        }
        .background(Color(red: 0.035, green: 0.07, blue: 0.085).ignoresSafeArea())
        .sheet(isPresented:$showBoard) {
            GlobalBoard(score:game.score, round:game.run.round, best:game.best, browsing:true) { showBoard = false }
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: .constant(game.gameOver)) {
            GlobalBoard(score:game.score, round:game.run.round, best:game.best, replay:game.restart)
                .interactiveDismissDisabled()
        }
        .sheet(isPresented:$showFields) { picker }
        .sheet(isPresented: $showShop) { shop.presentationDragIndicator(.visible) }
    }

    private var playfield: some View {
            GeometryReader { geo in
                ZStack {
                    StadiumView(field: game.field, challenge: game.challenge, flight: game.flight, time: game.elapsed, ballColor: ballColor)
                    VStack {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(game.field.name.uppercased()).font(.caption.bold()).foregroundStyle(lime)
                                Text("\(game.challenge.yards) YD").font(.system(size: 26, weight: .black, design: .rounded))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                HStack(spacing: 5) {
                                    Image(systemName: game.challenge.wind < 0 ? "arrow.left" : game.challenge.wind > 0 ? "arrow.right" : "minus")
                                    Text("\(Int(abs(game.challenge.wind))) MPH")
                                }.font(.system(.subheadline, design: .monospaced).bold())
                                Text(game.field.climate.uppercased()).font(.caption2.bold()).foregroundStyle(.white.opacity(0.55))
                            }
                        }
                        .padding(12)
                        .background(.black.opacity(0.58), in: RoundedRectangle(cornerRadius: 16))
                        Spacer(minLength:0)
                    }.padding(10).allowsHitTesting(false)
                    if game.mode == .timing && !game.busy {
                        TimelineView(.animation(minimumInterval:1/60,paused:showShop || showBoard || showFields || confirmRestart)) { clock in
                            TimingBars(aim:game.aim(at:clock.date),challenge:game.challenge,directionLocked:game.lockedDirection != nil)
                        }
                    }

                }
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.12)))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 9, coordinateSpace: .local)
                    .onEnded { value in
                        game.kick(dx: Double(value.translation.width), dy: Double(value.translation.height),
                                  predictedX: Double(value.predictedEndTranslation.width), predictedY: Double(value.predictedEndTranslation.height),
                                  width: Double(min(geo.size.width,geo.size.height*0.85)))
                    })
                .overlay {
                    if let result = game.result {
                        resultCard(result).transition(.scale(scale:0.9).combined(with:.opacity))

                    }
                }
            }
    }

    private var picker: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:12) {
                    ForEach(Field.tour) { field in
                        Button {
                            game.choose(field)
                            showFields = false
                        } label: {
                            ZStack(alignment:.bottomLeading) {
                                GeometryReader { geo in
                                    Image(uiImage:field.photo).resizable().scaledToFill()
                                        .frame(width:geo.size.width,height:geo.size.height)
                                        .clipped()
                                }
                                LinearGradient(colors:[.clear,.black.opacity(0.93)],startPoint:.top,endPoint:.bottom)
                                HStack {
                                    VStack(alignment:.leading,spacing:5) {
                                        Text("\(field.rank+1)  ·  \(field.name)").font(.title2.bold())
                                        Label(field.climate,systemImage:field.symbol).font(.subheadline.bold())
                                    }
                                    Spacer()
                                    if field == game.field { Image(systemName:"checkmark.circle.fill").font(.title).foregroundStyle(lime) }
                                }.padding(16)
                            }.frame(height:134).clipShape(RoundedRectangle(cornerRadius:18))
                        }.buttonStyle(.plain)
                    }
                }.padding()
            }.navigationTitle("Fields · Easiest to hardest").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showFields=false } } }
        }
    }
    private var ballColor: Color {
        switch game.ball {
        case "white": return .white
        case "gold": return .yellow
        case "blue": return Color(red: 0.14, green: 0.5, blue: 0.92)
        default: return Color(red: 0.57, green: 0.25, blue: 0.11)
        }
    }
    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("ENDZONE").font(.system(size: 25, weight: .black, design: .rounded)).tracking(-1)
                Text("FLICK").font(.system(size: 15, weight: .black, design: .rounded)).tracking(5).foregroundStyle(lime)
            }
            Spacer()
            Button { showFields = true } label: {
                Label("FIELDS",systemImage:"map.fill").font(.caption.bold())
                    .padding(11).background(panel,in:Capsule())
            }.buttonStyle(.plain).disabled(!game.canChoose)
            Button { showShop = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "circle.hexagongrid.fill").foregroundStyle(.yellow)
                    Text("\(game.coins)").font(.title3.monospacedDigit().bold())
                    Text("GEAR").lineLimit(1).minimumScaleFactor(0.7).font(.caption.bold()).foregroundStyle(.white.opacity(0.65))
                }.padding(12).background(panel, in: Capsule())
            }.buttonStyle(.plain).disabled(game.busy)
            .accessibilityLabel("Gear shop, \(game.coins) coins")
        }
    }
    private var stats: some View {
        VStack(spacing:7) {
            HStack(spacing:0) {
                metric("TOTAL", "\(game.score)")
                metric("ROUND \(game.run.round)", "\(game.run.points)/25")
                metric("KICK", "\(game.run.kick)/10")
                metric("MISSES", "\(game.run.misses)/5")
            }
            HStack(spacing:5) {
                ForEach(0..<10) { i in
                    Capsule().fill(i < game.run.kick-1 || (i == game.run.kick-1 && game.run.awarded>0) ? lime : i == game.run.kick-1 ? .white : .white.opacity(0.17)).frame(height:4)
                }
            }.padding(.horizontal,14)
        }.padding(.vertical,9).background(panel,in:RoundedRectangle(cornerRadius:15))
    }
    private func metric(_ title:String,_ value:String) -> some View {
        VStack(spacing:2) {
            Text(title).font(.caption2.bold()).foregroundStyle(.white.opacity(0.67))
            Text(value).font(.system(size:22,weight:.heavy,design:.rounded)).monospacedDigit()
        }.frame(maxWidth:.infinity)
    }
    private var controls: some View {
        HStack(spacing:10) {
            HStack(spacing:2) {
                ForEach(ControlMode.allCases,id: \.self) { mode in
                    Button {
                        game.selectMode(mode)
                    } label: {
                        Text(mode.rawValue).font(.subheadline.bold()).lineLimit(1)
                            .frame(maxWidth:.infinity,minHeight:42)
                            .foregroundStyle(game.mode == mode ? Color.black : Color.white)
                            .background(game.mode == mode ? lime : Color.clear,in:RoundedRectangle(cornerRadius:10))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(game.mode == mode ? .isSelected : [])
                }
            }.padding(3).background(panel,in:RoundedRectangle(cornerRadius:13)).disabled(game.busy)
            if game.mode == .timing {
                TimelineView(.animation(minimumInterval:1/60,paused:game.busy || showShop || showBoard || showFields || confirmRestart)) { clock in
                    let aim = game.aim(at:clock.date)
                    let aiming = game.lockedDirection == nil
                    let c = game.challenge
                    let probe = aiming ? TimingAim(horizontal:aim.horizontal,vertical:(c.coinY-6.35)/7.1) : aim
                    let outcome = probe.outcome(c)
                    let color:Color = game.busy ? panel : outcome.hasCoin ? .yellow : outcome.isGood ? lime : panel
                    Button {
                        game.timedKick(game.aim(at:Date()))
                    } label: {
                        Text(game.busy ? "KICK" : aiming ? "1 · LOCK AIM" : "2 · KICK")
                        .font(.headline.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(color == panel ? Color.white : Color.black)
                        .frame(maxWidth:.infinity,minHeight:48)
                        .background(color,in:RoundedRectangle(cornerRadius:13))
                        .overlay(RoundedRectangle(cornerRadius:13).stroke(lime.opacity(0.65),lineWidth:1))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .accessibilityLabel(aiming ? "Lock direction" : "Set distance and kick")
                }.disabled(game.busy)
            } else {
                Text("Flick up to kick").font(.subheadline.bold()).foregroundStyle(.secondary)
                    .frame(maxWidth:.infinity)
            }
        }
    }
    private var footer: some View {
        HStack(spacing:8) {
            VStack(alignment:.leading,spacing:2) {
                Text("Try \(min(3,game.run.failedHere+1)) of 3   •   Best \(game.best)").font(.caption.bold())
                Text(game.mode == .timing ? (game.lockedDirection == nil ? "Lock horizontal aim. Gold marks the coin." : "Set distance on the vertical bar.") : "3 misses on one kick or 5 in a round ends play.").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Button { showBoard = true } label: {
                Label("Leaderboard",systemImage:"trophy.fill")
                    .font(.caption.bold()).foregroundStyle(lime).fixedSize()
                    .padding(.horizontal,10).frame(height:40).background(panel,in:Capsule())
            }.buttonStyle(.plain).disabled(game.flight != nil && game.result == nil)
            Button { confirmRestart = true } label: {
                Image(systemName:"arrow.counterclockwise").font(.title3.bold()).frame(width:44,height:44)
            }.buttonStyle(.plain).disabled(game.busy).accessibilityLabel("Restart game")
        }.padding(.horizontal,4)
        .confirmationDialog("Restart and clear this run’s score?",isPresented:$confirmRestart,titleVisibility:.visible) {
            Button("Restart game",role:.destructive) { game.restart() }
            Button("Cancel",role:.cancel) {}
        }
    }
    private func actionButton(_ title:String,action:@escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:8) {
                Text(title).font(.headline.bold())
                Image(systemName:"arrow.right").font(.headline)
            }
            .foregroundStyle(Color.black)
            .frame(maxWidth:.infinity,minHeight:54)
            .background(lime,in:RoundedRectangle(cornerRadius:14))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private var nextAction:String {
        if game.run.ended { return "See leaderboard" }
        if game.run.qualified { return "Next field" }
        return game.run.awarded > 0 ? "Next kick" : "Retry kick"
    }
    private var resultDetail:String {
        if game.run.failedHere == 3 { return "Three misses on this kick" }
        if game.run.misses >= 5 { return "Five misses this round" }
        if game.run.qualified { return "Up next · " + game.nextField.name }
        if game.run.ended { return "You needed 25 points" }
        if game.run.awarded > 0 { return "Kick \(game.run.kick) of 10 complete" }
        return "Try \(game.run.failedHere+1) of 3 · \(game.attempts) point\(game.attempts == 1 ? "" : "s") available"
    }
    private func resultCard(_ result: KickResult) -> some View {
        VStack(spacing:9) {
            Text(game.run.qualified ? "FIELD CLEARED" : result.label)
                .font(.system(size:27,weight:.black,design:.rounded)).foregroundStyle(result.isGood ? lime : .orange)
            if result.isGood {
                Text("+\(game.run.awarded) point\(game.run.awarded == 1 ? "" : "s")" + (result.hasCoin ? "   •   +1 coin" : "")).font(.title3.bold())
            }
            Text(resultDetail).font(.subheadline.bold())
            Text("Round \(game.run.points)/25    •    Total \(game.score)").font(.subheadline).foregroundStyle(.secondary)
            actionButton(nextAction) { game.advance() }
        }.padding(20).frame(maxWidth:325).background(panel,in:RoundedRectangle(cornerRadius:22)).padding(14)
    }
    private var shop: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Image(systemName: "circle.hexagongrid.fill").foregroundStyle(.yellow)
                        Text("\(game.coins) coins").font(.title2.bold())
                        Spacer()
                    }
                    Text("FOOTBALLS").font(.caption.bold()).tracking(2).foregroundStyle(lime)
                    ForEach(Gear.balls) { item in gearRow(item, isBall: true) }
                    Text("CLEATS").font(.caption.bold()).tracking(2).foregroundStyle(lime).padding(.top, 8)
                    ForEach(Gear.shoes) { item in gearRow(item, isBall: false) }
                }.padding(18)
            }.background(Color(red: 0.035, green: 0.07, blue: 0.085))
                .navigationTitle("Locker room")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showShop = false }.foregroundStyle(lime) } }
        }
    }
    private func gearRow(_ item: Gear, isBall: Bool) -> some View {
        let owned = game.unlocked.contains(item.id)
        let selected = (isBall ? game.ball : game.shoes) == item.id
        return HStack(spacing: 12) {
            Image(systemName: isBall ? "football.fill" : "shoe.fill")
                .font(.title2).foregroundStyle(lime).frame(width: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name).font(.headline)
                Text(item.detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(selected ? "EQUIPPED" : owned ? "EQUIP" : "\(item.cost) COINS") { game.equip(item, isBall: isBall) }
                .font(.caption.bold()).padding(9)
                .background(selected ? Color.gray.opacity(0.2) : lime, in: Capsule())
                .foregroundStyle(selected ? Color.white.opacity(0.65) : .black)
                .disabled(selected || (!owned && game.coins < item.cost))
                .opacity(!owned && game.coins < item.cost ? 0.4 : 1)
        }.padding(12).background(panel, in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct GlobalBoard: View {
    typealias Entry = GlobalScore
    let score:Int
    let round:Int
    let best:Int
    var browsing = false
    let replay:()->Void
    @State private var runID = UUID().uuidString.lowercased()
    @State private var rows:[Entry] = []
    @State private var initials = ""
    @State private var loading = true
    @State private var posted = false
    @State private var failed = false
    @FocusState private var focused:Bool

    @MainActor private func fetch(post:Bool) async {
        loading = true
        failed = false
        defer { loading = false }
        guard !post || !browsing else { return }
        do {
            let entry = post ? Entry(id:runID,initials:initials,score:score) : nil
            rows = try await GlobalScore.fetch(entry:entry,round:round)
            if post { posted = true }
        } catch { failed = true }
    }

    var body:some View {
        VStack(spacing:14) {
            ScrollView {
                VStack(spacing:13) {
                    Label("GLOBAL LEADERBOARD",systemImage:"trophy.fill")
                        .font(.headline.weight(.black)).foregroundStyle(lime)
                    if !browsing {
                        Text("\(score)").font(.system(size:60,weight:.black,design:.rounded))
                        Text("Final score  •  Round \(round)  •  Best \(best)").font(.subheadline.bold())
                        if posted {
                            Text(rows.contains{$0.id == runID} ? "You made the top 10!" : "Score posted · Outside the top 10")
                                .foregroundStyle(lime).font(.headline)
                        } else {
                            HStack(spacing:10) {
                                TextField("ABC",text:$initials)
                                    .focused($focused).accessibilityLabel("Initials")
                                    .keyboardType(.asciiCapable).textInputAutocapitalization(.characters)
                                    .autocorrectionDisabled().multilineTextAlignment(.center)
                                    .font(.title2.bold().monospaced()).frame(width:100,height:50)
                                    .background(panel,in:RoundedRectangle(cornerRadius:12))
                                    .onChange(of:initials) { _,value in
                                        initials = String(value.uppercased().filter { $0.isASCII && $0.isLetter }.prefix(3))
                                    }
                                Button("Post score") {
                                    focused = false
                                    loading = true
                                    Task { await fetch(post:true) }
                                }.disabled(loading || initials.count != 3)
                                    .buttonStyle(.borderedProminent).tint(lime).foregroundStyle(.black)
                                    .controlSize(.large)
                            }
                            Text("Enter 3 initials to share your score publicly.").font(.footnote).foregroundStyle(.secondary)
                        }
                    } else {
                        Text("All players  •  Best \(best)").font(.subheadline.bold()).foregroundStyle(.secondary)
                    }
                    PrivacyAccess()
                    if loading { ProgressView() }
                    if failed {
                        Button("Can’t connect · Retry leaderboard") { Task { await fetch(post:false) } }
                            .tint(.orange)
                    }
                    HStack { Text("TOP 10"); Spacer(); Text("POINTS") }
                        .font(.caption.bold()).foregroundStyle(.secondary).padding(.top,8)
                    if rows.isEmpty && !loading && !failed { Text("Be the first to post a score.") }
                    ForEach(Array(rows.enumerated()),id:\.element.id) { i,row in
                        HStack {
                            Text("\(i+1)").frame(width:32).foregroundStyle(i == 0 ? .yellow : .secondary)
                            Text(row.initials).tracking(3)
                            Spacer()
                            Text("\(row.score)")
                        }.font(.headline.monospacedDigit()).padding(.vertical,8).padding(.horizontal,12)
                        .foregroundStyle(row.id == runID ? lime : .white)
                        .background(panel,in:RoundedRectangle(cornerRadius:10))
                    }
                }
            }.scrollDismissesKeyboard(.interactively)
            Button(action:replay) {
                Text(browsing ? "Back to game" : "Play again").font(.headline.bold()).foregroundStyle(.black)
                    .frame(maxWidth:.infinity,minHeight:54).background(lime,in:RoundedRectangle(cornerRadius:14))
            }
        }.padding(20).background(Color(red:0.035,green:0.07,blue:0.085).ignoresSafeArea())
        .task { await fetch(post:false) }
    }
}
