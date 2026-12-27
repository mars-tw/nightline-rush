import Foundation
import UIKit
import AVFoundation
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
// Everything about the race, the save and the two files runs on `work`, one step at a time.
// The simulation has no JIT inside an app, so on the main thread it took a slice out of every third frame.
// Ads and view controllers stay on the main thread and hand their events over with post().
private final class Nightline: NSObject, FullScreenContentDelegate {
    static let shared = Nightline()
    let work = DispatchQueue(label: "nightline.bridge", qos: .userInitiated)
    var active = true
    var poller: DispatchSourceTimer?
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
    var timer: DispatchSourceTimer?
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
    func install() {
        // Wait for a frame from the menu before allocating JavaScriptCore or any ad SDK.
        for name in ["nightline_out.json", "nightline_req.json"] { try? files.removeItem(at: folder.appendingPathComponent(name)) }
        let front = UIApplication.shared.applicationState == .active
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
            guard let self = self else { return }
            self.work.async { self.active = true }
            DispatchQueue.main.async {
                if !self.adOnScreen {
                    try? AVAudioSession.sharedInstance().setActive(true)
                    self.post(["type": "audioResume"])
                }
            }
        }
        center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: nil) { [weak self] _ in self?.work.async { self?.active = false } }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            guard let self = self,
                  let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let kind = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if kind == .began {
                self.post(["type": "audioPause"])
            } else if kind == .ended {
                try? AVAudioSession.sharedInstance().setActive(true)
                self.post(["type": "audioResume"])
            }
        }
        work.async { [weak self] in
            guard let self = self else { return }
            self.active = front
            let poller = DispatchSource.makeTimerSource(queue: self.work)
            poller.schedule(deadline: .now(), repeating: .milliseconds(10), leeway: .milliseconds(2))
            poller.setEventHandler { [weak self] in self?.poll() }
            self.poller = poller
            poller.resume()
        }
    }
    func emit(_ p: Packet) {
        if p["type"] as? String == "state" && pending.last?["type"] as? String == "state" { pending.removeLast() }
        pending.append(p)
    }
    // From the main thread. The queue keeps the order.
    func post(_ p: Packet) { work.async { [weak self] in self?.emit(p) } }
    // Only a reason code. The game picks the wording in the language the player is using.
    func message(_ s: String) { post(["type":"message","message":s]) }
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
        case "prepareAd": DispatchQueue.main.async { self.prepareAd() }
        case "ad": DispatchQueue.main.async { self.showAd() }
        case "shareShot":
            guard let name = a["name"] as? String,
                  name.range(of: "^NL_[0-9]+_[0-9]+[.]png$", options: .regularExpression) != nil else { return }
            let url = folder.appendingPathComponent("shots35").appendingPathComponent(name)
            DispatchQueue.main.async {
                guard let vc = self.presenter, vc.presentedViewController == nil,
                      FileManager.default.fileExists(atPath: url.path) else { self.message("share_failed"); return }
                let chooser = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                if let pop = chooser.popoverPresentationController {
                    pop.sourceView = vc.view
                    pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.maxY - 40, width: 1, height: 1)
                }
                vc.present(chooser, animated: true)
            }
        case "privacy": DispatchQueue.main.async { self.privacyOptions() }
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
        case "shown":
            // The first page is on screen, so the launch picture can go.
            Task { @MainActor in LaunchCurtain.shared.lower() }
        case "stop": stop()
        default: break
        }
    }
    // A failed read or write must never replace a working profile with a fresh garage.
    // Checking a finished race replays all of it.
    // Ask the system for time to finish if the player leaves the app halfway.
    func deviceCareer(_ action: Packet, done: Packet? = nil) {
        let hold = UIApplication.shared.beginBackgroundTask(withName: "nightline.save", expirationHandler: nil)
        defer { UIApplication.shared.endBackgroundTask(hold) }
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
                  !unit.isEmpty else { post(["type":"adUnavailable"]);return }
            do {
                _ = await refreshConsent()
                try await ConsentForm.loadAndPresentIfRequired(from:presenter)
                guard ConsentInformation.shared.canRequestAds else {post(["type":"adUnavailable"]);return}
                MobileAds.shared.requestConfiguration.maxAdContentRating = GADMaxAdContentRating.general
                _ = await MobileAds.shared.start()
                let request = Request()
                let extras = Extras()
                extras.additionalParameters = ["npa":"1"]
                request.register(extras)
                currentAd = try await RewardedAd.load(with:unit,request:request)
                post(["type":"adReady"])
            } catch { post(["type":"adUnavailable"]) }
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
            post(["type":"adUnavailable"]);return
        }
        adOnScreen=true
        let receipt=UUID()
        lastBonus=receipt
        ad.fullScreenContentDelegate = self
        ad.present(from:vc) { [weak self] in
            DispatchQueue.main.async {
                guard let self=self,self.lastBonus==receipt else {return}
                self.lastBonus=nil
                self.work.async { self.deviceCareer(["op":"adReward"],done:["type":"reward","intent":"device"]) }
            }
        }
    }
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        adOnScreen=false
        currentAd = nil
        try? AVAudioSession.sharedInstance().setActive(true)
        post(["type":"adDismissed","earned":lastBonus == nil])
    }
    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        adOnScreen=false
        lastBonus=nil
        currentAd = nil
        try? AVAudioSession.sharedInstance().setActive(true)
        post(["type":"adUnavailable"])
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
        timer?.cancel();timer=nil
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
        let clock = DispatchSource.makeTimerSource(queue: work)
        clock.schedule(deadline: .now() + 0.05, repeating: 0.05, leeway: .milliseconds(1))
        clock.setEventHandler { [weak self] in
            guard let self=self,!self.waitingForScene,!self.paused else {return}
            // The race waits while a call or Control Center covers the game.
            if !self.active {return}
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
                self.timer?.cancel();self.timer=nil
                // Five minutes without crossing the line. Tell the game instead of freezing on the track.
                if !self.finished {self.emit(["type":"error"])}
            }
        }
        timer=clock
        clock.resume()
    }
}

// MARK: Launch picture
// The engine can spend several seconds compiling shaders on the main thread while the game opens.
// Core Animation plays in another process, so whatever is set in motion here keeps moving.
@_cdecl("nightline_curtain")
public func nightline_curtain() {
    for name in [UIScene.willConnectNotification, UIScene.didActivateNotification] {
        _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
            guard let scene = note.object as? UIWindowScene else { return }
            MainActor.assumeIsolated { LaunchCurtain.shared.raise(scene) }
        }
    }
}

@MainActor private final class LaunchCurtain {
    static let shared = LaunchCurtain()
    private static let lastWait = "nightline.launch.seconds"
    private var window: UIWindow?
    private var finished = false
    private var began = Date()
    func raise(_ scene: UIWindowScene) {
        guard window == nil, !finished else { return }
        let page = CurtainPage()
        let curtain = UIWindow(windowScene: scene)
        curtain.windowLevel = .alert + 1
        curtain.backgroundColor = UIColor(red: 0.024, green: 0.031, blue: 0.055, alpha: 1)
        curtain.rootViewController = page
        curtain.isHidden = false
        curtain.layoutIfNeeded()
        // The bar is timed from how long the previous launch took. Nothing to go by the first time.
        let last = UserDefaults.standard.double(forKey: Self.lastWait)
        page.play(expecting: last > 0 ? min(20, max(2.5, last * 1.15)) : 14)
        window = curtain
        began = Date()
        // Hand the picture and its animations over now. The main thread is about to be busy.
        CATransaction.flush()
        // Never leave it up if the game cannot say it is ready.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            LaunchCurtain.shared.lower()
        }
    }
    func lower() {
        finished = true
        guard let curtain = window else { return }
        window = nil
        UserDefaults.standard.set(Date().timeIntervalSince(began), forKey: Self.lastWait)
        UIView.animate(withDuration: 0.35, animations: { curtain.alpha = 0 }, completion: { _ in curtain.isHidden = true })
    }
}

// The bar is a gradient with a hard edge. Moving the edge needs no sizes, so turning the phone cannot break it.
@MainActor private final class CurtainBar: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    func fill(_ points: [Double], over seconds: Double) {
        guard let bar = layer as? CAGradientLayer else { return }
        let lime = UIColor(red: 0.84, green: 1, blue: 0.24, alpha: 1).cgColor
        let dark = UIColor(red: 0.10, green: 0.14, blue: 0.21, alpha: 0.9).cgColor
        bar.colors = [lime, lime, dark, dark]
        bar.startPoint = CGPoint(x: 0, y: 0.5)
        bar.endPoint = CGPoint(x: 1, y: 0.5)
        let steps = points.map { p in [0, p, p, 1].map { NSNumber(value: $0) } }
        bar.locations = steps.last
        let move = CAKeyframeAnimation(keyPath: "locations")
        move.values = steps
        move.duration = seconds
        bar.add(move, forKey: "fill")
    }
}

@MainActor private final class CurtainPage: UIViewController {
    private let bar = CurtainBar()
    private var lines: [UILabel] = []
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    private var chinese: Bool { Locale.preferredLanguages.first?.hasPrefix("zh") == true }
    private func label(_ text: String, _ size: CGFloat, _ weight: UIFont.Weight) -> UILabel {
        let v = UILabel()
        v.text = text
        v.font = .systemFont(ofSize: size, weight: weight)
        v.textColor = .white
        v.shadowColor = UIColor(white: 0, alpha: 0.8)
        v.shadowOffset = CGSize(width: 0, height: 1)
        v.adjustsFontSizeToFitWidth = true
        v.minimumScaleFactor = 0.7
        v.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(v)
        return v
    }
    override func viewDidLoad() {
        super.viewDidLoad()
        let picture = UIImageView(image: UIImage(named: "SplashImage"))
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.frame = view.bounds
        picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(picture)
        bar.layer.cornerRadius = 3
        bar.clipsToBounds = true
        bar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar)
        let area = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: area.leadingAnchor, constant: 28),
            bar.trailingAnchor.constraint(equalTo: area.trailingAnchor, constant: -28),
            bar.bottomAnchor.constraint(equalTo: area.bottomAnchor, constant: -18),
            bar.heightAnchor.constraint(equalToConstant: 6)])
    }
    func play(expecting seconds: Double) {
        let tips = seconds < 5 ? [chinese ? "正在打開車庫" : "Opening your garage"]
            : chinese ? ["正在準備賽道和車漆", "進彎按住煞車，車尾就會甩出去", "出彎放開煞車，按氮氣衝出去"]
            : ["Getting the track and the paint ready", "Hold Brake into a bend to drift", "Let go of Brake and hit Nitro on the way out"]
        lines = tips.map { label($0, 17, .semibold) }
        for v in lines {
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
                v.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
                v.bottomAnchor.constraint(equalTo: bar.topAnchor, constant: -10)])
        }
        view.layoutIfNeeded()
        bar.fill([0.03, 0.34, 0.58, 0.76, 0.88, 0.95], over: seconds)
        guard lines.count > 1 else { return }
        // One line at a time, three seconds each, round and round.
        let each = 3.0, all = each * Double(lines.count)
        for (i, v) in lines.enumerated() {
            v.layer.opacity = 0
            let from = Double(i) * each / all, to = Double(i + 1) * each / all, soft = 0.3 / all
            let blink = CAKeyframeAnimation(keyPath: "opacity")
            blink.values = i == 0 ? [1, 1, 0, 0] : [0, 0, 1, 1, 0, 0]
            blink.keyTimes = (i == 0 ? [0, to - soft, to, 1] : [0, from, from + soft, to - soft, to, 1]).map { NSNumber(value: $0) }
            blink.duration = all
            blink.repeatCount = .infinity
            v.layer.add(blink, forKey: "turn")
        }
    }
}
