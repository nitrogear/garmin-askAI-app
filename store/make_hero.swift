// Generates the Connect IQ Store hero image (1440x720).
// Usage: swift store/make_hero.swift   (run from the project root)
import AppKit

let W = 1440, H = 720
let orange = NSColor(srgbRed: 1.0, green: 85/255, blue: 0, alpha: 1)
let dim = NSColor(white: 0.70, alpha: 1)

guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                 isPlanar: false, colorSpaceName: .deviceRGB,
                                 bytesPerRow: 0, bitsPerPixel: 0) else { fatalError("rep") }
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Background: charcoal with a soft orange glow behind the watch.
NSColor(srgbRed: 0.07, green: 0.07, blue: 0.08, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()
let glow = NSGradient(colors: [orange.withAlphaComponent(0.35), orange.withAlphaComponent(0.0)])!
glow.draw(fromCenter: NSPoint(x: 1135, y: 360), radius: 0,
          toCenter: NSPoint(x: 1135, y: 360), radius: 420, options: [])

func text(_ s: String, _ font: NSFont, _ color: NSColor, at p: NSPoint, align: NSTextAlignment = .left, width: CGFloat = 800) {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineSpacing = 4
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
    let str = NSAttributedString(string: s, attributes: attrs)
    let size = str.boundingRect(with: NSSize(width: width, height: 1000), options: [.usesLineFragmentOrigin]).size
    let x = align == .center ? p.x - width / 2 : p.x
    str.draw(with: NSRect(x: x, y: p.y - size.height, width: width, height: size.height), options: [.usesLineFragmentOrigin])
}

func bold(_ size: CGFloat) -> NSFont { NSFont(name: "AvenirNext-Bold", size: size) ?? .boldSystemFont(ofSize: size) }
func medium(_ size: CGFloat) -> NSFont { NSFont(name: "AvenirNext-Medium", size: size) ?? .systemFont(ofSize: size) }
func regular(_ size: CGFloat) -> NSFont { NSFont(name: "AvenirNext-Regular", size: size) ?? .systemFont(ofSize: size) }

// ---- Left: icon + title + tagline + features ----
if let icon = NSImage(contentsOfFile: "store/icon-500.png") {
    icon.draw(in: NSRect(x: 96, y: H - 96 - 170, width: 170, height: 170))
}
text("Ask AI", bold(118), .white, at: NSPoint(x: 296, y: H - 92))
text("Voice questions to ChatGPT,\nright on your Garmin watch", medium(44), dim, at: NSPoint(x: 96, y: H - 310), width: 760)

let features: [(String, String)] = [
    ("Speak", "ask anything, up to 15 seconds"),
    ("Read", "the AI answer on your wrist"),
    ("Choose", "short, detailed or extended answers"),
]
var y = CGFloat(H - 455)
for (head, rest) in features {
    let dot = NSBezierPath(ovalIn: NSRect(x: 100, y: y - 31, width: 16, height: 16))
    orange.setFill(); dot.fill()
    let s = NSMutableAttributedString(string: head + "  ", attributes: [.font: bold(34), .foregroundColor: NSColor.white])
    s.append(NSAttributedString(string: rest, attributes: [.font: regular(34), .foregroundColor: dim]))
    s.draw(at: NSPoint(x: 134, y: y - 44))
    y -= 62
}
text("English · Українська · Deutsch · Español", medium(26), orange, at: NSPoint(x: 100, y: 70), width: 800)

// ---- Right: watch showing an answer ----
let cx: CGFloat = 1135, cy: CGFloat = 360
func circle(_ r: CGFloat) -> NSBezierPath { NSBezierPath(ovalIn: NSRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)) }
// buttons
NSColor(white: 0.30, alpha: 1).setFill()
let buttons: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
    (cx + 248, cy + 90, 26, 54), (cx - 274, cy + 70, 26, 54),
    (cx - 274, cy - 124, 26, 54), (cx + 248, cy - 144, 26, 54)]
for (bx, by, w, h) in buttons {
    NSBezierPath(roundedRect: NSRect(x: bx, y: by, width: w, height: h), xRadius: 8, yRadius: 8).fill()
}
NSColor(white: 0.22, alpha: 1).setFill(); circle(262).fill()           // bezel
NSColor(white: 0.36, alpha: 1).setStroke()
let ring = circle(244); ring.lineWidth = 3; ring.stroke()
NSColor.black.setFill(); circle(222).fill()                              // screen

// answer text on the screen
ctx.saveGState()
circle(222).addClip()
text("Hoverla is the highest mountain in Ukraine, 2,061 m above sea level. It rises in the Chornohora range of the Carpathians. The trail from Zaroslyak takes about 2–3 hours.",
     regular(25), .white, at: NSPoint(x: cx, y: cy + 150), align: .center, width: 310)
ctx.restoreGState()
// scroll indicator on the right edge of the screen
NSColor(white: 0.33, alpha: 1).setStroke()
let track = NSBezierPath(); track.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: 210, startAngle: -30, endAngle: 30)
track.lineWidth = 7; track.lineCapStyle = .round; track.stroke()
orange.setStroke()
let thumb = NSBezierPath(); thumb.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: 210, startAngle: 18, endAngle: 30)
thumb.lineWidth = 7; thumb.lineCapStyle = .round; thumb.stroke()

NSGraphicsContext.restoreGraphicsState()
let data = rep.representation(using: .png, properties: [:])!
try! data.write(to: URL(fileURLWithPath: "store/hero-1440x720.png"))
print("store/hero-1440x720.png")
