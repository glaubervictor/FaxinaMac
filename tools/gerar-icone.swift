import AppKit

// Uso: swift tools/gerar-icone.swift <pasta.iconset>
let destino = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: destino, withIntermediateDirectories: true)

func desenhar(_ lado: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: lado, pixelsHigh: lado, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(lado)
    let fundo = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
    NSGradient(starting: NSColor(red: 0.42, green: 0.60, blue: 1.0, alpha: 1),
               ending: NSColor(red: 0.18, green: 0.32, blue: 0.95, alpha: 1))!
        .draw(in: NSBezierPath(roundedRect: fundo, xRadius: s * 0.18, yRadius: s * 0.18), angle: -90)
    let config = NSImage.SymbolConfiguration(pointSize: s * 0.42, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    let simbolo = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)!
        .withSymbolConfiguration(config)!
    let t = simbolo.size
    simbolo.draw(in: NSRect(x: (s - t.width) / 2, y: (s - t.height) / 2, width: t.width, height: t.height))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    for escala in [1, 2] {
        let sufixo = escala == 2 ? "@2x" : ""
        try desenhar(base * escala).write(to: URL(fileURLWithPath: "\(destino)/icon_\(base)x\(base)\(sufixo).png"))
    }
}
