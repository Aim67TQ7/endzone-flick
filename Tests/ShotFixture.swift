import Foundation

extension Challenge {
    // Find a reachable launch vector for a small, forgiving touch target.
    func coinShot(drag: Double) -> KickFlight {
        var lo = 13.5, hi = 28.7
        var shot = KickFlight(speed:hi,yaw:0,wind:wind,drag:drag)
        for _ in 0..<13 {
            var left = -0.65, right = 0.65
            for _ in 0..<13 {
                shot = KickFlight(speed:(lo+hi)/2,yaw:(left+right)/2,wind:wind,drag:drag)
                if shot.position(at:shot.crossingTime(self)).x < coinX { left=shot.yaw } else { right=shot.yaw }
            }
            if shot.position(at:shot.crossingTime(self)).y < coinY { lo=shot.speed } else { hi=shot.speed }
        }
        return shot
    }
}
