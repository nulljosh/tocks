import SwiftUI

extension ProPlan {
    static let app = ProPlan(
        name: "Tocks Pro", base: "com.nulljosh.clock.pro", firstVersion: "6.1.0", firstBuild: "202612182000",
        symbol: "moon.stars",
        points: [("Fall asleep to rain, ocean waves or brown noise", "cloud.rain"),
                 ("Save as many routines as you like", "list.number")],
        alwaysFree: "Every alarm, city, timer and widget stays free, with white and pink noise and one saved routine.",
        privacy: URL(string: "https://tocks.jaybulb.com/privacy")!)
}
