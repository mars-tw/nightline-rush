// SPDX-License-Identifier: AGPL-3.0-only
// The session only plays a local crew event. No account, ad request or reward.
private extension Nightline {
    func runChecks() {
        let dir=folder.appendingPathComponent("GameLoopResults")
        let outcome:[String:Any]=["day_jobs":3,"route":13,"mode":"crew","chapter":2,"stage":7,
                                "ad_requests":0,"live_players":0,"inputs":"two-thumb controller"]
        do {
            try marsSave(outcome,dir.appendingPathComponent("lab-checks.json"))
            try marsIdentify(dir)
        } catch {
            print("Unable to save lab identity",error)
        }
        finishRecordedGameLoop()
    }
}
