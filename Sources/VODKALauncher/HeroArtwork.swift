import SwiftUI

/// Procedural Vice-City sunset backdrop for the hero stage and game library poster.
struct ViceSunsetBackdrop: View {
    var compact: Bool = false

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let horizonY = h * (compact ? 0.64 : 0.66)

            // 1. Twilight Vice City sky gradient
            let skyRect = CGRect(x: 0, y: 0, width: w, height: horizonY)
            ctx.fill(
                Path(skyRect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.08, green: 0.05, blue: 0.16),
                        Color(red: 0.34, green: 0.12, blue: 0.38),
                        Color(red: 0.85, green: 0.28, blue: 0.44),
                        Color(red: 0.99, green: 0.62, blue: 0.20),
                    ]),
                    startPoint: CGPoint(x: w * 0.5, y: 0),
                    endPoint: CGPoint(x: w * 0.5, y: horizonY)
                )
            )

            // 2. Retro Sunset Sun Disc with horizontal stripe cutouts
            let sunRadius = min(w, h) * (compact ? 0.34 : 0.38)
            let sunCenter = CGPoint(x: w * (compact ? 0.54 : 0.70), y: horizonY - sunRadius * 0.22)
            let sunPath = Path(ellipseIn: CGRect(
                x: sunCenter.x - sunRadius,
                y: sunCenter.y - sunRadius,
                width: sunRadius * 2,
                height: sunRadius * 2
            ))

            ctx.drawLayer { layer in
                layer.clip(to: sunPath)
                layer.fill(
                    sunPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 1.0, green: 0.85, blue: 0.30),
                            Color(red: 1.0, green: 0.44, blue: 0.36),
                            Color(red: 0.90, green: 0.18, blue: 0.54),
                        ]),
                        startPoint: CGPoint(x: sunCenter.x, y: sunCenter.y - sunRadius),
                        endPoint: CGPoint(x: sunCenter.x, y: sunCenter.y + sunRadius)
                    )
                )
                // Classic retro sun stripes
                if !compact {
                    for i in 0..<5 {
                        let y = sunCenter.y + CGFloat(i) * (sunRadius * 0.14) + 6
                        let barH = 2.0 + CGFloat(i) * 1.4
                        layer.blendMode = .destinationOut
                        layer.fill(Path(CGRect(x: sunCenter.x - sunRadius, y: y, width: sunRadius * 2, height: barH)), with: .color(.black))
                    }
                }
            }

            // 3. Distant city skyline silhouette along horizon
            let skylineColor = Color(red: 0.09, green: 0.05, blue: 0.14).opacity(0.82)
            var city = Path()
            city.move(to: CGPoint(x: 0, y: horizonY))
            let buildingSpecs: [(CGFloat, CGFloat, CGFloat)] = [
                (0.02, 0.05, 0.12), (0.08, 0.04, 0.22), (0.13, 0.06, 0.15),
                (0.20, 0.04, 0.27), (0.25, 0.05, 0.18), (0.32, 0.04, 0.11),
                (0.55, 0.05, 0.14), (0.62, 0.04, 0.24), (0.68, 0.05, 0.19),
                (0.75, 0.04, 0.28), (0.81, 0.06, 0.16), (0.89, 0.05, 0.21),
            ]
            for (xFrac, wFrac, hFrac) in buildingSpecs {
                let bx = w * xFrac
                let bw = w * wFrac
                let bh = h * hFrac * (compact ? 0.6 : 0.8)
                city.addRect(CGRect(x: bx, y: horizonY - bh, width: bw, height: bh))
            }
            ctx.fill(city, with: .color(skylineColor))

            // 4. Reflective ocean / highway floor
            let floorRect = CGRect(x: 0, y: horizonY, width: w, height: h - horizonY)
            ctx.fill(
                Path(floorRect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.22, green: 0.08, blue: 0.26),
                        Color(red: 0.08, green: 0.06, blue: 0.12),
                        VodkaTheme.windowBg,
                    ]),
                    startPoint: CGPoint(x: w * 0.5, y: horizonY),
                    endPoint: CGPoint(x: w * 0.5, y: h)
                )
            )

            // Sun reflection shimmer lines on water
            for i in 0..<8 {
                let t = CGFloat(i) / 8.0
                let ry = horizonY + 4 + t * (h - horizonY) * 0.55
                let rw = sunRadius * (1.25 - t * 0.9)
                let rx = sunCenter.x - rw * 0.5
                ctx.fill(
                    RoundedRectangle(cornerRadius: 2).path(in: CGRect(x: rx, y: ry, width: rw, height: 2.2)),
                    with: .color(Color(red: 1.0, green: 0.62, blue: 0.30).opacity(0.42 - t * 0.35))
                )
            }

            // 5. Stylized palm tree silhouettes on right/left edges
            let palmColor = Color(red: 0.03, green: 0.02, blue: 0.05)
            if !compact {
                drawPalm(in: &ctx, base: CGPoint(x: w * 0.89, y: horizonY + 34), height: h * 0.52, lean: -22, color: palmColor)
                drawPalm(in: &ctx, base: CGPoint(x: w * 0.95, y: horizonY + 44), height: h * 0.38, lean: -12, color: palmColor)
            } else {
                drawPalm(in: &ctx, base: CGPoint(x: w * 0.84, y: horizonY + 12), height: h * 0.56, lean: -8, color: palmColor)
            }

            // 6. Smooth bottom & left Rockstar dark readability fade
            ctx.fill(
                Path(CGRect(x: 0, y: 0, width: w, height: h)),
                with: .linearGradient(
                    Gradient(colors: [
                        VodkaTheme.windowBg.opacity(compact ? 0.15 : 0.72),
                        VodkaTheme.windowBg.opacity(0.18),
                        .clear,
                    ]),
                    startPoint: CGPoint(x: 0, y: h * 0.5),
                    endPoint: CGPoint(x: w * 0.75, y: h * 0.5)
                )
            )
            ctx.fill(
                Path(CGRect(x: 0, y: h * 0.35, width: w, height: h * 0.65)),
                with: .linearGradient(
                    Gradient(colors: [.clear, VodkaTheme.windowBg.opacity(0.88), VodkaTheme.windowBg]),
                    startPoint: CGPoint(x: w * 0.5, y: h * 0.35),
                    endPoint: CGPoint(x: w * 0.5, y: h)
                )
            )
        }
    }

    private func drawPalm(in ctx: inout GraphicsContext, base: CGPoint, height: CGFloat, lean: CGFloat, color: Color) {
        let top = CGPoint(x: base.x + lean, y: base.y - height)
        var trunk = Path()
        trunk.move(to: CGPoint(x: base.x - 4, y: base.y))
        trunk.addQuadCurve(to: CGPoint(x: top.x - 1.5, y: top.y), control: CGPoint(x: base.x + lean * 0.3, y: base.y - height * 0.5))
        trunk.addLine(to: CGPoint(x: top.x + 1.5, y: top.y))
        trunk.addQuadCurve(to: CGPoint(x: base.x + 4, y: base.y), control: CGPoint(x: base.x + lean * 0.3 + 5, y: base.y - height * 0.5))
        trunk.closeSubpath()
        ctx.fill(trunk, with: .color(color))

        let frondAngles: [CGFloat] = [-2.5, -1.8, -0.9, -0.25, 0.35, 1.0]
        let frondLen = height * 0.44
        for angle in frondAngles {
            let end = CGPoint(x: top.x + cos(angle) * frondLen, y: top.y + sin(angle) * frondLen + 14)
            let ctrl = CGPoint(x: top.x + cos(angle) * frondLen * 0.55, y: top.y + sin(angle) * frondLen * 0.45 - 10)
            var frond = Path()
            frond.move(to: top)
            frond.addQuadCurve(to: end, control: ctrl)
            frond.addQuadCurve(to: top, control: CGPoint(x: ctrl.x, y: ctrl.y + 8))
            frond.closeSubpath()
            ctx.fill(frond, with: .color(color))
        }
    }
}

/// Rockstar-style hexagonal/square crest emblem.
struct RockstarCrestLogo: View {
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(VodkaTheme.goldGradient)
                .frame(width: size, height: size)
                .shadow(color: VodkaTheme.rockstarGold.opacity(0.35), radius: 8, y: 2)

            HStack(spacing: 0.5) {
                Text("V")
                    .font(.system(size: size * 0.54, weight: .black, design: .default))
                    .foregroundStyle(Color.black)
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.22, weight: .black))
                    .foregroundStyle(Color.black)
                    .offset(x: -1, y: size * 0.14)
            }
        }
    }
}
