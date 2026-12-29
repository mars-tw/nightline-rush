// Match the home screen on a relaunch. Do not run OCR against racing telemetry.
import Foundation
import ImageIO
import Vision
let url=URL(fileURLWithPath:CommandLine.arguments[1])
guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),let image=CGImageSourceCreateImageAtIndex(source,0,nil) else {exit(1)}
let ask=VNRecognizeTextRequest()
ask.recognitionLevel = .accurate
ask.recognitionLanguages=["zh-Hant","en-US"]
do { try VNImageRequestHandler(cgImage:image,options:[:]).perform([ask]) } catch { print(error);exit(1) }
let seen=(ask.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    .joined().lowercased().filter { $0.isLetter }
func matches(_ keys:[String]) -> Bool { keys.contains { seen.contains($0) } }
let card=matches(["continue","rookie","繼續","新手","raceworld","飆車世界"])
let logo=matches(["nightline","rush"])
let rail=[["garage","車庫"],["draws","收藏"],["tasks","任務"],["races","賽事"],["settings","設定"]]
let tabs=rail.filter { matches($0) }.count
print("Home markers",image.width,image.height,"card",card,"logo",logo,"tabs",tabs)
// A results page may offer Home or mention a task. Require the poster and
// menu or the combination of the game logo and two different menu labels.
exit((card && (logo || tabs >= 1)) || (logo && tabs >= 2) ? 0 : 1)
