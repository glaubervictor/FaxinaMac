import AppKit

// Uso: swift tools/gerar-icone.swift <pasta.iconset>
// Desenha o ícone do FaxinaMac: um HD sendo varrido por uma vassoura, no tema escuro do app.

func cor(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func linear(_ c0: UInt32, _ c1: UInt32, alpha0: CGFloat = 1, alpha1: CGFloat = 1) -> NSGradient {
    NSGradient(colorsAndLocations: (cor(c0, alpha0), 0), (cor(c1, alpha1), 1))!
}

/// Estrela de quatro pontas com lados côncavos, como os brilhos de faxina.
func brilho(centro: CGPoint, raio: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    let q = raio * 0.16
    let topo = CGPoint(x: centro.x, y: centro.y + raio)
    let direita = CGPoint(x: centro.x + raio, y: centro.y)
    let baixo = CGPoint(x: centro.x, y: centro.y - raio)
    let esquerda = CGPoint(x: centro.x - raio, y: centro.y)
    p.move(to: topo)
    p.curve(to: direita, controlPoint1: CGPoint(x: centro.x + q, y: centro.y + q), controlPoint2: CGPoint(x: centro.x + q, y: centro.y + q))
    p.curve(to: baixo, controlPoint1: CGPoint(x: centro.x + q, y: centro.y - q), controlPoint2: CGPoint(x: centro.x + q, y: centro.y - q))
    p.curve(to: esquerda, controlPoint1: CGPoint(x: centro.x - q, y: centro.y - q), controlPoint2: CGPoint(x: centro.x - q, y: centro.y - q))
    p.curve(to: topo, controlPoint1: CGPoint(x: centro.x - q, y: centro.y + q), controlPoint2: CGPoint(x: centro.x - q, y: centro.y + q))
    p.close()
    return p
}

func desenhar(_ lado: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: lado, pixelsHigh: lado, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high

    let s = CGFloat(lado)
    let k = s / 1024
    func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
    func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: x * k, y: y * k, width: w * k, height: h * k)
    }
    func sombra(_ blur: CGFloat, _ dy: CGFloat, _ alfa: CGFloat = 0.5, _ bloco: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowBlurRadius = blur * k
        sh.shadowOffset = NSSize(width: 0, height: dy * k)
        sh.shadowColor = NSColor.black.withAlphaComponent(alfa)
        sh.set()
        bloco()
        NSGraphicsContext.restoreGraphicsState()
    }

    // Corpo no grid do macOS: 824x824 com cantos arredondados
    let corpo = R(100, 100, 824, 824)
    let forma = NSBezierPath(roundedRect: corpo, xRadius: 185 * k, yRadius: 185 * k)
    sombra(28, -14, 0.5) {
        cor(0x1B1D1F).setFill()
        forma.fill()
    }

    NSGraphicsContext.saveGraphicsState()
    forma.addClip()

    // Fundo escuro do app
    linear(0x34383E, 0x151719).draw(in: forma, angle: -90)

    // Aura azul atrás do HD
    let aura = NSGradient(colorsAndLocations: (cor(0x2389F7, 0.42), 0), (cor(0x2389F7, 0.12), 0.55), (cor(0x2389F7, 0), 1))!
    aura.draw(fromCenter: P(512, 610), radius: 0, toCenter: P(512, 610), radius: 480 * k, options: [])

    // Realce suave no topo
    let topo = NSGradient(colorsAndLocations: (NSColor.white.withAlphaComponent(0.09), 0), (NSColor.white.withAlphaComponent(0), 1))!
    topo.draw(in: NSBezierPath(ovalIn: R(150, 540, 724, 480)), relativeCenterPosition: .zero)

    // HD
    let hd = R(206, 534, 612, 326)
    let hdForma = NSBezierPath(roundedRect: hd, xRadius: 80 * k, yRadius: 80 * k)
    sombra(36, -18, 0.55) {
        cor(0xD7DEE6).setFill()
        hdForma.fill()
    }

    NSGraphicsContext.saveGraphicsState()
    hdForma.addClip()
    linear(0xF8FBFF, 0xB4BFCC).draw(in: hdForma, angle: -90)
    cor(0x8A97A6, 0.55).setFill()
    R(206, 534, 612, 134).fill()
    cor(0xFFFFFF, 0.72).setFill()
    R(206, 705, 612, 3.5).fill()
    // reflexo diagonal no topo
    cor(0xFFFFFF, 0.28).setFill()
    let reflexo = NSBezierPath()
    reflexo.move(to: P(206, 860))
    reflexo.line(to: P(556, 860))
    reflexo.line(to: P(420, 705))
    reflexo.line(to: P(206, 705))
    reflexo.close()
    reflexo.fill()
    // slot frontal
    let slot = NSBezierPath(roundedRect: R(266, 585, 330, 34), xRadius: 17 * k, yRadius: 17 * k)
    cor(0x2F3740, 0.94).setFill()
    slot.fill()
    cor(0xFFFFFF, 0.20).setStroke()
    slot.lineWidth = 3 * k
    slot.stroke()
    // LED
    let halo = NSGradient(colorsAndLocations: (cor(0x5FC1FF, 0.80), 0), (cor(0x2389F7, 0), 1))!
    halo.draw(in: NSBezierPath(ovalIn: R(676, 534, 124, 124)), relativeCenterPosition: .zero)
    let led = NSBezierPath(ovalIn: R(714, 571, 48, 48))
    linear(0x9FE0FF, 0x2389F7).draw(in: led, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    cor(0xFFFFFF, 0.60).setStroke()
    let hdBorda = NSBezierPath(roundedRect: hd.insetBy(dx: 3 * k, dy: 3 * k), xRadius: 77 * k, yRadius: 77 * k)
    hdBorda.lineWidth = 4 * k
    hdBorda.stroke()

    // Vassoura: sistema local com origem na base das cerdas e +y ao longo do cabo
    let origem = P(512, 392)
    let topoMundo = P(764, 792)
    let ang = atan2(topoMundo.y - origem.y, topoMundo.x - origem.x)
    let compCabo = hypot(topoMundo.x - origem.x, topoMundo.y - origem.y) / k

    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    ctx.translateBy(x: origem.x, y: origem.y)
    ctx.rotate(by: ang - .pi / 2)
    ctx.scaleBy(x: k, y: k)

    // cerdas
    let yTopo = -46.0
    let yPonta = -226.0
    let meiaBase = 92.0
    let meiaPonta = 124.0
    let r = 26.0
    let cerdas = NSBezierPath()
    cerdas.move(to: CGPoint(x: -meiaBase, y: yTopo))
    cerdas.line(to: CGPoint(x: -meiaPonta, y: yPonta + r))
    cerdas.curve(to: CGPoint(x: -meiaPonta + r, y: yPonta), controlPoint1: CGPoint(x: -meiaPonta, y: yPonta + r * 0.45), controlPoint2: CGPoint(x: -meiaPonta + r * 0.45, y: yPonta))
    cerdas.line(to: CGPoint(x: meiaPonta - r, y: yPonta))
    cerdas.curve(to: CGPoint(x: meiaPonta, y: yPonta + r), controlPoint1: CGPoint(x: meiaPonta - r * 0.45, y: yPonta), controlPoint2: CGPoint(x: meiaPonta, y: yPonta + r * 0.45))
    cerdas.line(to: CGPoint(x: meiaBase, y: yTopo))
    cerdas.close()

    NSGraphicsContext.saveGraphicsState()
    let sombraCerdas = NSShadow()
    sombraCerdas.shadowBlurRadius = 22
    sombraCerdas.shadowOffset = NSSize(width: 0, height: -12)
    sombraCerdas.shadowColor = NSColor.black.withAlphaComponent(0.5)
    sombraCerdas.set()
    linear(0xA9DEFF, 0x2389F7).draw(in: cerdas, angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // divisões das cerdas
    NSGraphicsContext.saveGraphicsState()
    cerdas.addClip()
    for i in -3...3 {
        let frac = CGFloat(i) / 3.0
        let xt = frac * 88
        let xb = frac * 118
        let linha = NSBezierPath()
        linha.move(to: CGPoint(x: xt, y: yTopo))
        linha.line(to: CGPoint(x: xb, y: yPonta))
        linha.lineWidth = 5
        cor(0x0E4A96, 0.30).setStroke()
        linha.stroke()
        let luz = NSBezierPath()
        luz.move(to: CGPoint(x: xt + 6, y: yTopo))
        luz.line(to: CGPoint(x: xb + 6, y: yPonta))
        luz.lineWidth = 3
        cor(0xC7E9FF, 0.34).setStroke()
        luz.stroke()
    }
    NSGraphicsContext.restoreGraphicsState()

    // encaixe (ferrule)
    let enc = NSBezierPath(roundedRect: NSRect(x: -102, y: -66, width: 204, height: 86), xRadius: 26, yRadius: 26)
    NSGraphicsContext.saveGraphicsState()
    let encSombra = NSShadow()
    encSombra.shadowBlurRadius = 16
    encSombra.shadowOffset = NSSize(width: 0, height: -8)
    encSombra.shadowColor = NSColor.black.withAlphaComponent(0.40)
    encSombra.set()
    linear(0xEFF7FF, 0xA6CCF2).draw(in: enc, angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    cor(0xFFFFFF, 0.60).setStroke()
    let encBorda = NSBezierPath(roundedRect: NSRect(x: -99, y: -63, width: 198, height: 80), xRadius: 23, yRadius: 23)
    encBorda.lineWidth = 3
    encBorda.stroke()
    // faixa azul no encaixe
    let faixa = NSBezierPath(roundedRect: NSRect(x: -102, y: -66, width: 204, height: 26), xRadius: 13, yRadius: 13)
    linear(0x4FA9FF, 0x1D74E0).draw(in: faixa, angle: -90)

    // cabo
    let cabo = NSBezierPath(roundedRect: NSRect(x: -21, y: -6, width: 42, height: compCabo + 21), xRadius: 21, yRadius: 21)
    NSGraphicsContext.saveGraphicsState()
    let caboSh = NSShadow()
    caboSh.shadowBlurRadius = 18
    caboSh.shadowOffset = NSSize(width: 0, height: 10)
    caboSh.shadowColor = NSColor.black.withAlphaComponent(0.45)
    caboSh.set()
    linear(0x58B0FF, 0x1E77E6).draw(in: cabo, angle: 0)
    NSGraphicsContext.restoreGraphicsState()
    // brilho do cabo
    let brilhoCabo = NSBezierPath(roundedRect: NSRect(x: 7, y: 10, width: 6, height: compCabo - 14), xRadius: 3, yRadius: 3)
    cor(0xBFE3FF, 0.55).setFill()
    brilhoCabo.fill()

    ctx.restoreGState()

    // brilhos de faxina
    for (centro, raio, c, alfa) in [
        (P(306, 778), 62 * k, UInt32(0xFFFFFF), CGFloat(1.0)),
        (P(392, 704), 24 * k, UInt32(0xFFFFFF), CGFloat(0.85)),
        (P(770, 432), 44 * k, UInt32(0xFFFFFF), CGFloat(0.96)),
        (P(706, 370), 22 * k, UInt32(0x9AD6FF), CGFloat(0.9)),
        (P(330, 306), 36 * k, UInt32(0x9AD6FF), CGFloat(0.95)),
        (P(274, 256), 16 * k, UInt32(0xFFFFFF), CGFloat(0.8)),
    ] {
        cor(c, alfa).setFill()
        brilho(centro: centro, raio: raio).fill()
    }

    NSGraphicsContext.restoreGraphicsState()

    // contorno interno sutil
    let borda = NSBezierPath(roundedRect: corpo.insetBy(dx: 2 * k, dy: 2 * k), xRadius: 183 * k, yRadius: 183 * k)
    cor(0xFFFFFF, 0.16).setStroke()
    borda.lineWidth = 4 * k
    borda.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let destino = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: destino, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for escala in [1, 2] {
        let sufixo = escala == 2 ? "@2x" : ""
        try desenhar(base * escala).write(to: URL(fileURLWithPath: "\(destino)/icon_\(base)x\(base)\(sufixo).png"))
    }
}
