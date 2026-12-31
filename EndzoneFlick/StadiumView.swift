import SwiftUI
#if os(watchOS)
import WatchKit
#endif

extension Field {
    // Generate once. Yard lines, hash marks and shadows are projected separately.
    static let turf: UIImage = {
        let n = 768
        var rgba = [UInt8](repeating:255,count:n*n*4)
        var seed:UInt32 = 1024
        for y in 0..<n {
            for x in 0..<n {
                seed = seed &* 1664525 &+ 1013904223
                let light = Int(seed >> 26)-32 + (n-y)/40
                let i = (y*n+x)*4
                rgba[i] = UInt8(40+light)
                rgba[i+1] = UInt8(105+light)
                rgba[i+2] = UInt8(42+light/2)
            }
        }
        let data = CGDataProvider(data:Data(rgba) as CFData)!
        let image = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),provider:data,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
        return UIImage(cgImage:image)
    }()

    static let photos: [UIImage] = {
        let atlas = UIImage(named:"Venues")!.cgImage!
        let w = atlas.width/2, h = atlas.height/2
        return (0..<4).map { i in
            let rect = CGRect(x:i%2*w+3,y:i/2*h+3,width:w-6,height:h-6)
            return UIImage(cgImage:atlas.cropping(to:rect)!)
        }
    }()
    var photo: UIImage { self == .rain ? UIImage(named:"StormBay")! : Self.photos[id] }
}

struct StadiumView: View {
    let field: Field
    let challenge: Challenge
    let flight: KickFlight?
    let time: Double
    let ballColor: Color
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            Canvas { ctx,size in
                render(&ctx,size)
            }
            if field == .alpine || field == .rain {
                TimelineView(.animation(minimumInterval:1/30,paused:reduce)) { clock in
                    Canvas { ctx,size in
                        let t = clock.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:10000)
                        let rain = field == .rain
                        for i in 0..<108 {
                            let d = Double(i)
                            let speed = (rain ? 1.15 : 0.13) + Double(i%7)*0.018
                            let y = (t*speed+d*0.618).truncatingRemainder(dividingBy:1)*size.height
                            let drift = t*challenge.wind*0.009 + (rain ? 0 : sin(t+d)*0.024)
                            let x = (d*0.377+drift+4000).truncatingRemainder(dividingBy:1)*size.width
                            let r = 0.7 + Double(i%4)*0.34
                            if rain {
                                var p=Path()
                                p.move(to:CGPoint(x:x,y:y))
                                p.addLine(to:CGPoint(x:x+challenge.wind*0.21,y:y+9*r))
                                ctx.stroke(p,with:.color(.white.opacity(0.24)),lineWidth:0.75)
                            } else {
                                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2*r,height:2*r)),with:.color(.white.opacity(0.72)))
                            }
                        }
                    }
                }.allowsHitTesting(false)
            }
        }.accessibilityLabel("\(challenge.stadium.name), \(challenge.yards) yard kick")
    }

    func render(_ ctx: inout GraphicsContext,_ size:CGSize) {
        let w = size.width, h = size.height
        let z = challenge.distance, x = challenge.offset
        func scale(_ depth:Double) -> Double { min(w*1.28,h*0.85)/(depth+7.8) }
        func point(_ lateral:Double,_ height:Double,_ depth:Double) -> CGPoint {
            let ground = h*(0.295+0.582*8.8/(8.8+depth))
            return CGPoint(x:w*0.5+challenge.fieldX(lateral)*scale(depth),y:ground-height*scale(depth))
        }
        let land = flight?.landingTime ?? 0
        let crossing = flight?.crossingTime(challenge) ?? .infinity
        let contact = time - crossing
        let outcome = flight?.result(challenge)
        let rebound = contact >= 0 && outcome?.hitFrame == true
        var p = flight?.position(at:min(time,land)) ?? (x:0.0,y:0.145,z:0.0)
        if rebound, let flight {
            let impact = flight.position(at:crossing)
            let speed = exp(-flight.drag*crossing)*flight.vz
            let sideways = outcome == .upright ? (impact.x < x ? -1.0 : 1.0) : 0
            let up = outcome == .crossbar ? 2.1 : -1.8
            p = (impact.x+sideways*speed*0.22*contact,
                 impact.y+up*contact-4.905*contact*contact,
                 z-speed*0.32*contact)
        }
        let after = rebound ? 0 : max(0,time-land)
        let bounce = max(0,2.05*after-4.905*after*after)
        let depth = p.z + after*(flight?.vz ?? 0)*0.46
        let behind = contact >= 0 && crossing < land && !rebound
        let fadeOut = min(1,max(0,(time-min(land,crossing)-0.22)/0.21))
        let nearRadius = min(w,h*0.94)*0.051
        // Blend out the oversized foreground ball before it reaches the posts.
        let physicalRadius = scale(depth)*challenge.ballRadius
        let radius = physicalRadius + max(0,nearRadius*3.0/(depth+3.0)-physicalRadius)*max(0,1-depth/z)
        let ground = point(p.x,0,depth)
        var ball = point(p.x,max(0.09,p.y)+bounce,depth)
        let lift = max(0,1-depth/3)
        ball.y -= lift*(nearRadius*1.56-0.145*scale(0))
        ball.y = min(ball.y,ground.y-radius)

        let progress = min(1,time*1.65)
        let zoom = reduce ? 1 : 1+0.16*progress*progress*(3-2*progress)
        let tilt = max(0,h*0.215-ball.y)
        ctx.translateBy(x:w/2,y:h/2+tilt)
        ctx.scaleBy(x:zoom,y:zoom)
        ctx.translateBy(x:-w/2,y:-h/2)
        let rect = CGRect(origin:.zero,size:size)
        ctx.fill(Path(rect),with:.color(Color(red:0.04,green:0.07,blue:0.16)))
        let edge = point(x,0,challenge.supportDepth+1.0).y
        let horizon = field == .rain ? 0.546 : 0.638
        let photoH = h*1.0
        ctx.draw(Image(uiImage:field.photo),in:CGRect(x:0,y:edge-photoH*horizon,width:w,height:photoH))
        let grass = CGRect(x:0,y:edge,width:w,height:h-edge)
        ctx.draw(Image(uiImage:Field.turf),in:grass)
        let surface = challenge.stadium.surface
        let soil:Color = surface.cleat=="ice" ? .white:surface == .wet ? .cyan:.brown
        let loss = surface.penalty
        ctx.fill(Path(grass),with:.color(soil.opacity(loss*0.52)))
        if loss>0.25 {
            for i in 1...65 {
                let d = Double(i), r = Double(i%6+1)*w*0.012
                let patch = CGRect(x:w*abs(sin(d*43))-r/2,y:edge+grass.height*abs(cos(d*13)),width:r,height:r*0.15)
                ctx.fill(Path(ellipseIn:patch),with:.color(soil.opacity(0.32)))
            }
        }
        if !reduce && time>0 && time<0.35 {
            let start=point(0,0,0)
            for i in 1...12 {
                let a=Double(i)*4.3
                let dx=sin(a)*time*w*0.45
                let dy=h*time*(1.2*time-0.25-abs(cos(a))*0.28)
                ctx.fill(Path(ellipseIn:CGRect(x:start.x+dx,y:start.y+dy,width:5,height:3)),with:.color((loss<0.2 ? Color.green:soil).opacity(1-time/0.35)))
            }
        }
        if field == .rain { ctx.fill(Path(rect),with:.color(Color(red:0.03,green:0.13,blue:0.24).opacity(0.09))) }
        ctx.fill(Path(rect),with:.linearGradient(Gradient(stops:[
            .init(color:.black.opacity(0.55),location:0),.init(color:.clear,location:0.25),
            .init(color:.clear,location:0.7),.init(color:.black.opacity(0.58),location:1)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
        func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:Double) {
            var l=Path(); l.move(to:a); l.addLine(to:b)
            ctx.stroke(l,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
        }
        func bar(_ a:CGPoint,_ b:CGPoint) {
            let width = max(2.4,scale(z)*0.17)
            line(a,b,.black.opacity(0.68),width+2)
            line(a,b,Color(red:1,green:0.73,blue:0.02),width)
            line(a,b,Color(red:1,green:0.96,blue:0.48),width*0.43)
        }
        // Every yard is measured from the goal line, including the stripe under the ball.
        let yardLine = challenge.yards-10
        let front = point(0,0,challenge.goalLine).y
        func yardY(_ yard:Int) -> Double {
            let d = challenge.goalLine-Double(yard)*0.9144
            return point(0,0,max(-2.0,d)).y
        }
        // Follow the same vanishing direction as the hashes, fitting the
        // outer number lanes inside the cropped view on narrower devices.
        let laneSlope = w * 0.145 / (yardY(yardLine+2) - front)
        func lane(_ y: Double) -> Double { w*0.315 + (y-front)*laneSlope }
        for yard in 1...(yardLine+2) {
            let d = max(-2.0,challenge.goalLine-Double(yard)*0.9144)
            let y = yardY(yard)
            let s = scale(d)
            if yard%5 == 0 {
                let previous = yardY(yard-5)
                if yard%10 == 0 {
                    ctx.fill(Path(CGRect(x:0,y:previous,width:w,height:y-previous)),with:.color(.black.opacity(0.095)))
                }
                line(CGPoint(x:0,y:y),CGPoint(x:w,y:y),.white.opacity(0.86),max(1,(y-previous)*0.014))
                if yard.isMultiple(of:10) && y < h-4 {
                    let fs = min(w*0.062, max(9,(y-previous)*0.60), (h-y)*1.08)
                    let ink = Color.white.opacity(0.95)
                    for side in [-1.0,1.0] {
                        ctx.drawLayer { paint in
                            paint.translateBy(x:w*0.5+side*lane(y), y:y)
                            paint.concatenate(CGAffineTransform(a:1,b:0,c:side*laneSlope,d:1,tx:0,ty:0))
                            paint.rotate(by:.degrees(-side*90))
                            paint.scaleBy(x:0.78,y:1)
                            for (index,digit) in String(yard).enumerated() {
                                let glyph = Text(String(digit)).font(.system(size:fs,weight:.black,design:.rounded)).monospacedDigit().foregroundColor(ink)
                                paint.draw(glyph,at:CGPoint(x:(index == 0 ? -1.0 : 1.0)*fs*0.45,y:0))
                            }
                        }
                    }
                }
            } else {
                for side in [-1.0,1.0] {
                    let inner = w*0.5+side*challenge.hashWidth*s
                    let outer = min(lane(y)-w*0.038,(challenge.hashWidth+0.48)*s)
                    if outer > challenge.hashWidth*s + 1 {
                        line(CGPoint(x:inner,y:y),CGPoint(x:w*0.5+side*outer,y:y),.white.opacity(0.86),max(1,s*0.044))
                    }
                }
            }
        }
        let fade = Gradient(colors:[.clear,.black.opacity(0.45)])
        ctx.fill(Path(grass),with:.linearGradient(fade,startPoint:CGPoint(x:0,y:front),endPoint:CGPoint(x:0,y:h)))
        // The crossbar projects to the back stripe. The padded support sits beyond it.
        let endY = point(x,0,z).y
        let frontY = point(x,0,challenge.goalLine).y
        let zoneHeight = frontY-endY
        let paint: [Color] = [
            Color(red:0.05,green:0.15,blue:0.29),Color(red:0.48,green:0.07,blue:0.09),
            Color(red:0.04,green:0.24,blue:0.34),Color(red:0.19,green:0.09,blue:0.45),
            Color(red:0.02,green:0.26,blue:0.30)]
        let tint = paint[field.id]
        let zone = CGRect(x:0,y:endY,width:w,height:zoneHeight)
        ctx.fill(Path(zone),with:.color(tint.opacity(0.93)))
        ctx.drawLayer { layer in
            layer.clip(to:Path(zone))
            for i in -14...14 {
                let dx = Double(i)*1.83
                var stripe = Path()
                stripe.move(to:point(x+dx,0,z))
                stripe.addLine(to:point(x+dx,0,challenge.goalLine))
                layer.stroke(stripe,with:.color(.white.opacity(0.053)),lineWidth:scale(z)*0.8)
            }
            let title = Text(challenge.stadium.name.uppercased()).font(.system(size:40,weight:.black,design:.default)).tracking(4).italic().foregroundColor(.white)
            let text = layer.resolve(title)
            let measured = text.measure(in:CGSize(width:1200,height:100))
            let center = w/2
            let length = min(w*0.70,zoneHeight*7.7,1.9*min(center,w-center))
            layer.translateBy(x:center,y:zone.midY)
            layer.scaleBy(x:length/measured.width,y:zoneHeight*0.91/measured.height)
            layer.draw(text,at:.zero)
        }
        let stripeWidth = max(1.2,zoneHeight*0.06)
        for y in [frontY,endY] {
            line(CGPoint(x:0,y:y),CGPoint(x:w,y:y),.white,stripeWidth)
        }
        func drawGoal() {
            let bottom = point(x,0,challenge.supportDepth)
            let bend = point(x,2.16,challenge.supportDepth)
            line(bottom,CGPoint(x:bottom.x+scale(z)*1.2,y:bottom.y-2),.black.opacity(0.55),3)
            bar(bottom,bend)
            bar(bend,point(x,3.05,z))
            line(bottom,point(x,1.60,challenge.supportDepth),.black.opacity(0.9),max(6,scale(z)*0.54))
            line(bottom,point(x,1.60,challenge.supportDepth),tint,max(4,scale(z)*0.42))
            bar(point(x-2.77,3.05,z),point(x+2.77,3.05,z))
            for side in [x-2.77,x+2.77] {
                let top = point(side,10.7,z)
                bar(point(side,3.05,z),top)
                if challenge.wind != 0 {
                    line(top,CGPoint(x:top.x+challenge.wind*1.18,y:top.y+3),.orange,2.3)
                }
            }
        }
        if !behind { drawGoal() }
        let target = point(challenge.coinX,challenge.coinY,z)
        let r = scale(z)*challenge.coinRadius
        if contact >= 0, outcome?.hasCoin == true {
            let fraction = min(1,contact/0.44)
            if !reduce {
                for i in 0..<12 {
                    let a = Double(i)*Double.pi/6
                    let d = r*(0.8+fraction*2.5)
                    let center = CGPoint(x:target.x+cos(a)*d,y:target.y+sin(a)*d)
                    let dot = max(1,r*0.17)
                    ctx.fill(Path(ellipseIn:CGRect(x:center.x-dot,y:center.y-dot,width:2*dot,height:2*dot)),with:.color(.yellow.opacity(1-fraction)))
                }
            }
            let label = Text(challenge.prize == 0 ? "HIT" : "+\(challenge.prize)").font(.system(size:20,weight:.black)).foregroundColor(.yellow)
            ctx.draw(label,at:CGPoint(x:target.x,y:target.y-r-10-(reduce ? 0 : fraction*19)))
        } else {
            let disk = Path(ellipseIn:CGRect(x:target.x-r,y:target.y-r,width:2*r,height:2*r))
            ctx.stroke(disk,with:.color(.black.opacity(0.72)),lineWidth:3.5)
            ctx.fill(disk,with:.linearGradient(Gradient(colors:challenge.prize==25 ? [.white,.cyan,.blue]:[.white,.yellow,.orange]),startPoint:CGPoint(x:target.x-r,y:target.y-r),endPoint:CGPoint(x:target.x+r,y:target.y+r)))
            ctx.stroke(disk,with:.color(.yellow),lineWidth:1.2)
            ctx.draw(Text(challenge.prize==25 ? "◆":challenge.prize==10 ? "10":"★").font(.system(size:r*1.22)).foregroundColor(.brown),at:target)
        }
        // Mark the scored position, even when a fast flight skips the exact crossing frame.
        if behind, let flight {
            let impact = flight.position(at:crossing)
            let center = point(impact.x,impact.y,z)
            let ring = max(5,scale(z)*challenge.ballRadius+2)
            let mark = Path(ellipseIn:CGRect(x:center.x-ring,y:center.y-ring,width:ring*2,height:ring*2))
            let tint:Color = outcome?.isGood == true ? .green : .orange
            ctx.stroke(mark,with:.color(.black.opacity(0.8)),lineWidth:4)
            ctx.stroke(mark,with:.color(tint),lineWidth:2)
            ctx.fill(Path(ellipseIn:CGRect(x:center.x-1.5,y:center.y-1.5,width:3,height:3)),with:.color(.white))
        }
        var action = ctx
        action.opacity = 1 - fadeOut
        let shadow = Path(ellipseIn:CGRect(x:ground.x-radius*1.6,y:ground.y-radius*0.38,width:radius*3.2,height:radius*0.76))
        action.fill(shadow,with:.radialGradient(Gradient(colors:[.black.opacity(0.85),.clear]),center:ground,startRadius:0,endRadius:radius*1.6))
        if flight == nil {
            let patch = CGRect(x:ground.x-radius*0.83,y:ground.y-2,width:radius*1.66,height:5)
            action.fill(Path(ellipseIn:patch),with:.color(.black.opacity(0.82)))
        }
        let phase = reduce ? 0 : time * (9.5+(flight?.speed ?? 0)*0.30)
        action.translateBy(x:ball.x,y:ball.y)
        action.rotate(by:.radians((flight?.yaw ?? 0)*(-0.75)+sin(phase)*0.18))
        drawBall(&action,radius,phase)
        if behind { drawGoal() }
    }

    func drawBall(_ ctx:inout GraphicsContext,_ r:Double,_ phase:Double) {
        ctx.scaleBy(x:r,y:r)
        let length = 1+0.57*pow(cos(phase),2)
        var shape = Path()
        shape.move(to:CGPoint(x:0,y:-length))
        shape.addCurve(to:CGPoint(x:0,y:length),control1:CGPoint(x:1.33,y:-length*0.79),control2:CGPoint(x:1.33,y:length*0.79))
        shape.addCurve(to:CGPoint(x:0,y:-length),control1:CGPoint(x:-1.33,y:length*0.79),control2:CGPoint(x:-1.33,y:-length*0.79))
        if r < 9 { ctx.stroke(shape,with:.color(.white.opacity(0.9)),lineWidth:1.8/r) }
        ctx.stroke(shape,with:.color(.black.opacity(0.84)),lineWidth:0.13)
        ctx.clip(to:shape)
        ctx.fill(shape,with:.radialGradient(Gradient(colors:[ballColor,ballColor,.black]),center:CGPoint(x:-0.36,y:-0.44),startRadius:0,endRadius:1.68))
        ctx.fill(shape,with:.radialGradient(Gradient(colors:[.white.opacity(0.34),.clear]),center:CGPoint(x:-0.5,y:-0.52),startRadius:0,endRadius:0.65))
        if r>10 {
            for i in 0..<160 {
                let x = Double(i%10)*0.2-0.95+Double(i/10%2)*0.09
                let y = Double(i/10)*0.19-1.47
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:0.067,height:0.065)),with:.color(.black.opacity(0.22)))
            }
        }
        func seam(_ y:Double,_ width:Double,_ color:Color) {
            var path = Path()
            path.move(to:CGPoint(x:-1,y:y))
            path.addQuadCurve(to:CGPoint(x:1,y:y),control:CGPoint(x:0,y:y+0.23))
            ctx.stroke(path,with:.color(color),lineWidth:width)
        }
        for y in [-0.96,0.96] { seam(y*cos(phase)+sin(phase)*0.62,0.16,.white.opacity(0.86)) }
        let center = sin(phase)*1.34
        ctx.fill(Path(CGRect(x:-0.043,y:-2,width:0.086,height:4)),with:.color(.black.opacity(0.45)))
        if cos(phase)>0 {
            ctx.fill(Path(CGRect(x:-0.05,y:center-0.58,width:0.1,height:1.16)),with:.color(.white))
            for i in -3...3 {
                let y = center+Double(i)*0.155
                ctx.fill(Path(roundedRect:CGRect(x:-0.25,y:y,width:0.5,height:0.088),cornerRadius:0.04),with:.color(.white))
            }
        }
    }
}
