import Cocoa

let S:CGFloat=1024
let image=NSImage(size:NSSize(width:S,height:S))
image.lockFocus()
let ctx=NSGraphicsContext.current!.cgContext
ctx.setAllowsAntialiasing(true)
func c(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat,_ a:CGFloat=1)->NSColor {
    NSColor(calibratedRed:r,green:g,blue:b,alpha:a)
}
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->NSRect {NSRect(x:x,y:y,width:w,height:h)}
func round(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat)->NSBezierPath {
    NSBezierPath(roundedRect:rect(x,y,w,h),xRadius:r,yRadius:r)
}
func fill(_ p:NSBezierPath,_ color:NSColor){color.setFill();p.fill()}
func stroke(_ p:NSBezierPath,_ color:NSColor,_ w:CGFloat=2){color.setStroke();p.lineWidth=w;p.stroke()}
func gradient(_ p:NSBezierPath,_ colors:[NSColor],_ angle:CGFloat){NSGradient(colors:colors)?.draw(in:p,angle:angle)}
func shadow(_ p:NSBezierPath,color:NSColor,blur:CGFloat,dy:CGFloat,paint:()->Void){
    NSGraphicsContext.saveGraphicsState()
    let s=NSShadow();s.shadowColor=color;s.shadowBlurRadius=blur;s.shadowOffset=NSSize(width:0,height:dy);s.set()
    paint();NSGraphicsContext.restoreGraphicsState()
}
func ellipse(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->NSBezierPath {NSBezierPath(ovalIn:rect(x,y,w,h))}
func bezier(_ points:(NSBezierPath)->Void)->NSBezierPath {let p=NSBezierPath();points(p);return p}
func pt(_ x:CGFloat,_ y:CGFloat)->NSPoint {NSPoint(x:x,y:y)}

// Frosted, translucent enclosure. Continuous rounded square and luminous edge.
let base=round(96,96,832,832,193)
shadow(base,color:c(0.05,0.19,0.36,0.31),blur:34,dy:-18){fill(base,c(0.37,0.65,0.86))}
gradient(base,[c(0.16,0.34,0.67),c(0.24,0.57,0.82),c(0.55,0.83,0.92),c(0.88,0.96,0.99)],63)
stroke(base,c(0.98,1,1,0.58),3)
NSGraphicsContext.saveGraphicsState()
base.addClip()
let wash=ellipse(-62,533,1000,590)
NSGradient(starting:c(0.99,1,1,0.72),ending:c(0.86,1,1,0.0))?.draw(in:wash,relativeCenterPosition:NSPoint(x:-0.35,y:0.28))
let glow=ellipse(510,-125,650,690)
NSGradient(starting:c(0.13,0.96,0.81,0.30),ending:c(0.13,0.96,0.81,0.0))?.draw(in:glow,relativeCenterPosition:NSPoint(x:0.22,y:-0.1))
let sheen=bezier{p in
    p.move(to:pt(115,867));p.curve(to:pt(885,880),controlPoint1:pt(340,975),controlPoint2:pt(690,945))
    p.line(to:pt(865,785));p.curve(to:pt(119,752),controlPoint1:pt(608,880),controlPoint2:pt(343,809));p.close()
}
gradient(sheen,[c(1,1,1,0.0),c(1,1,1,0.33)],90)
NSGraphicsContext.restoreGraphicsState()
stroke(round(111,111,802,802,180),c(1,1,1,0.10),2)

// Ground/contact depth.
let ground=ellipse(173,196,693,122)
NSGradient(starting:c(0.05,0.19,0.42,0.34),ending:c(0.05,0.19,0.42,0))?.draw(in:ground,relativeCenterPosition:.zero)

// Lower physical drive, offset beneath the main enclosure.
let bottom=round(214,254,604,244,76)
shadow(bottom,color:c(0.03,0.14,0.35,0.35),blur:31,dy:-22){
    gradient(bottom,[c(0.06,0.26,0.49),c(0.25,0.56,0.78),c(0.75,0.93,0.99)],87)
}
stroke(bottom,c(0.49,0.77,0.95,0.75),3)
gradient(round(236,268,560,89,49),[c(0.06,0.23,0.45),c(0.17,0.42,0.64)],90)
stroke(round(237,270,558,85,47),c(0.04,0.18,0.37,0.36),2)
fill(round(275,295,176,16,8),c(0.82,0.94,0.99,0.6))
fill(ellipse(694,289,23,23),c(0.45,0.97,0.85,0.95))
let ledGlow=ellipse(679,274,53,53)
NSGradient(starting:c(0.39,1,0.85,0.5),ending:c(0.39,1,0.85,0.0))?.draw(in:ledGlow,relativeCenterPosition:.zero)

// Upper drive, clean satin-glass top and precise bevel.
let upper=round(187,349,636,369,99)
shadow(upper,color:c(0.02,0.13,0.36,0.30),blur:34,dy:-14){
    gradient(upper,[c(0.38,0.72,0.90),c(0.74,0.90,0.97),c(0.95,0.99,1)],90)
}
stroke(upper,c(0.86,0.98,1,0.94),4)
let top=round(201,388,608,315,90)
gradient(top,[c(0.70,0.86,0.95),c(0.93,0.98,1),c(0.99,1,1)],90)
stroke(top,c(1,1,1,0.77),2)
let inset=round(242,449,526,197,58)
shadow(inset,color:c(0.10,0.24,0.43,0.20),blur:9,dy:-3){
    gradient(inset,[c(0.08,0.20,0.40),c(0.12,0.37,0.59),c(0.22,0.53,0.72)],90)
}
stroke(inset,c(0.22,0.49,0.71,0.9),2)
stroke(round(250,457,510,181,51),c(0.64,0.84,0.97,0.16),2)

// Native disk-capacity capsule, luminous teal glass, subtly split by hairline.
let track=round(288,518,430,58,28)
gradient(track,[c(0.69,0.86,0.97,0.27),c(0.84,0.95,1,0.44)],90)
let meter=round(291,521,279,52,26)
shadow(meter,color:c(0.02,0.79,0.92,0.35),blur:12,dy:0){
    gradient(meter,[c(0.10,0.63,0.93),c(0.21,0.92,0.90),c(0.62,0.98,0.86)],14)
}
stroke(meter,c(0.77,1,1,0.60),2)
fill(round(315,559,225,7,4),c(0.92,1,1,0.31))
fill(round(265,410,176,20,10),c(0.37,0.57,0.68,0.46))
fill(round(267,422,172,4,2),c(1,1,1,0.38))
fill(ellipse(676,408,23,23),c(0.18,0.59,0.88))
fill(ellipse(722,408,23,23),c(0.15,0.78,0.65))
fill(ellipse(680,421,11,6),c(0.89,0.99,1,0.82))
fill(ellipse(726,421,11,6),c(0.89,0.99,1,0.82))

// Precision cleaning sweep wrapping around the stack, a tapered glass ribbon.
let ribbon=bezier{p in
    p.move(to:pt(154,349))
    p.curve(to:pt(401,207),controlPoint1:pt(185,257),controlPoint2:pt(297,208))
    p.curve(to:pt(768,265),controlPoint1:pt(542,202),controlPoint2:pt(704,231))
    p.curve(to:pt(872,540),controlPoint1:pt(869,320),controlPoint2:pt(894,431))
    p.curve(to:pt(733,317),controlPoint1:pt(852,462),controlPoint2:pt(819,369))
    p.curve(to:pt(405,247),controlPoint1:pt(665,270),controlPoint2:pt(541,245))
    p.curve(to:pt(154,349),controlPoint1:pt(293,247),controlPoint2:pt(200,271))
    p.close()
}
shadow(ribbon,color:c(0.04,0.29,0.55,0.35),blur:17,dy:-5){
    gradient(ribbon,[c(0.13,0.67,0.91),c(0.25,0.95,0.85),c(0.91,1,0.99)],35)
}
stroke(ribbon,c(0.88,1,1,0.67),2)
let edge=bezier{p in
    p.move(to:pt(181,317));p.curve(to:pt(405,224),controlPoint1:pt(231,252),controlPoint2:pt(316,224))
    p.curve(to:pt(775,284),controlPoint1:pt(550,219),controlPoint2:pt(716,251))
    p.curve(to:pt(869,480),controlPoint1:pt(840,333),controlPoint2:pt(866,399))
}
edge.lineCapStyle = .round
stroke(edge,c(0.98,1,1,0.47),4)

// Four-point specular sparkle: clean, not a generic pictogram.
func sparkle(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat)->NSBezierPath {
    bezier{p in
        p.move(to:pt(x,y+r))
        p.curve(to:pt(x+r,y),controlPoint1:pt(x+0.16*r,y+0.22*r),controlPoint2:pt(x+0.22*r,y+0.16*r))
        p.curve(to:pt(x,y-r),controlPoint1:pt(x+0.22*r,y-0.16*r),controlPoint2:pt(x+0.16*r,y-0.22*r))
        p.curve(to:pt(x-r,y),controlPoint1:pt(x-0.16*r,y-0.22*r),controlPoint2:pt(x-0.22*r,y-0.16*r))
        p.curve(to:pt(x,y+r),controlPoint1:pt(x-0.22*r,y+0.16*r),controlPoint2:pt(x-0.16*r,y+0.22*r))
        p.close()
    }
}
let star=sparkle(793,730,79)
shadow(star,color:c(0.00,0.56,0.80,0.40),blur:22,dy:-6){gradient(star,[c(0.54,0.97,0.92),c(1,1,1)],82)}
stroke(star,c(0.97,1,1,0.83),2)
let small=sparkle(852,805,34)
gradient(small,[c(0.68,0.97,0.97),c(1,1,1)],90)
stroke(small,c(1,1,1,0.49),1.5)

image.unlockFocus()
let b=NSBitmapImageRep(data:image.tiffRepresentation!)!
try b.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
