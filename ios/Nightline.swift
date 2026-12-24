import Foundation
import UIKit
import GameKit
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
private let raceTypes: Set<String> = ["state", "start", "replay", "wait", "practice", "error"]
private final class Nightline: NSObject, GKMatchDelegate, FullScreenContentDelegate {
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
    var testFlight: Bool { Bundle.main.object(forInfoDictionaryKey:"NightlineTestFlight") as? Bool == true }
    var lastBonus: UUID?
    var adOnScreen=false
    var lastPacket=[String:TimeInterval]()
    var inputOrder=[String:Int]()
    var sendCounter=0
    var searchStarted=Date()
    var searchNumber=0
    var consentStarted = false
    func updateConsent() {
        guard !consentStarted else {return}
        consentStarted = true
        MobileAds.shared.requestConfiguration.maxAdContentRating = GADMaxAdContentRating.general
        ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { [weak self] error in
            DispatchQueue.main.async {
                self?.consentReady = error == nil || ConsentInformation.shared.canRequestAds
                if self?.consentReady == false {self?.consentStarted=false}
            }
        }
    }
    var pending: [Packet] = []
    var game: GKMatch?
    var requests: [String: Packet] = [:]
    var participants: [String] = []
    var host = ""
    var run = Packet()
    var timer: Timer?
    var connectionTimeout: DispatchWorkItem?
    var masks: [String: Int] = [:]
    var started = false
    var pairIndex = 0
    var captureSprint = false
    var currentAd: RewardedAd?
    var consentReady = false
    var loadingAd = false
    var careerAd = false
    // The career has its own ad unit without server verification. No unit, no entry in the menu.
    var careerAds: Bool { (Bundle.main.object(forInfoDictionaryKey:"NightlineCareerAdUnit") as? String)?.isEmpty == false }
    var localID: String { game == nil ? "local" : GKLocalPlayer.local.gamePlayerID }
    var lab: Bool { Bundle.main.object(forInfoDictionaryKey:"NightlineDeviceLab") as? Bool == true }
    func pairLab() {
        guard lab else {return}
        // The device-lab package has short-lived, isolated empty save slots.
        // The distribution IPA has no invitations and no access to this mode.
        if let trials=Bundle.main.object(forInfoDictionaryKey:"NightlineLabPasses") as? [String],
           !trials.isEmpty {
            let offset=UIDevice.current.userInterfaceIdiom == .pad ? 2 : 0
            let index=min(offset+pairIndex,trials.count-1)
            pairIndex=(pairIndex+1)%2
            emit(["type":"labcode","value":trials[index]])
            return
        }
        let dialog = UIAlertController(title:"Nightline Device Lab",message:"Single-use pairing code",preferredStyle:.alert)
        dialog.addTextField { field in
            field.isSecureTextEntry=true
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.accessibilityIdentifier = "labPass"
        }
        dialog.addAction(UIAlertAction(title:"Cancel",style:.cancel))
        dialog.addAction(UIAlertAction(title:"Join",style:.default){ [weak self,weak dialog] _ in
            guard let p=dialog?.textFields?.first?.text,p.count==48 else {return}
            self?.emit(["type":"labcode","value":p])
        })
        presenter?.present(dialog,animated:true)
    }
    var endpoint: String { Bundle.main.object(forInfoDictionaryKey: "NightlineEndpoint") as? String ?? "" }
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
            #if targetEnvironment(simulator)
            captureSprint = ProcessInfo.processInfo.arguments.contains("--capture-sprint")
            #endif
            emit(["type":"config","url":endpoint,"lab":lab,"testflight":testFlight,"capture":captureSprint,"deviceAds":careerAds,"frameProbe":Bundle.main.object(forInfoDictionaryKey:"NightlineFrameProbe") as? Bool == true])
            if !captureSprint && !endpoint.isEmpty { updateConsent() }
        case "pair": pairLab()
        case "deviceCareer":
            // Only an earned ad may post adReward, never a request from the game script.
            guard let action=a["action"] as? Packet, action["op"] as? String != "adReward" else {return}
            deviceCareer(action)
        case "auth": login()
        case "guest": beginPractice(a["car"] as? String ?? "c01",track:a["track"] as? Int ?? 0)
        case "betaGarage":
            guard testFlight else {return}
            emit(invoke("betaGarage",[]))
        case "betaDraw":
            guard testFlight, let id=a["target"] as? String else {return}
            emit(invoke("betaDraw",[id]))
        case "trial":
            stop()
            run = ["mid":"play0","track":0,"spec":invoke("car",[])]
            beginSolo()
        case "prepareAd": prepareAd(career:a["career"] as? Bool == true)
        case "ad": if let proof = a["intent"] as? String, !testFlight || proof=="testflight" {showAd(proof)}
        case "privacy":
            Task { @MainActor in
                do { try await ConsentForm.presentPrivacyOptionsForm(from:self.presenter) }
                catch { self.message("privacy") }
            }
        case "race":
            stop()
            guard let r = a["run"] as? Packet else {return}
            run = r
            if r["transport"] as? String == "gamekit" { find(a["code"] as? String ?? "") }
            else { beginSolo() }
        case "input":
            guard started else {return}
            if a["ready"] as? Bool == true { waitingForScene=false }
            let v = a["mask"] as? Int ?? 0
            if game != nil && host != localID {
                sendCounter+=1
                transmit(["op":"keys","v":v,"seq":sendCounter],reliable:false)
            }
            else { masks[localID] = v }
        case "hold":
            // Back from another app: the game shows a fresh three-second countdown.
            if started && !waitingForScene && game == nil { startsAt = Date().addingTimeInterval(3) }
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
    func login() {
        guard endpoint.hasPrefix("https://") else {message("offline");return}
        let me = GKLocalPlayer.local
        if me.isAuthenticated { identity();return }
        me.authenticateHandler = { [weak self] vc,error in
            if let vc = vc {self?.presenter?.present(vc,animated:true);return}
            if me.isAuthenticated {self?.identity()}
            else {self?.emit(["type":"gameCenterUnavailable"])}
        }
    }
    func identity() {
        let player = GKLocalPlayer.local
        player.fetchItems(forIdentityVerificationSignature: { [weak self] url,signature,salt,ts,error in
            DispatchQueue.main.async {
                guard let self = self, let url = url, let sig = signature, let salt = salt else {
                    self?.emit(["type":"gameCenterUnavailable"]);return
                }
                self.emit(["op":"identity","type":"identity","id":player.teamPlayerID,"url":url.absoluteString,
                           "endpoint":self.endpoint,"ts":String(ts),"proof":sig.base64EncodedString(),"salt":salt.base64EncodedString()])
            }
        })
    }
    func prepareAd(career: Bool) {
        guard !loadingAd && !adOnScreen else {return}
        currentAd = nil
        careerAd = career
        loadingAd = true
        Task { @MainActor in
            defer { loadingAd = false }
            guard let configuredUnit = Bundle.main.object(forInfoDictionaryKey:career ? "NightlineCareerAdUnit" : "NightlineAdUnit") as? String,
                  !configuredUnit.isEmpty else { emit(["type":"adUnavailable"]);return }
            let unit = (lab || testFlight) ? "ca-app-pub-3940256099942544/1712485313" : configuredUnit
            do {
                if !lab {
                    guard consentReady else {updateConsent();emit(["type":"adUnavailable"]);return}
                    try await ConsentForm.loadAndPresentIfRequired(from:presenter)
                    guard ConsentInformation.shared.canRequestAds else {emit(["type":"adUnavailable"]);return}
                    _ = await MobileAds.shared.start()
                }
                let request = Request()
                let extras = Extras()
                extras.additionalParameters = ["npa":"1"]
                request.register(extras)
                currentAd = try await RewardedAd.load(with:unit,request:request)
                emit(["type":"adReady"])
            } catch { emit(["type":"adUnavailable"]) }
        }
    }
    func showAd(_ intent: String) {
        guard !adOnScreen,careerAd == (intent == "device"),let ad = currentAd, let vc = presenter, vc.presentedViewController == nil else {
            emit(["type":"adUnavailable"]);return
        }
        if !testFlight && intent != "device" {
            let options = ServerSideVerificationOptions()
            options.customRewardText = intent
            ad.serverSideVerificationOptions = options
        }
        adOnScreen=true
        let receipt=UUID()
        lastBonus=receipt
        ad.fullScreenContentDelegate = self
        ad.present(from:vc) { [weak self] in
            DispatchQueue.main.async {
                guard let self=self,self.lastBonus==receipt else {return}
                self.lastBonus=nil
                if self.testFlight { self.emit(self.invoke("betaCredit",[receipt.uuidString])) }
                else if intent == "device" { self.deviceCareer(["op":"adReward"],done:["type":"reward","intent":intent]) }
                else { self.emit(["type":"reward","intent":intent]) }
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
        if connectionTimeout != nil { GKMatchmaker.shared().cancel() }
        connectionTimeout?.cancel();connectionTimeout=nil
        waitingForScene=false
        timer?.invalidate();timer=nil
        game?.delegate=nil;game?.disconnect();game=nil
        searchNumber+=1;lastPacket.removeAll();inputOrder.removeAll();sendCounter=0
        started=false;startsAt=nil;participants=[];requests=[:];masks=[:];host=""
        pending.removeAll { raceTypes.contains($0["type"] as? String ?? "") }
    }
    func beginPractice(_ id:String,track:Int) {
        stop()
        let payload=invoke("guest",[])
        let car=invoke("car",[testFlight ? id : "c01"])
        guard payload["p"] != nil, car["id"] != nil else { message("practice"); return }
        run = ["mid":"play0","track":(0..<18).contains(track) ? track : 0,"spec":car]
        host="local"
        participants=[host]
        requests[host]=run
        startSimulation(practice:payload)
    }
    func beginSolo() {
        participants=[localID]
        host=localID
        requests[host]=run
        startSimulation()
    }
    func find(_ code:String) {
        searchNumber+=1
        let attempt=searchNumber
        searchStarted=Date()
        let request=GKMatchRequest()
        request.minPlayers=2
        request.maxPlayers=run["mid"] as? String=="play1" ? 2 : 6
        request.defaultNumberOfPlayers=request.maxPlayers
        let physics = (run["spec"] as? Packet)?["motion"] as? Int
        let series = (run["spec"] as? Packet)?["series"] as? Int
        let spec = run["spec"] as? Packet
        let prefix: String
        if spec?["hull"] as? Int == 1 { prefix = "body1-" }
        else if spec?["era"] != nil { prefix = "chronicle1-" }
        else if series == 1 { prefix = "rivals1-" }
        else if spec?["tour"] != nil { prefix = "tour1-" }
        else { prefix = physics.map { "v" + String($0) + "-" } ?? "" }
        let group=prefix+(run["mid"] as? String ?? "")+"-"+String(run["track"] as? Int ?? 0)+"-"+code
        request.playerGroup=group.utf8.reduce(17) { ($0 &* 31 &+ Int($1)) & 0x7fffffff }
        emit(["type":"wait","players":1,"seconds":25])
        let timeout=DispatchWorkItem { [weak self] in
            guard let self=self,!self.started else {return}
            if self.game==nil {GKMatchmaker.shared().cancel();self.beginSolo()}
            else {self.tryStart(force:true)}
        }
        connectionTimeout=timeout
        DispatchQueue.main.asyncAfter(deadline:.now()+25,execute:timeout)
        GKMatchmaker.shared().findMatch(for:request) { [weak self] match,_ in
            DispatchQueue.main.async {
                guard let self=self,self.searchNumber==attempt,!self.started,self.connectionTimeout != nil, let match=match else {return}
                self.game=match
                match.delegate=self
                self.requests[self.localID]=self.run
                self.sayHello()
                self.tryStart(force:false)
            }
        }
    }
    func sayHello() {
        transmit(["op":"hi","spec":run["spec"] ?? [:],"peer":run["peer"] ?? ""],reliable:true)
    }
    func transmit(_ p:Packet,reliable:Bool) {
        guard let game=game,let d=try? JSONSerialization.data(withJSONObject:p) else {return}
        try? game.sendData(toAllPlayers:d,with:reliable ? .reliable : .unreliable)
    }
    func tryStart(force:Bool){
        guard let g=game,!started else {return}
        participants=([localID]+g.players.map{$0.gamePlayerID}).sorted()
        let joined=participants.filter{requests[$0] != nil}.count
        emit(["type":"wait","players":joined,"seconds":max(0,25-Int(Date().timeIntervalSince(searchStarted)))])
        guard participants.allSatisfy({requests[$0] != nil}) && participants.count>=2 else {
            if force {stop();beginSolo()};return
        }
        host=participants[0]
        if host==localID && (force || g.expectedPlayerCount==0) {
            GKMatchmaker.shared().finishMatchmaking(for:g)
            startSimulation()
        }
    }
    func startSimulation(practice:Packet? = nil){
        started=true
        let grid=participants.compactMap {requests[$0]}
        var begin=invoke("start",[["mid":run["mid"]!,"track":run["track"]!,"grid":grid]])
        begin["peers"]=participants
        begin["proofs"]=grid.compactMap{$0["peer"] as? String}
        transmit(begin,reliable:true)
        begin["you"]=0
        guard begin["initial"] != nil, JSONSerialization.isValidJSONObject(begin) else {
            started=false
            emit(["type":"error","message":"simulation"])
            return
        }
        if let profile=practice {
            emit(["type":"practice","payload":profile,"start":begin,"capture":captureSprint])
        } else {emit(begin)}
        let proofs=begin["proofs"] as? [String] ?? []
        waitingForScene = game == nil
        startsAt = waitingForScene ? nil : Date().addingTimeInterval(3)
        let clock=Timer(timeInterval:0.05,repeats:true){ [weak self] timer in
            guard let self=self,!self.waitingForScene else {return}
            // A solo race waits while a call or Control Center covers the game.
            if self.game == nil && !self.inFront {return}
            if self.startsAt==nil {self.startsAt=Date().addingTimeInterval(3)}
            guard let start=self.startsAt,Date()>=start else {return}
            let now=ProcessInfo.processInfo.systemUptime
            let inputs = self.participants.map { uid -> Int in
                if uid != self.localID && now-(self.lastPacket[uid] ?? 0)>0.42 {return 0}
                return self.masks[uid] ?? 0
            }
            let step=self.invoke("advance",[inputs])
            guard let frame=step["state"] as? Packet else {return}
            self.transmit(frame,reliable:false)
            if self.masks["finished"]==nil {self.emit(frame)}
            for i in step["finished"] as? [Int] ?? [] {
                let payload:Packet=["type":"replay","index":i,"proofs":proofs,"inputs":step["inputs"] ?? []]
                if i==0 {self.masks["finished"]=1;self.emit(payload)}
                else {self.transmit(payload,reliable:true)}
            }
            if step["end"] as? Bool==true {
                timer.invalidate()
                // Five minutes without crossing the line. Tell the game instead of freezing on the track.
                if self.game == nil && self.masks["finished"]==nil {self.emit(["type":"error"])}
            }
        }
        timer=clock
        RunLoop.main.add(clock,forMode:.common)
    }
    func match(_ match:GKMatch,player: GKPlayer,didChange state:GKPlayerConnectionState){
        DispatchQueue.main.async {
            guard self.game === match else {return}
            if state == .connected {self.sayHello();self.tryStart(force:false)}
            if state == .disconnected {
                self.masks[player.gamePlayerID]=0
                self.lastPacket.removeValue(forKey:player.gamePlayerID)
                if !self.started {self.requests.removeValue(forKey:player.gamePlayerID);self.tryStart(force:false)}
            }
            if state == .disconnected && self.started && player.gamePlayerID==self.host {
                self.stop();self.emit(["type":"error"])
            }
        }
    }
    func match(_ match:GKMatch,didReceive data:Data,fromRemotePlayer player:GKPlayer) {
        guard let packet=try? JSONSerialization.jsonObject(with:data) as? Packet else {return}
        DispatchQueue.main.async {
            guard self.game === match else {return}
            let uid=player.gamePlayerID
            if packet["op"] as? String=="hi" && !self.started {
                if self.requests[uid]==nil {self.sayHello()}
                self.requests[uid]=packet;self.tryStart(force:false);return
            }
            if packet["op"] as? String=="keys" {
                guard self.host==self.localID,self.started,self.participants.contains(uid) else {return}
                if let seq=packet["seq"] as? Int {
                    guard seq>(self.inputOrder[uid] ?? -1) else {return}
                    self.inputOrder[uid]=seq
                }
                self.lastPacket[uid]=ProcessInfo.processInfo.systemUptime
                self.masks[uid]=(packet["v"] as? Int ?? 0)&255;return
            }
            guard uid==self.host,let kind=packet["type"] as? String else {return}
            if kind=="start", !self.started, let ids=packet["peers"] as? [String], ids==self.participants, let i=ids.firstIndex(of:self.localID){
                self.started=true;self.participants=ids
                var start=packet;start["you"]=i;self.emit(start)
            } else if kind=="state" && self.started {self.emit(packet)}
            else if kind=="replay" && self.started && packet["index"] as? Int==self.participants.firstIndex(of:self.localID){self.started=false;self.emit(packet)}
        }
    }
}

