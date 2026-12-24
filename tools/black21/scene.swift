// Read the words on a simulator screenshot. A launch counts only when the real game is on screen.
import Foundation
import ImageIO
import Vision
let url=URL(fileURLWithPath:CommandLine.arguments[1])
guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),let image=CGImageSourceCreateImageAtIndex(source,0,nil) else {exit(1)}
let ask=VNRecognizeTextRequest()
ask.recognitionLevel = .accurate
ask.recognitionLanguages=["zh-Hant","en-US"]
do { try VNImageRequestHandler(cgImage:image,options:[:]).perform([ask]) } catch { print(error);exit(1) }
let seen=(ask.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator:" ")
print("Scene words",image.width,image.height,seen.prefix(260))
// The first launch opens straight into the first race. After that race the home screen has Continue.
let marks=["km/h","m to go","\u{516C}\u{5C3A}","Continue","Tasks","\u{7E7C}\u{7E8C}","\u{4EFB}\u{52D9}"]
exit(marks.contains { seen.localizedCaseInsensitiveContains($0) } ? 0 : 1)
