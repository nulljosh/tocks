#if os(iOS)
import Foundation
import WatchConnectivity

/// Sends your cities to the watch. The App Group stays on the iPhone, so they have to be sent.
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    private var cities: Data?

    func send(_ zones: [City]) {
        guard WCSession.isSupported() else { return }
        cities = try? JSONEncoder.clock.encode(zones)
        let s = WCSession.default
        if s.delegate == nil { s.delegate = self; s.activate() } else { push() }
    }

    private func push() {
        let s = WCSession.default
        NSLog("WCPROOF phone state=%d paired=%d installed=%d bytes=%d", s.activationState.rawValue, s.isPaired ? 1 : 0, s.isWatchAppInstalled ? 1 : 0, cities?.count ?? -1)
        guard s.activationState == .activated, let cities else { return }
        do { try s.updateApplicationContext(["zones": cities]); NSLog("WCPROOF sent") } catch { NSLog("WCPROOF send failed %@", "\(error)") }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { DispatchQueue.main.async { self.push() } }
    func sessionWatchStateDidChange(_ session: WCSession) { DispatchQueue.main.async { self.push() } }   // the watch app was just installed
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
#endif
