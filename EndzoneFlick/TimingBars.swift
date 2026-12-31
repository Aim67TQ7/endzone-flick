import SwiftUI
struct TimingBars: View {
    let aim: TimingAim
    let challenge: Challenge
    let directionLocked: Bool
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let half = min(w*0.21,h*0.15)
            // Place the L opposite the ball when kicking from the right hash.
            let side: Double = challenge.offset < -0.9 ? -1 : 1
            let corner = CGPoint(x:w/2+side*(half+24),y:h-19)
            func bar(_ vertical: Bool,_ value:Double,_ lower:Double,_ upper:Double,_ gold:Double) {
                let opacity = ctx.opacity
                defer { ctx.opacity = opacity }
                if vertical && !directionLocked { ctx.opacity *= 0.38 }
                func point(_ v:Double) -> CGPoint {
                    vertical ? CGPoint(x:corner.x,y:corner.y-25-half*(1+v))
                             : CGPoint(x:w/2+v*half,y:corner.y)
                }
                func line(_ a:Double,_ b:Double,_ color:Color,_ width:Double) {
                    var path = Path()
                    path.move(to:point(a))
                    path.addLine(to:point(b))
                    ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
                }
                line(-1,1,Color(red:0.02,green:0.06,blue:0.1).opacity(0.94),23)
                line(-1,1,.white.opacity(0.28),7)
                line(max(-1,lower),min(1,upper),.green,10)
                let star = point(gold)
                let tick = CGRect(x:star.x-(vertical ? 8:2),y:star.y-(vertical ? 2:8),width:vertical ? 16:4,height:vertical ? 4:16)
                ctx.fill(Path(roundedRect:tick,cornerRadius:2),with:.color(.yellow))
                if vertical && !directionLocked { return }
                let marker = point(value)
                func dot(_ r:Double,_ color:Color) {
                    ctx.fill(Path(ellipseIn:CGRect(x:marker.x-r,y:marker.y-r,width:2*r,height:2*r)),with:.color(color))
                }
                dot(10,.black); dot(7,.white); dot(3.5,value>lower && value<upper ? .green : .gray)
            }
            let clearance = 2.77-challenge.ballRadius-0.085
            let height = directionLocked ? aim.height : 6.35
            let left = challenge.marker(for:challenge.offset-clearance,height:height)
            let right = challenge.marker(for:challenge.offset+clearance,height:height)
            bar(false,aim.horizontal,left,right,challenge.marker(for:challenge.coinX))
            let minimum = 3.05+1.57*challenge.ballRadius+0.085
            bar(true,aim.vertical,(minimum-6.35)/7.1,(Challenge.safeHeight-6.35)/7.1,(challenge.coinY-6.35)/7.1)
        }.allowsHitTesting(false)
    }
}

