// Validate the rendered menu and its characteristic lime title, active button and light labels.
import Foundation
import CoreGraphics
import ImageIO
let url=URL(fileURLWithPath:CommandLine.arguments[1])
guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),let image=CGImageSourceCreateImageAtIndex(source,0,nil) else {exit(1)}
let side=960
var rgba=[UInt8](repeating:0,count:side*side*4)
let bounds=CGRect(x:0,y:0,width:side,height:side)
rgba.withUnsafeMutableBytes{ bytes in
  let ctx=CGContext(data:bytes.baseAddress,width:side,height:side,bitsPerComponent:8,bytesPerRow:4*side,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.interpolationQuality = .none
  ctx.draw(image,in:bounds)
}
var lime=0,white=0,dark=0
for i in stride(from:0,to:rgba.count,by:4){
  let r=rgba[i],g=rgba[i+1],b=rgba[i+2]
  if r>149 && g>185 && b<145 {lime+=1}
  if r>145 && g>151 && b>160 {white+=1}
  if r<60 && g<70 && b<92 {dark+=1}
}
print("Menu sample",image.width,image.height,lime,white,dark)
if !(lime>9600 && white>1000 && dark>520000){exit(1)}
