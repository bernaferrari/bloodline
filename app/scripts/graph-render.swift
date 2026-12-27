import AppKit

// Inspect the two bends around the forecast merge in the Orchard fixture.
// Each pixel column needs solid ink through the shared row boundary.
func inspect(_ view: String, x: Int, y: Int, step: Int, portraits: Bool, crimson: Bool = false) throws {
    let file = URL(fileURLWithPath: "out/\(view).png")
    let bitmap = NSBitmapImageRep(data: try Data(contentsOf: file))!
    let scale = bitmap.pixelsWide / 1440
    for seam in [y-step/2,y+step/2] {
        let sections = ((x-4)*scale..<(x+4)*scale).map { col in
            ((seam-7)*scale..<(seam+7)*scale).filter { row in
                let ink = bitmap.colorAt(x: col, y: row)!.usingColorSpace(.sRGB)!
                return ink.redComponent > 0.65 && ink.redComponent > ink.greenComponent + 0.15
            }
        }
        guard sections.allSatisfy({ $0.count >= 2 * scale }) else {
            print("Broken branch stroke in \(view) near y = \(seam)")
            exit(1)
        }
        // A nearly horizontal center puts the turn too close to the
        // markers. The two strokes must descend in opposite directions.
        let rise = sections.last!.first! - sections.first!.first!
        let direction = seam < y ? -1 : 1
        guard rise * direction >= 4 * scale else {
            print("Abrupt branch bend in \(view) near y = \(seam)")
            exit(1)
        }
    }
    // A portrait marks each change of author, a small ring marks a merge
    // and a plain dot marks another commit by the same author.
    if portraits {
        let rail = x - 14
        func sample(_ index: Int, _ dx: Int, _ dy: Int) -> NSColor {
            bitmap.colorAt(x: (rail + dx)*scale, y: (y + (index - 8) * step + dy)*scale)!.usingColorSpace(.sRGB)!
        }
        for index in [0, 9, 12] {
            let ink = sample(index, -8, 3)
            guard ink.greenComponent > ink.redComponent + 0.25 else {
                print("Missing author on graph row \(index) in \(view)")
                exit(1)
            }
        }
        for index in [3, 8] {
            let hole = sample(index, 0, 0), ring = sample(index, 4, 0)
            guard ring.redComponent > hole.redComponent + 0.3 else {
                print("Missing merge ring on graph row \(index) in \(view)")
                exit(1)
            }
        }
        let dot = sample(13, 0, 0), beside = sample(13, -9, 3)
        guard dot.redComponent > 0.6, beside.greenComponent < 0.3 else {
            print("Missing plain dot on graph row 13 in \(view)")
            exit(1)
        }
    }
    if portraits {
        // Compare the solid main stroke with both sides of an ordinary
        // commit. Ignore the faint halo and the white initials.
        let rail = x - 14
        func thickness(_ offsets: Range<Int>, _ row: Int) -> Int {
            let y = (y + (row - 8) * step) * scale
            return ((rail + offsets.lowerBound)*scale..<(rail + offsets.upperBound)*scale).filter { col in
                let ink = bitmap.colorAt(x: col, y: y)!.usingColorSpace(.sRGB)!
                if crimson { return ink.redComponent > 0.8 && ink.greenComponent < 0.58 && ink.blueComponent < 0.62 }
                return ink.blueComponent > 0.76 && ink.redComponent > 0.44 && ink.redComponent < 0.78
            }.count
        }
        let width = thickness(-6..<6, 1)
        for row in [2, 4] {
            guard width > 0, thickness(-15 ..< -8, row) == width, thickness(8..<15, row) == width else {
                print("Portrait ring and branch width differ in \(view) at row \(row)")
                exit(1)
            }
        }
        print("Matching branch and portrait widths in \(view) at \(width) pixels")
    }
    print("Continuous branch strokes in \(view)")
}

try inspect("history", x: 266, y: 506, step: 44, portraits: true)
try inspect("detail", x: 266, y: 506, step: 44, portraits: true)
try inspect("dots", x: 260, y: 506, step: 44, portraits: false)
try inspect("crimson", x: 266, y: 506, step: 44, portraits: true, crimson: true)

// The fixture ends December 24. Check all 28 tile centers, including
// the front week where a single Blood canvas would run out of triangles.
func inspectCalendar(_ view: String, selected: Bool) throws {
    let file = URL(fileURLWithPath: "out/\(view).png")
    let image = NSBitmapImageRep(data: try Data(contentsOf: file))!
    let scale = image.pixelsWide / 1440
    let dates: Set<Int> = [1, 3, 6, 8, 10, 11, 13, 16, 17, 18, 20, 21, 22, 24]
    for index in 0..<28 {
        let row = index / 7
        let column = index % 7
        let x = 16 + (3.5 - Double(row)) * 7 + (Double(column) + 0.5) * (156.0 / 7)
        let pixel = image.colorAt(x: Int(x * Double(scale)), y: (722 + row * 19) * scale)!.usingColorSpace(.sRGB)!
        let ruby = pixel.redComponent > 0.6
        let peach = ruby && pixel.greenComponent > 0.4
        guard pixel.redComponent > 0.10, ruby == dates.contains(index - 3), peach == (selected && index == 27) else {
            print("Unexpected calendar tile \(index) in \(view)")
            exit(1)
        }
    }
    print("Verified all four weeks in \(view)")
}
try inspectCalendar("crimson", selected: false)
try inspectCalendar("crimson-day", selected: true)

// Detect loss of the Metal material, missing parent tubes or a replay
// that accidentally paints future commits. Sample only the graph surface.
func bloodline(_ view: String) throws -> (red: Int, cyan: Int) {
    let file = URL(fileURLWithPath: "out/\(view).png")
    let image = NSBitmapImageRep(data: try Data(contentsOf: file))!
    let scale = image.pixelsWide / 1440
    var red = 0, cyan = 0
    for y in stride(from: 80, to: 710, by: 4) {
        for x in stride(from: 60, to: 1380, by: 4) {
            let p = image.colorAt(x: x * scale, y: y * scale)!.usingColorSpace(.sRGB)!
            if p.redComponent > 0.58 && p.redComponent > p.greenComponent + 0.24 { red += 1 }
            if p.greenComponent > 0.55 && p.blueComponent > p.redComponent + 0.20 { cyan += 1 }
        }
    }
    return (red, cyan)
}
let glass = try bloodline("bloodline")
let fallback = try bloodline("bloodline-flat")
let replay = try bloodline("bloodline-replay")
guard glass.red > fallback.red, fallback.red > 300, fallback.cyan > 60,
      glass.cyan > 150, replay.red > 200, replay.red < glass.red / 2 else {
    print("Unexpected Bloodline scenes", glass, fallback, replay)
    exit(1)
}
print("Verified Bloodline glass, canvas and replay", glass, fallback, replay)

// A control added between paint marks prevents later labels from drawing.
// Check the cyan forecast ref above the branch, away from the cable.
let frame = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: "out/bloodline.png")))!
let factor = frame.pixelsWide / 1440
var letters = 0
for x in (450*factor)..<(544*factor) {
    for y in (249*factor)..<(264*factor) {
        let p = frame.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
        if p.greenComponent > 0.61 && p.blueComponent > p.redComponent + 0.20 { letters += 1 }
    }
}
guard letters > 20 else { print("Missing Bloodline ref labels"); exit(1) }
