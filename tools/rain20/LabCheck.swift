// SPDX-License-Identifier: AGPL-3.0-only
// After both passes only. Google demo inventory is loaded, never shown or clicked.
// The isolated wallet exercises the game callback as a fixture, never grants a live reward.
private extension Nightline {
    func runChecks() {
        let dir=folder.appendingPathComponent("GameLoopResults")
        let initial=invoke("betaGarage",[])
        let nonce=UUID().uuidString
        let once=invoke("betaCredit",[nonce])
        let duplicate=invoke("betaCredit",[nonce])
        let target=(initial["targets"] as? [String])?.first ?? ""
        let draw=invoke("betaDraw",[target])
        let empty=invoke("betaDraw",[target])
        let ok=(initial["tickets"] as? Int)==0 && (once["tickets"] as? Int)==1 &&
            (duplicate["tickets"] as? Int)==1 && (draw["tickets"] as? Int)==0 &&
            (empty["tickets"] as? Int)==0 && !(draw["result"] as? String ?? "").isEmpty
        var closed=false
        let finalize:(String)->Void={status in
            if closed {return}
            closed=true
            let outcome:[String:Any]=["demo_ad_load":status,"ad_presented":false,"callback_fixture":ok,
                "synthetic_ticket":true,"draw":draw["result"] ?? "","route":15,"live_players":0]
            try? marsSave(outcome,dir.appendingPathComponent("lab-checks.json"))
            try? marsIdentify(dir)
            finishRecordedGameLoop()
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+8){finalize("timeout")}
        Task { @MainActor in
            guard Bundle.main.infoDictionary?["MarsLabOnly"] as? Bool == true else {return}
            do {
                let req=Request()
                let extras=Extras()
                extras.additionalParameters=["npa":"1"]
                req.register(extras)
                let _ = try await RewardedAd.load(with:"ca-app-pub-3940256099942544/1712485313", request:req)
                finalize("loaded")
            } catch {
                finalize("unavailable-"+String((error as NSError).code))
            }
        }
    }
}
