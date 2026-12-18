// 星河圣诞树 · Galaxy Christmas Tree（车机复刻版 v0.2.4）
// 参考作品：https://github.com/zwxll/galaxy-christmas-tree （作者 zwxll）
// 纯代码程序化粒子复刻：无任何贴图、字体、音频依赖。
// 内核约定：单粒只做一次三角函数抖动，禁止在粒子循环内做多次哈希，
// 恒定态（morph=0、intro 结束）不承担分支开销。

import Foundation

// MARK: - 常量

private let GT_TAU: Double = 6.283185307179586
private let GT_TOP: Double = 9.50
private let GT_BOTTOM: Double = 0.88
private let GT_SPAN: Double = 8.62
private let GT_TURNS_TAU: Double = 30.47345025102947
private let GT_BASE_R: Double = 3.92
private let GT_INTRO_SEC: Double = 3.60
private let GT_CAM_Z: Double = 15.0
private let GT_CAM_Y: Double = 0.90

// MARK: - 状态

private class GtBus {
    var lastNow: Double = -1.0
    var t: Double = 0.0
    var intro: Double = 0.0
    var morph: Double = 0.0
    var parkT: Double = 0.0
    var armed: Bool = true
    var showPhase: Double = 0.0
    var showT: Double = 0.0
}

private let gGt = GtBus()

private struct GtCam {
    var focal: Double
    var cx: Double
    var horizon: Double
    var camY: Double
    var camZ: Double
    var cs: Double
    var sn: Double
    var unit: Double
}

private func gtSstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let t = dClamp((x - e0) / dMax(e1 - e0, 0.0001), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
}

// MARK: - 夜空

private func gtDrawSky(canvas: DashCanvas, W: Double, H: Double, unit: Double) {
    canvas.fillLinearGradient(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: H),
        x1: 0.0, y1: 0.0, x2: 0.0, y2: H,
        colors: [
            rgba(6.0, 5.0, 18.0),
            rgba(10.0, 9.0, 34.0),
            rgba(9.0, 15.0, 46.0),
            rgba(4.0, 7.0, 20.0)
        ],
        locations: [0.0, 0.42, 0.74, 1.0]
    )

    canvas.drawRadialGlow(
        cx: W * 0.5,
        cy: H * 0.80,
        radius: H * 0.54,
        innerColor: rgba(96.0, 118.0, 210.0, 0.15),
        outerColor: rgba(96.0, 118.0, 210.0, 0.0)
    )

    let bw = 26.0 * unit
    let beam = DashPath()
    beam.moveTo(W * 0.5 - bw, H)
    beam.lineTo(W * 0.5 - bw * 0.22, H * 0.30)
    beam.lineTo(W * 0.5 + bw * 0.22, H * 0.30)
    beam.lineTo(W * 0.5 + bw, H)
    beam.close()
    canvas.fillPath(path: beam, color: rgba(120.0, 150.0, 235.0, 0.055))
}

private func gtDrawBackgroundStars(
    canvas: DashCanvas,
    W: Double,
    H: Double,
    tau: Double,
    count: Int,
    unit: Double
) {
    for i in 0..<count {
        let fi = toDouble(i)
        let sx = dAbs(dRem(dSin(fi * 12.9898) * 43758.5453, 1.0)) * W
        let sy = dAbs(dRem(dSin(fi * 7.2331) * 27355.113, 1.0)) * H * 0.84
        let tw = 0.5 + 0.5 * dSin(tau * 1.3 + fi * 2.17)
        canvas.fillCircle(
            cx: sx, cy: sy,
            radius: (0.35 + 0.55 * dAbs(dSin(fi * 3.31))) * unit,
            color: rgba(198.0, 214.0, 255.0, 0.10 + 0.40 * tw)
        )
    }
}

// MARK: - 地面星盘

private func gtDrawBase(
    canvas: DashCanvas,
    cam: GtCam,
    front: Double,
    morph: Double,
    tau: Double
) {
    let unit = cam.unit

    // 同心环
    let reveal = gtSstep(0.0, 0.32, front * 1.15)
    if reveal > 0.004 {
        for ri in 0..<3 {
            let ringR = 1.55 + toDouble(ri) * 1.38
            let spin = tau * (0.22 - toDouble(ri) * 0.05)
            for j in 0..<90 {
                let fj = toDouble(j)
                let a = fj * 0.06981 + spin
                let rr = ringR * (1.0 + dSin(fj * 2.71 + toDouble(ri)) * 0.09)
                let boost = 1.0 + morph * 0.85
                let X = dCos(a + morph * 1.4) * rr * boost
                let Z = dSin(a + morph * 1.4) * rr * boost
                let Xr = X * cam.cs - Z * cam.sn
                let Zr = X * cam.sn + Z * cam.cs
                let dpt = cam.camZ + Zr
                let iv = cam.focal / dMax(dpt, 1.4)
                let px = cam.cx + Xr * iv
                let py = cam.horizon + cam.camY * iv
                let tw = 0.55 + 0.45 * dSin(tau * 1.7 + fj * 0.63)
                canvas.fillCircle(
                    cx: px, cy: py,
                    radius: (0.75 + 0.7 * tw) * unit,
                    color: rgba(158.0, 200.0, 255.0, (0.22 + 0.48 * tw) * reveal)
                )
            }
        }
    }

    // 四条旋臂
    let revealArm = gtSstep(0.0, 0.28, front * 1.22)
    if revealArm <= 0.004 {
        return
    }
    for ai in 0..<4 {
        let base = toDouble(ai) * 1.5707963
        for j in 0..<22 {
            let fj = toDouble(j)
            let u = fj * 0.04545
            let a = base + u * 1.55 + tau * 0.16 + morph * 1.6
            let rr = (0.62 + u * 4.35) * (1.0 + morph * 0.8)
            let X = dCos(a) * rr
            let Z = dSin(a) * rr
            let Xr = X * cam.cs - Z * cam.sn
            let Zr = X * cam.sn + Z * cam.cs
            let dpt = cam.camZ + Zr
            let iv = cam.focal / dMax(dpt, 1.4)
            let px = cam.cx + Xr * iv
            let py = cam.horizon + cam.camY * iv
            let tw = 0.5 + 0.5 * dSin(tau * 2.3 + u * 9.0)
            canvas.fillCircle(
                cx: px, cy: py,
                radius: (0.7 + 0.8 * tw) * unit,
                color: rgba(255.0, 226.0, 176.0, (0.14 + 0.38 * tw) * revealArm * (1.0 - 0.45 * u))
            )
        }
    }
}

// MARK: - 树体分层

private func gtDrawTreeLayer(
    canvas: DashCanvas,
    cam: GtCam,
    layer: Int,
    count: Int,
    front: Double,
    morph: Double,
    tau: Double,
    yaw: Double
) {
    var cr = 255.0
    var cg = 232.0
    var cb = 188.0
    var baseA = 0.74
    var radPx = 1.42
    var sideK = 2.00
    var angOff = 0.0
    var tMin = 0.0
    var jit = 0.50
    var seed = 1.37

    if layer == 1 {
        cr = 158.0
        cg = 214.0
        cb = 255.0
        baseA = 0.58
        radPx = 1.20
        sideK = 3.24
        angOff = 0.42
        jit = 0.32
        seed = 2.11
    } else if layer == 2 {
        cr = 255.0
        cg = 250.0
        cb = 232.0
        baseA = 0.88
        radPx = 1.90
        sideK = 2.40
        angOff = 0.20
        jit = 0.10
        seed = 3.07
    } else if layer == 3 {
        cr = 196.0
        cg = 214.0
        cb = 255.0
        baseA = 0.50
        radPx = 1.15
        sideK = 0.84
        angOff = 2.35
        jit = 0.28
        seed = 4.13
    } else if layer == 4 {
        cr = 138.0
        cg = 182.0
        cb = 236.0
        baseA = 0.36
        radPx = 0.86
        sideK = 1.72
        angOff = 1.10
        jit = 0.86
        seed = 5.29
    } else if layer == 5 {
        cr = 255.0
        cg = 206.0
        cb = 148.0
        baseA = 0.56
        radPx = 1.08
        sideK = 2.10
        angOff = 0.88
        tMin = 0.02
        jit = 0.60
        seed = 6.61
    }

    let invN = 1.0 / toDouble(count)
    let angBase = yaw + angOff
    let tauW = tau * 1.9
    let introOn = front < 1.055
    let scatterOn = morph > 0.012
    let unit = cam.unit

    for i in 0..<(count / 2) {
        let fi = toDouble(i * 2)
        let h = tMin + (1.0 - tMin) * (fi * invN)
        if h > front {
            continue
        }

        let sd = dSin(fi * seed) * 0.5
        let sw = dSin(h * 15.0796 + 0.6)
        let wdt = (0.10 + 0.13 * sw * sw) * (1.0 - 0.5 * h)
        let rr = GT_BASE_R * (1.0 - h) * (1.0 + 0.12 * h)
        let rad = rr + sd * (0.34 + wdt) * sideK

        var ang = GT_TURNS_TAU * h + angBase + sd * jit
        var yWorld = GT_BOTTOM + GT_SPAN * h
        var radK = 1.0
        if scatterOn {
            ang = ang + morph * (dSin(fi * 2.39) * 1.85 + 0.9)
            radK = 1.0 + morph * (0.38 + 0.66 * dSin(fi * 4.71))
            yWorld = yWorld + morph * (dSin(fi * 5.87) * 2.1 + 0.55)
        }

        let X = dCos(ang) * rad * radK
        let Z = dSin(ang) * rad * radK
        let Xr = X * cam.cs - Z * cam.sn
        let Zr = X * cam.sn + Z * cam.cs
        let dpt = cam.camZ + Zr
        if dpt < 1.5 {
            continue
        }
        let iv = cam.focal / dpt
        let px = cam.cx + Xr * iv
        let py = cam.horizon - (yWorld - cam.camY) * iv
        let tw = 0.5 + 0.5 * dSin(tauW + h * 22.0 + fi * 0.87)

        var pup = 1.0
        var lead = 1.0
        if introOn {
            let age = dClamp((front - h) * 4.2, 0.0, 1.0)
            pup = 1.0 + 0.66 * (1.0 - age)
            lead = 1.0 + 0.80 * (1.0 - age)
        }

        canvas.fillCircle(
            cx: px, cy: py,
            radius: radPx * pup * (0.82 + 0.34 * tw) * unit,
            color: rgba(
                cr + (255.0 - cr) * h * 0.50,
                cg + (226.0 - cg) * h * 0.28,
                cb - cb * h * 0.16,
                dMin(0.96, baseA * (0.55 + 0.55 * tw) * lead * (1.0 + 0.26 * (1.0 - h)))
            )
        )
    }
}


// MARK: - 螺旋光带（线段连续绘制）

private func gtDrawRibbon(
    canvas: DashCanvas,
    cam: GtCam,
    layer: Int,
    count: Int,
    front: Double,
    morph: Double,
    tau: Double,
    yaw: Double
) {
    var cr = 255.0
    var cg = 232.0
    var cb = 186.0
    var lineW = 1.85
    var sideK = 2.00
    var angOff = 0.0
    var seed = 1.37
    var jit = 0.50
    var alpha = 0.62

    if layer == 1 {
        cr = 168.0
        cg = 220.0
        cb = 255.0
        lineW = 1.45
        sideK = 3.30
        angOff = 0.46
        seed = 2.11
        jit = 0.30
        alpha = 0.48
    } else if layer == 3 {
        cr = 205.0
        cg = 200.0
        cb = 255.0
        lineW = 1.15
        sideK = 0.86
        angOff = 2.35
        seed = 4.13
        jit = 0.26
        alpha = 0.40
    }

    let invN = 1.0 / toDouble(count)
    let angBase = yaw + angOff
    let scatterOn = morph > 0.012
    let unit = cam.unit
    var prevX = 0.0
    var prevY = 0.0
    var has = false

    for i in 0..<(count / 2) {
        let fi = toDouble(i * 2)
        let h = fi * invN
        if h > front {
            has = false
            continue
        }

        let sd = dSin(fi * seed) * 0.5
        let sw = dSin(h * 15.0796 + 0.6)
        let wdt = (0.10 + 0.13 * sw * sw) * (1.0 - 0.5 * h)
        let rr = GT_BASE_R * (1.0 - h) * (1.0 + 0.12 * h)
        let rad = rr + sd * (0.34 + wdt) * sideK

        var ang = GT_TURNS_TAU * h + angBase + sd * jit
        var yWorld = GT_BOTTOM + GT_SPAN * h
        var radK = 1.0
        if scatterOn {
            ang = ang + morph * (dSin(fi * 2.39) * 1.85 + 0.9)
            radK = 1.0 + morph * (0.38 + 0.66 * dSin(fi * 4.71))
            yWorld = yWorld + morph * (dSin(fi * 5.87) * 2.1 + 0.55)
        }

        let X = dCos(ang) * rad * radK
        let Z = dSin(ang) * rad * radK
        let Xr = X * cam.cs - Z * cam.sn
        let Zr = X * cam.sn + Z * cam.cs
        let dpt = cam.camZ + Zr
        if dpt < 1.5 {
            has = false
            continue
        }
        let iv = cam.focal / dpt
        let px = cam.cx + Xr * iv
        let py = cam.horizon - (yWorld - cam.camY) * iv

        let near = dClamp((cam.camZ + 4.5 - dpt) / 5.0, 0.0, 1.0)

        if has {
            canvas.drawLine(
                x1: prevX, y1: prevY, x2: px, y2: py,
                color: rgba(
                    cr + (255.0 - cr) * h * 0.45,
                    cg + (224.0 - cg) * h * 0.30,
                    cb - cb * h * 0.14,
                    alpha * (0.20 + 0.62 * near) * (1.0 - 0.48 * morph)
                ),
                width: lineW * (0.62 + 0.55 * near) * (1.0 - 0.30 * morph) * unit
            )
        }
        prevX = px
        prevY = py
        has = true
    }
}

// MARK: - 装饰球

private func gtDrawOrbs(
    canvas: DashCanvas,
    cam: GtCam,
    front: Double,
    morph: Double,
    tau: Double,
    yaw: Double,
    count: Int
) {
    let unit = cam.unit
    for i in 0..<count {
        let fi = toDouble(i)
        let h = 0.07 + dAbs(dSin(fi * 3.71)) * 0.82
        if h > front {
            continue
        }
        let sd = dSin(fi * 5.13) * 0.45
        let rr = GT_BASE_R * (1.0 - h) * (1.0 + 0.12 * h) * (0.94 + 0.18 * dAbs(dSin(fi * 7.19)))
        let ang = GT_TURNS_TAU * h + yaw + sd + morph * 1.8 * dSin(fi * 2.03)
        let radK = 1.0 + morph * 0.9
        let X = dCos(ang) * rr * radK
        let Z = dSin(ang) * rr * radK
        let Xr = X * cam.cs - Z * cam.sn
        let Zr = X * cam.sn + Z * cam.cs
        let dpt = cam.camZ + Zr
        if dpt < 1.5 {
            continue
        }
        let iv = cam.focal / dpt
        let px = cam.cx + Xr * iv
        let py = cam.horizon - (GT_BOTTOM + GT_SPAN * h + morph * dSin(fi * 8.31) * 1.6 - cam.camY) * iv
        let tw = 0.5 + 0.5 * dSin(tau * 1.9 + fi * 2.11)

        var gr = 255.0
        var gg = 232.0
        var gb = 190.0
        if dSin(fi * 9.43) < 0.0 {
            gr = 255.0
            gg = 178.0
            gb = 206.0
        }

        canvas.drawRadialGlow(
            cx: px, cy: py,
            radius: (5.0 + 3.0 * tw) * unit,
            innerColor: rgba(gr, gg, gb, 0.26 * tw),
            outerColor: rgba(gr, gg, gb, 0.0)
        )
        canvas.fillCircle(
            cx: px, cy: py,
            radius: (1.6 + 1.0 * tw) * unit,
            color: rgba(gr, gg, gb, 0.72 + 0.24 * tw)
        )
    }
}

// MARK: - 顶星

private func gtDrawTopStar(canvas: DashCanvas, cam: GtCam, front: Double, tau: Double) {
    let starOn = gtSstep(0.74, 1.0, front)
    if starOn <= 0.012 {
        return
    }
    let unit = cam.unit
    let iv = cam.focal / cam.camZ
    let px = cam.cx
    let py = cam.horizon - (GT_TOP + 0.12 - cam.camY) * iv
    let pulse = 0.72 + 0.28 * dSin(tau * 2.6)
    let armL = (11.0 + 5.0 * pulse) * unit
    let armS = (5.0 + 2.6 * pulse) * unit
    let a = 0.58 * starOn * pulse

    canvas.drawRadialGlow(
        cx: px, cy: py, radius: (16.0 + 7.0 * pulse) * unit,
        innerColor: rgba(255.0, 236.0, 190.0, 0.32 * starOn),
        outerColor: rgba(255.0, 236.0, 190.0, 0.0)
    )
    canvas.drawLine(x1: px - armL, y1: py, x2: px + armL, y2: py, color: rgba(255.0, 244.0, 214.0, a), width: 1.3 * unit)
    canvas.drawLine(x1: px, y1: py - armL, x2: px, y2: py + armL, color: rgba(255.0, 244.0, 214.0, a), width: 1.3 * unit)
    canvas.drawLine(x1: px - armS, y1: py - armS, x2: px + armS, y2: py + armS, color: rgba(206.0, 228.0, 255.0, a * 0.68), width: 0.9 * unit)
    canvas.drawLine(x1: px - armS, y1: py + armS, x2: px + armS, y2: py - armS, color: rgba(206.0, 228.0, 255.0, a * 0.68), width: 0.9 * unit)
    canvas.fillCircle(cx: px, cy: py, radius: (2.0 + 1.2 * pulse) * unit, color: rgba(255.0, 255.0, 246.0, 0.92 * starOn))
}

// MARK: - 飘雪

private func gtDrawSnow(canvas: DashCanvas, W: Double, H: Double, tau: Double, count: Int, unit: Double) {
    for i in 0..<count {
        let fi = toDouble(i)
        let seed = dAbs(dSin(fi * 3.97))
        let fy = dRem(seed + tau * (0.09 + seed * 0.20), 1.0)
        let sy = fy * (H + 12.0 * unit) - 6.0 * unit
        let sx = dRem(fi * 47.31 + dSin(tau * 0.7 + fi * 1.11) * 9.0 * unit + W, W)
        canvas.fillCircle(
            cx: sx, cy: sy,
            radius: (0.5 + 1.0 * dAbs(dSin(fi * 6.13))) * unit,
            color: rgba(226.0, 238.0, 255.0, (0.14 + 0.38 * seed) * (1.0 - fy * 0.45))
        )
    }
}

// MARK: - HUD

private func gtDrawHud(
    canvas: DashCanvas,
    s: TelemetrySnapshot,
    W: Double,
    H: Double,
    unit: Double
) {
    let baseY = H - 12.0 * unit

    canvas.drawText(
        text: fmt0(s.speedKmh),
        x: 16.0 * unit, y: baseY,
        size: 21.0 * unit,
        color: rgba(255.0, 248.0, 232.0, 0.94),
        align: .left,
        monoDigits: true
    )
    canvas.drawText(
        text: "km/h",
        x: 52.0 * unit, y: baseY - 1.0 * unit,
        size: 8.0 * unit,
        color: rgba(176.0, 196.0, 240.0, 0.68),
        align: .left
    )
    canvas.drawText(
        text: fmt0(s.batteryPercent) + "%",
        x: W - 16.0 * unit, y: baseY,
        size: 13.0 * unit,
        color: rgba(198.0, 222.0, 255.0, 0.86),
        align: .right,
        monoDigits: true
    )
    canvas.drawText(
        text: s.vehicleGear.label,
        x: W - 16.0 * unit, y: baseY - 17.0 * unit,
        size: 11.0 * unit,
        color: rgba(255.0, 214.0, 150.0, 0.78),
        align: .right
    )
}


// MARK: - 烟花秀：7 段光绘数字

private func gtDigitSeg(
    canvas: DashCanvas,
    digit: Int,
    cx: Double,
    cy: Double,
    sw: Double,
    sh: Double,
    alpha: Double
) {
    let hw = sw * 0.5
    let hh = sh * 0.5
    let lw = dMax(2.6, sw * 0.175)
    let col = rgba(255.0, 246.0, 224.0, alpha)
    let glowCol = rgba(255.0, 226.0, 160.0, alpha * 0.20)

    // 上横 / 中横 / 下横
    if digit != 1 {
        canvas.drawLine(x1: cx - hw, y1: cy - hh, x2: cx + hw, y2: cy - hh, color: col, width: lw)
        canvas.drawLine(x1: cx - hw, y1: cy, x2: cx + hw, y2: cy, color: col, width: lw)
        canvas.drawLine(x1: cx - hw, y1: cy + hh, x2: cx + hw, y2: cy + hh, color: col, width: lw)
    }
    // 上右竖
    canvas.drawLine(x1: cx + hw, y1: cy - hh, x2: cx + hw, y2: cy, color: col, width: lw)
    // 下右竖
    canvas.drawLine(x1: cx + hw, y1: cy, x2: cx + hw, y2: cy + hh, color: col, width: lw)
    if digit == 2 {
        canvas.drawLine(x1: cx - hw, y1: cy, x2: cx - hw, y2: cy + hh, color: col, width: lw)
    }

    canvas.drawRadialGlow(
        cx: cx, cy: cy, radius: sh * 0.95,
        innerColor: glowCol,
        outerColor: rgba(255.0, 226.0, 160.0, 0.0)
    )
}

private func gtDrawCountdown(canvas: DashCanvas, W: Double, H: Double, showT: Double, unit: Double) {
    if showT < 0.30 || showT > 3.05 {
        return
    }
    var digit = 3
    var local = 0.0
    if showT < 1.22 {
        digit = 3
        local = (showT - 0.30) / 0.92
    } else if showT < 2.14 {
        digit = 2
        local = (showT - 1.22) / 0.92
    } else {
        digit = 1
        local = (showT - 2.14) / 0.91
    }
    let a = dClamp(dMin(local * 5.0, (1.0 - local) * 5.0), 0.0, 1.0)
    let pop = 1.0 + 0.16 * (1.0 - dClamp(local * 3.5, 0.0, 1.0))
    // 暗场：把画面整体压暗，突出光绘数字
    canvas.fillRect(
        rect: DashRect(x: 0.0, y: 0.0, width: W, height: H),
        color: rgba(4.0, 7.0, 16.0, 0.52 * a)
    )
    gtDigitSeg(
        canvas: canvas, digit: digit,
        cx: W * 0.5, cy: H * 0.42,
        sw: 48.0 * unit * pop, sh: 62.0 * unit * pop,
        alpha: 1.0 * a
    )
}

// MARK: - 烟花秀：确定性礼花

private func gtDrawFireworks(
    canvas: DashCanvas,
    W: Double,
    H: Double,
    showT: Double,
    unit: Double
) {
    let t0 = 3.34
    if showT < t0 {
        return
    }
    let shotT = showT - t0

    // 左右 8 发小礼花：每 0.5s 一发
    for k in 0..<8 {
        let ft = toDouble(k) * 0.52
        let age = shotT - ft
        if age < 0.0 || age > 1.50 {
            continue
        }
        var dirSign = -1.0
        if k % 2 == 1 {
            dirSign = 1.0
        }
        let ox = W * 0.5 + dirSign * W * (0.20 + 0.05 * dAbs(dSin(toDouble(k) * 1.7)))
        let oy = H * (0.30 + 0.10 * dAbs(dSin(toDouble(k) * 2.3)))
        let fade = dClamp((1.50 - age) / 1.50, 0.0, 1.0)
        let fk = toDouble(k)
        var fr = 255.0
        var fg = 208.0
        var fb = 150.0
        if k == 1 {
            fr = 255.0; fg = 132.0; fb = 128.0
        } else if k == 2 {
            fr = 255.0; fg = 168.0; fb = 210.0
        } else if k >= 3 {
            fr = 158.0; fg = 176.0; fb = 255.0
        }
        let spread = 30.0 + 16.0 * dAbs(dSin(fk * 3.1))
        canvas.drawRadialGlow(
            cx: ox, cy: oy, radius: (18.0 + 26.0 * age) * unit,
            innerColor: rgba(fr, fg, fb, 0.22 * fade),
            outerColor: rgba(fr, fg, fb, 0.0)
        )
        for j in 0..<92 {
            let fj = toDouble(j)
            let a = fj * 0.1570796 + fk * 0.37
            let v = spread * (0.50 + 0.62 * dAbs(dSin(fj * 4.7 + fk)))
            let drag = 1.0 - 0.55 * dClamp(age / 1.50, 0.0, 1.0)
            let px = ox + dCos(a) * v * age * drag * unit
            let py = oy + dSin(a) * v * age * drag * unit + 26.0 * age * age * unit
            if j % 3 == 0 {
                canvas.fillCircle(
                    cx: px, cy: py,
                    radius: (2.2 + 2.6 * fade) * unit,
                    color: rgba(fr, fg, fb, 0.30 * fade * fade)
                )
            }
            canvas.fillCircle(
                cx: px, cy: py,
                radius: (1.25 + 1.5 * fade) * unit,
                color: rgba(fr, fg, fb, 0.95 * fade * fade)
            )
        }
    }

    // 中央主礼花
    let mainAge = showT - 7.90
    if mainAge > 0.0 && mainAge < 1.9 {
        let fade = dClamp((1.9 - mainAge) / 1.9, 0.0, 1.0)
        let ox = W * 0.5
        let oy = H * 0.32
        canvas.drawRadialGlow(
            cx: ox, cy: oy, radius: H * 0.42 * dClamp(mainAge * 1.4, 0.0, 1.0),
            innerColor: rgba(190.0, 214.0, 255.0, 0.16 * fade),
            outerColor: rgba(190.0, 214.0, 255.0, 0.0)
        )
        for j in 0..<140 {
            let fj = toDouble(j)
            let a = fj * 0.0654498 + 0.2
            let v = (44.0 + 26.0 * dAbs(dSin(fj * 2.9))) 
            let drag = 1.0 - 0.62 * dClamp(mainAge / 1.9, 0.0, 1.0)
            let px = ox + dCos(a) * v * mainAge * drag * unit
            let py = oy + dSin(a) * v * mainAge * drag * unit + 30.0 * mainAge * mainAge * unit
            var cr = 255.0
            var cg = 232.0
            var cb = 186.0
            if j % 3 == 0 {
                cr = 176.0; cg = 206.0; cb = 255.0
            } else if j % 3 == 1 {
                cr = 255.0; cg = 186.0; cb = 214.0
            }
            if j % 2 == 0 {
                canvas.fillCircle(
                    cx: px, cy: py,
                    radius: (2.6 + 3.4 * fade) * unit,
                    color: rgba(cr, cg, cb, 0.26 * fade)
                )
            }
            canvas.fillCircle(
                cx: px, cy: py,
                radius: (1.4 + 1.9 * fade) * unit,
                color: rgba(cr, cg, cb, 0.96 * fade)
            )
        }
    }
}

// MARK: - 祝福

private func gtDrawBlessing(canvas: DashCanvas, W: Double, H: Double, showT: Double, unit: Double) {
    let a = dClamp((showT - 8.20) / 1.1, 0.0, 1.0)
    if a <= 0.01 {
        return
    }
    canvas.drawText(
        text: "Merry Christmas",
        x: W * 0.5, y: H * 0.20,
        size: 20.0 * unit, color: rgba(255.0, 246.0, 224.0, 0.95 * a),
        align: .center, kern: 0.08,
        glowColor: rgba(255.0, 206.0, 150.0, 0.55 * a)
    )
    canvas.drawText(
        text: "ALWAYS  BRIGHT",
        x: W * 0.5, y: H * 0.26,
        size: 10.0 * unit, color: rgba(196.0, 220.0, 255.0, 0.82 * a),
        align: .center, kern: 0.40
    )
}

// MARK: - 入口

public func drawGalaxyTreeTheme(
    canvas: DashCanvas,
    powerFX: PowerFXState,
    reactiveFX: ReactiveThemeState,
    s: TelemetrySnapshot
) {
    let ctx = beginReactiveThemeFrame(
        themeKey: "galaxy_tree",
        canvas: canvas,
        state: reactiveFX,
        powerFX: powerFX,
        s: s
    )

    let W = ctx.screen.width
    let H = ctx.screen.height
    let m = ctx.metrics
    let now = ctx.now
    let unit = mPx(m, 1.0)

    if gGt.lastNow < 0.0 {
        gGt.lastNow = now
    }
    let dt = dClamp(now - gGt.lastNow, 0.0, 0.30)
    gGt.lastNow = now
    gGt.t = gGt.t + dt
    let tau = gGt.t

    gGt.intro = gGt.intro + dt / GT_INTRO_SEC
    let front = dClamp(gGt.intro, 0.0, 1.0) * 1.07

    // 烟花秀：P 档静止 1.5s 触发，每次停车只放一次
    let parkNow = ((s.vehicleGear.label == "P") || (s.gear == "P")) && (s.speedKmh < 1.0)
    if parkNow {
        gGt.parkT = gGt.parkT + dt
    } else {
        gGt.parkT = 0.0
        gGt.armed = true
    }
    if gGt.armed && gGt.parkT > 1.5 && gGt.showPhase < 0.5 {
        gGt.showPhase = 1.0
        gGt.showT = 0.0
        gGt.armed = false
    }
    if gGt.showPhase > 0.5 {
        gGt.showT = gGt.showT + dt
        if gGt.showPhase < 1.5 && gGt.showT > 3.30 {
            gGt.showPhase = 2.0
        } else if gGt.showPhase > 1.5 && gGt.showT > 11.80 {
            gGt.showPhase = 0.0
            gGt.showT = 0.0
        }
    }
    let counting = gGt.showPhase > 0.5 && gGt.showPhase < 1.5
    let bursting = gGt.showPhase > 1.5

    var target = 0.0
    if bursting {
        target = 1.0
    } else if s.nitro.active == true {
        target = 1.0
    } else if powerFX.activeMix > 0.25 {
        target = 1.0
    } else if s.speedKmh > 46.0 {
        target = 1.0
    }
    gGt.morph = dLerp(gGt.morph, target, dClamp(dt * 4.2, 0.0, 0.32))
    let morph = gGt.morph

    let spanY = GT_TOP + 1.05 - GT_BOTTOM
    let focal = dMin(0.80 * H / spanY * GT_CAM_Z, W * 1.35)
    let yaw = tau * 0.24
    let cam = GtCam(
        focal: focal,
        cx: W * 0.5,
        horizon: H * 0.80,
        camY: GT_CAM_Y,
        camZ: GT_CAM_Z,
        cs: dCos(yaw),
        sn: dSin(yaw),
        unit: unit
    )

    canvas.save()
    canvas.clipRect(rect: DashRect(x: 0.0, y: 0.0, width: W, height: H))

    gtDrawSky(canvas: canvas, W: W, H: H, unit: unit)
    gtDrawBackgroundStars(canvas: canvas, W: W, H: H, tau: tau, count: 170, unit: unit)
    gtDrawBase(canvas: canvas, cam: cam, front: front, morph: morph, tau: tau)

    if front > 0.16 {
        let halo = dClamp((front - 0.16) * 1.4, 0.0, 1.0)
        canvas.drawRadialGlow(
            cx: W * 0.5, cy: H * 0.46, radius: H * 0.46,
            innerColor: rgba(150.0, 186.0, 255.0, 0.10 * halo),
            outerColor: rgba(150.0, 186.0, 255.0, 0.0)
        )
        canvas.drawRadialGlow(
            cx: W * 0.5, cy: H * 0.70, radius: H * 0.26,
            innerColor: rgba(255.0, 214.0, 160.0, 0.09 * halo),
            outerColor: rgba(255.0, 214.0, 160.0, 0.0)
        )
    }

    gtDrawRibbon(canvas: canvas, cam: cam, layer: 0, count: 860, front: front, morph: morph, tau: tau, yaw: yaw)
    gtDrawRibbon(canvas: canvas, cam: cam, layer: 1, count: 860, front: front, morph: morph, tau: tau, yaw: yaw)
    gtDrawTreeLayer(canvas: canvas, cam: cam, layer: 2, count: 340, front: front, morph: morph, tau: tau, yaw: yaw)
    gtDrawRibbon(canvas: canvas, cam: cam, layer: 3, count: 340, front: front, morph: morph, tau: tau, yaw: yaw)
    if counting == false && bursting == false {
        gtDrawTreeLayer(canvas: canvas, cam: cam, layer: 4, count: 300, front: front, morph: morph, tau: tau, yaw: yaw)
        gtDrawTreeLayer(canvas: canvas, cam: cam, layer: 5, count: 200, front: front, morph: morph, tau: tau, yaw: yaw)
    }

    gtDrawOrbs(canvas: canvas, cam: cam, front: front, morph: morph, tau: tau, yaw: yaw, count: 34)
    gtDrawTopStar(canvas: canvas, cam: cam, front: front, tau: tau)
    gtDrawSnow(canvas: canvas, W: W, H: H, tau: tau, count: 80, unit: unit)
    if counting {
        gtDrawCountdown(canvas: canvas, W: W, H: H, showT: gGt.showT, unit: unit)
    }
    if bursting {
        gtDrawFireworks(canvas: canvas, W: W, H: H, showT: gGt.showT, unit: unit)
        gtDrawBlessing(canvas: canvas, W: W, H: H, showT: gGt.showT, unit: unit)
    }
    gtDrawHud(canvas: canvas, s: s, W: W, H: H, unit: unit)

    if morph > 0.02 {
        canvas.drawRadialGlow(
            cx: W * 0.5, cy: H * 0.52, radius: dMax(W, H) * 0.62,
            innerColor: rgba(40.0, 60.0, 120.0, 0.0),
            outerColor: rgba(2.0, 3.0, 10.0, 0.28 * morph)
        )
    }

    canvas.restore()
}

// MARK: - 氮气接管

public func drawGalaxyTreeNitro(
    canvas: DashCanvas,
    powerFX: PowerFXState,
    reactiveFX: ReactiveThemeState,
    s: TelemetrySnapshot
) {
    let ctx = beginReactiveThemeFrame(
        themeKey: "galaxy_tree",
        canvas: canvas,
        state: reactiveFX,
        powerFX: powerFX,
        s: s
    )
    let W = ctx.screen.width
    let H = ctx.screen.height
    let unit = mPx(ctx.metrics, 1.0)
    let level = dClamp(dMax(powerFX.activeMix, toDouble(s.nitro.level) / 100.0), 0.0, 1.0)

    canvas.drawRadialGlow(
        cx: W * 0.5, cy: H * 0.52, radius: W * 0.55,
        innerColor: rgba(120.0, 170.0, 255.0, 0.08 + 0.10 * level),
        outerColor: rgba(120.0, 170.0, 255.0, 0.0)
    )
    canvas.drawText(
        text: "NITRO",
        x: W * 0.5, y: H - 30.0 * unit,
        size: 10.0 * unit,
        color: rgba(190.0, 226.0, 255.0, 0.50 + 0.35 * level),
        align: .center,
        kern: 0.24
    )
}
