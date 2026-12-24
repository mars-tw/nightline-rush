import Foundation
import UIKit
import JavaScriptCore
import GoogleMobileAds
import UserMessagingPlatform

@_cdecl("nightline_init")
public func nightline_init() {
    DispatchQueue.main.async { Nightline.shared.install() }
}

// The two files live in this app's private Documents directory (Godot user://).
// Write atomically and never overwrite an event that hasn't been consumed.
private typealias Packet = [String: Any]
// Leaving a race discards these. Saved results and ad events must still reach the game.
private let raceTypes: Set<String> = ["state", "start", "replay", "error"]
private final class Nightline: NSObject, FullScreenContentDelegate {
    static let shared = Nightline()
    let files = FileManager.default
    let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    lazy var js: JSContext? = {
        guard let context = JSContext(), let source = Data(base64Encoded: compiledSimulation) else { return nil }
        context.evaluateScript(String(decoding: source, as: UTF8.self))
        return context
    }()
    var waitingForScene = false
    var startsAt: Date?
    var lastBonus: UUID?
    var adOnScreen=false
    var pending: [Packet] = []
    var paused = false
    var finished = false
    var mask = 0
    var run = Packet()
    var timer: Timer?
    var started = false
    var currentAd: RewardedAd?
    var loadingAd = false
    // One rewarded unit, credited straight into the save on this phone. No unit, no entry in the menu.
    var careerAds: Bool { (Bundle.main.object(forInfoDictionaryKey:"NightlineCareerAdUnit") as? String)?.isEmpty == false }
    // Privacy policy and support pages open in the browser. The game itself never calls this address.
    var site: String { Bundle.main.object(forInfoDictionaryKey: "NightlineSite") as? String ?? "" }
    var presenter: UIViewController? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
          .flatMap { $0.windows }.first { $0.isKeyWindow }?.rootViewController
    }
    var inFront: Bool { UIApplication.shared.applicationState == .active }
    func install() {
        // Wait for a frame from the menu before allocating JavaScriptCore or any ad SDK.
        for name in ["nightline_out.json", "nightline_req.json"] { try? files.removeItem(at: folder.appendingPathComponent(name)) }
        let poller=Timer(timeInterval:1.0 / 60,repeats:true){ [weak self] _ in self?.poll() }
        RunLoop.main.add(poller,forMode:.common)
    }
    func emit(_ p: Packet) {
        if p["type"] as? String == "state" && pending.last?["type"] as? String == "state" { pending.removeLast() }
        pending.append(p)
    }
    // Only a reason code. The game picks the wording in the language the player is using.
    func message(_ s: String) { emit(["type":"message","message":s]) }
    func poll() {
        let output = folder.appendingPathComponent("nightline_out.json")
        if !pending.isEmpty && !files.fileExists(atPath: output.path),
           let d = try? JSONSerialization.data(withJSONObject:pending[0]) {
            do { try d.write(to:output, options:.atomic); pending.removeFirst() } catch { return }
        }
        let file = folder.appendingPathComponent("nightline_req.json")
        guard files.fileExists(atPath:file.path), let d = try? Data(contentsOf:file),
              let a = try? JSONSerialization.jsonObject(with:d) as? Packet else { return }
        try? files.removeItem(at:file)
        switch a["op"] as? String {
        case "config":
            emit(["type":"config","site":site,"deviceAds":careerAds,"frameProbe":false])
        case "deviceCareer":
            // Only an earned ad may post adReward, never a request from the game script.
            guard let action=a["action"] as? Packet, action["op"] as? String != "adReward" else {return}
            deviceCareer(action)
        case "prepareAd": prepareAd()
        case "ad": showAd()
        case "privacy": privacyOptions()
        case "race":
            guard let r = a["run"] as? Packet else {return}
            beginRace(r)
        case "input":
            guard started else {return}
            if a["ready"] as? Bool == true { waitingForScene=false }
            mask = (a["mask"] as? Int ?? 0)&255
        case "pause": paused = true
        case "hold":
            // Leaving the pause screen: the game shows a fresh three-second countdown.
            paused = false
            if started && !waitingForScene { startsAt = Date().addingTimeInterval(3) }
        case "stop": stop()
        default: break
        }
    }
    // A failed read or write must never replace a working profile with a fresh garage.
    func deviceCareer(_ action: Packet, done: Packet? = nil) {
        do {
            let directory=try files.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let save=directory.appendingPathComponent("nightline-career-v1.json")
            let exists=files.fileExists(atPath:save.path)
            let deleting=(action["op"] as? String)=="delete"
            let old=exists && !deleting ? try String(contentsOf:save,encoding:.utf8) : ""
            let result=invoke("deviceAction",[old,action,UUID().uuidString,Int64(Date().timeIntervalSince1970*1000)])
            guard let content=result["data"] as? String, let payload=result["payload"] as? Packet else {
                emit(["type":"deviceResult","payload":["error":result["error"] as? String ?? "save"]])
                return
            }
            if deleting {
                if exists {try files.removeItem(at:save)}
            } else {
                guard !content.isEmpty else { throw CocoaError(.fileWriteUnknown) }
                if old != content {
                    do { try Data(content.utf8).write(to:save,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication]) }
                    catch {
                        emit(["type":"deviceResult","payload":["error":"space"]])
                        return
                    }
                }
            }
            emit(done ?? ["type":"deviceResult","payload":payload])
        } catch {
            emit(["type":"deviceResult","payload":["error":"save"]])
        }
    }
    // The consent status is asked for only when the player opens an ad or the ad privacy options.
    @MainActor func refreshConsent() async -> Bool {
        await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { error in done.resume(returning: error == nil) }
        }
    }
    // Nothing about ads runs until the player taps the ad button. Then: consent, SDK, one ad.
    func prepareAd() {
        guard !loadingAd && !adOnScreen else {return}
        currentAd = nil
        loadingAd = true
        Task { @MainActor in
            defer { loadingAd = false }
            guard let unit = Bundle.main.object(forInfoDictionaryKey:"NightlineCareerAdUnit") as? String,
                  !unit.isEmpty else { emit(["type":"adUnavailable"]);return }
            do {
                _ = await refreshConsent()
                try await ConsentForm.loadAndPresentIfRequired(from:presenter)
                guard ConsentInformation.shared.canRequestAds else {emit(["type":"adUnavailable"]);return}
                MobileAds.shared.requestConfiguration.maxAdContentRating = GADMaxAdContentRating.general
                _ = await MobileAds.shared.start()
                let request = Request()
                let extras = Extras()
                extras.additionalParameters = ["npa":"1"]
                request.register(extras)
                currentAd = try await RewardedAd.load(with:unit,request:request)
                emit(["type":"adReady"])
            } catch { emit(["type":"adUnavailable"]) }
        }
    }
    func privacyOptions() {
        Task { @MainActor in
            guard await self.refreshConsent() else { self.message("privacy_network");return }
            guard ConsentInformation.shared.privacyOptionsRequirementStatus == .required else { self.message("privacy_unneeded");return }
            do { try await ConsentForm.presentPrivacyOptionsForm(from:self.presenter) }
            catch { self.message("privacy") }
        }
    }
    func showAd() {
        guard !adOnScreen,let ad = currentAd, let vc = presenter, vc.presentedViewController == nil else {
            emit(["type":"adUnavailable"]);return
        }
        adOnScreen=true
        let receipt=UUID()
        lastBonus=receipt
        ad.fullScreenContentDelegate = self
        ad.present(from:vc) { [weak self] in
            DispatchQueue.main.async {
                guard let self=self,self.lastBonus==receipt else {return}
                self.lastBonus=nil
                self.deviceCareer(["op":"adReward"],done:["type":"reward","intent":"device"])
            }
        }
    }
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        adOnScreen=false
        currentAd = nil
        emit(["type":"adDismissed","earned":lastBonus == nil])
    }
    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        adOnScreen=false
        lastBonus=nil
        currentAd = nil
        emit(["type":"adUnavailable"])
    }
    func invoke(_ name:String,_ args:[Any])->Packet {
        guard let js=js, let result = js.objectForKeyedSubscript("NL")?.invokeMethod(name,withArguments:args),
              let text = js.objectForKeyedSubscript("JSON")?.invokeMethod("stringify",withArguments:[result])?.toString(),
              let data=text.data(using:.utf8),
              let packet=try? JSONSerialization.jsonObject(with:data) as? Packet else {
            NSLog("NL invalid simulation output: %@",name)
            return [:]
        }
        return packet
    }
    func stop(){
        timer?.invalidate();timer=nil
        waitingForScene=false;paused=false;finished=false
        started=false;startsAt=nil;mask=0
        pending.removeAll { raceTypes.contains($0["type"] as? String ?? "") }
    }
    // One player, computer opponents, 20 steps a second inside the bundled script.
    func beginRace(_ r: Packet) {
        stop()
        run = r
        guard let mid=run["mid"], let track=run["track"] else { emit(["type":"error","message":"simulation"]);return }
        var begin=invoke("start",[["mid":mid,"track":track,"grid":[run]]])
        begin["you"]=0
        guard begin["initial"] != nil, JSONSerialization.isValidJSONObject(begin) else {
            emit(["type":"error","message":"simulation"])
            return
        }
        started=true
        emit(begin)
        waitingForScene = true
        startsAt = nil
        let clock=Timer(timeInterval:0.05,repeats:true){ [weak self] timer in
            guard let self=self,!self.waitingForScene,!self.paused else {return}
            // The race waits while a call or Control Center covers the game.
            if !self.inFront {return}
            if self.startsAt==nil {self.startsAt=Date().addingTimeInterval(3)}
            guard let start=self.startsAt,Date()>=start else {return}
            let step=self.invoke("advance",[[self.mask]])
            guard let frame=step["state"] as? Packet else {return}
            if !self.finished {self.emit(frame)}
            if !(step["finished"] as? [Int] ?? []).isEmpty {
                self.finished=true
                self.emit(["type":"replay","index":0,"proofs":[String](),"inputs":step["inputs"] ?? []])
            }
            if step["end"] as? Bool==true {
                timer.invalidate()
                // Five minutes without crossing the line. Tell the game instead of freezing on the track.
                if !self.finished {self.emit(["type":"error"])}
            }
        }
        timer=clock
        RunLoop.main.add(clock,forMode:.common)
    }
}
