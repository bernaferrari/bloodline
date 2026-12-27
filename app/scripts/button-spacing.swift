// Verify painted labels, including the actual font metrics and ellipsis.
// Each point identifies the center of a control in the 1440 x 860 fixture.
import AppKit

func check(_ view: String, _ names: [(String, Int, Int)], primary: Bool = false, maxWidth: Int = 105, ink level: CGFloat = 145, over ground: CGFloat = 29) throws {
    let file = URL(fileURLWithPath: "out/\(view).png")
    let bitmap = NSBitmapImageRep(data: try Data(contentsOf: file))!
    let scale = bitmap.pixelsWide / 1440
    precondition(scale > 0 && bitmap.pixelsHigh == 860 * scale)
    func red(_ x: Int, _ y: Int) -> CGFloat {
        bitmap.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!.redComponent * 255
    }
    for (name, cx, cy) in names {
        let y = cy * scale
        var left = cx * scale, right = left
        // Sample the uninterrupted band of background just above the text.
        func inside(_ x: Int) -> Bool { red(x, y - 10 * scale) > (primary ? 100 : ground) }
        while left > 0 && inside(left - 1) { left -= 1 }
        while right < bitmap.pixelsWide - 1 && inside(right + 1) { right += 1 }
        precondition((50*scale...maxWidth*scale).contains(right-left+1), "Missing \(name) in \(view)")
        let ink = (left...right).filter { x in
            (y-8*scale...y+8*scale).contains { row in
                primary ? red(x, row) < 80 : red(x, row) > level
            }
        }
        precondition(!ink.isEmpty, "Missing \(name) label")
        let l = Double(ink.first! - left) / Double(scale)
        let r = Double(right - ink.last!) / Double(scale)
        print("\(name) padding in points   left \(l)   right \(r)")
        precondition(min(l, r) >= 7 && abs(l-r) <= 2, "Unbalanced \(name)")
    }
}
try check("history", [("History", 281, 23)])
try check("changes", [("Changes", 360, 23)])
try check("changes", [("Commit 1 file to main", 448, 798)], maxWidth: 440, ink: 125)
try check("sync", [("Fetch", 790, 374), ("Merge…", 990, 374), ("Rebase…", 1070, 374), ("Compare", 1152, 374)])
try check("sync", [("Pull and rebase…", 887, 374)], primary: true, maxWidth: 135)
try check("integrate", [("Write the message…", 1157, 652), ("View 1 file", 1279, 652)], maxWidth: 150, over: 44)
try check("integrate", [("Review merge", 1257, 731)], primary: true, maxWidth: 135)
