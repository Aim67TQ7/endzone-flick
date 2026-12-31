import SwiftUI

/// Runs once per window, never on resume, between kicks or on a replay.
struct Kickoff<Game: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var showing = true
    @State private var lifted = false
    @ViewBuilder var game: () -> Game

    var body: some View {
        ZStack {
            game().disabled(showing).accessibilityHidden(showing)
            if showing {
                GeometryReader { geo in
                    let side = min(geo.size.width, geo.size.height) * 0.44
                    ZStack {
                        Color(red: 7/255, green: 19/255, blue: 26/255)
                        Image("FlickMark")
                            .resizable().scaledToFit()
                            .frame(width: side, height: side)
                            .offset(y: lifted ? -side * 0.115 : 0)
                            .accessibilityHidden(true)
                        HStack(spacing: side * 0.035) {
                            Text("ENDZONE")
                            Text("FLICK").foregroundStyle(Color(red: 0.79, green: 0.99, blue: 0.27))
                        }
                        .font(.system(size: side * 0.142, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .fixedSize()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Endzone Flick")
                        .offset(y: side * 0.51)
                        .opacity(lifted ? 1 : 0)
                    }.frame(width: geo.size.width, height: geo.size.height)
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .task {
                    withAnimation(reduced ? nil : .easeOut(duration: 0.26)) { lifted = true }
                    try? await Task.sleep(for: .milliseconds(reduced ? 450 : 850))
                    guard !Task.isCancelled else { return }
                    withAnimation(reduced ? nil : .easeOut(duration: 0.2)) { showing = false }
                }
            }
        }
    }
}
