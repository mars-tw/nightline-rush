import Foundation
import UIKit
func marsSave(_ object:Any,_ path:URL) throws {
    try JSONSerialization.data(withJSONObject:object).write(to:path,options:.atomic)
}
func marsMachine()->String {
    var system=utsname()
    uname(&system)
    return withUnsafeBytes(of:&system.machine){ String(decoding:$0.prefix(while:{$0 != 0}),as:UTF8.self) }
}
func marsIdentify(_ dir:URL)throws {
    let pl=Bundle.main.infoDictionary!
    let m=try JSONSerialization.jsonObject(with:Data(contentsOf:dir.appendingPathComponent("unrecorded.json"))) as! [String:Any]
    #if targetEnvironment(simulator)
    let hardware=false
    #else
    let hardware=true
    #endif
    let info:[String:Any]=["bundle":pl["MarsLabBundle"]!,"runtimeBundle":Bundle.main.bundleIdentifier ?? "",
      "build":pl["CFBundleVersion"]!,"version":pl["CFBundleShortVersionString"]!,
      "source":pl["MarsLabSource"]!,"line":pl["MarsLabLine"]!,"token":pl["MarsLabTicket"]!,
      "device":m["device"]!,"machine":marsMachine(),"os":UIDevice.current.systemVersion,
      "passes":2,"real":hardware,"measurement":pl["MarsLabClock"]!]
    try marsSave(info,dir.appendingPathComponent("identity.json"))
}
