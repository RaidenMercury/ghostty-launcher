import QtQuick

Canvas {
    id: root
    property var theme
    property int burstSeq: 0
    property string burstKind: "preview"
    property bool paused: false

    readonly property var spritePacks: ({
        "cherry": [
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_0.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_1.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_2.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_3.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_4.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_5.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_6.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/cherry_7.png"
        ],
        "crit": [
            "qrc:/qt/qml/com/ghostty/launcher/particles/critical_hit.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/enchanted_hit.png"
        ],
        "potion": [
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_0.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_1.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_2.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_3.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_4.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_5.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/effect_6.png"
        ],
        "enchant": [
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_a.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_c.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_e.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_g.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_m.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_r.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/sga_x.png"
        ],
        "items": [
            "qrc:/qt/qml/com/ghostty/launcher/particles/heart.png",
            "qrc:/qt/qml/com/ghostty/launcher/particles/note.png"
        ]
    })

    property var particles: []
    property real waveProgress: -1.0
    property int waveRemaining: 0

    onBurstSeqChanged: {
        if (burstSeq > 0 && root.theme && root.theme.particlesEnabled) {
            if (burstKind === "launch" && !root.theme.launchBurstEnabled) return
            triggerWave(burstKind)
        }
    }

    function currentPool() {
        var pack = root.theme ? root.theme.particlePack : "cherry"
        if (pack === "all") {
            return spritePacks.cherry.concat(spritePacks.crit, spritePacks.potion, spritePacks.enchant, spritePacks.items)
        }
        return spritePacks[pack] ? spritePacks[pack] : spritePacks.cherry
    }

    function targetIdleCount() {
        if (!root.theme || !root.theme.particlesEnabled || !root.theme.particlesIdleEnabled) return 0
        if (root.theme.motionMode === "reduced") return 0
        var d = root.theme.particleDensity
        return d === "subtle" ? 14 : (d === "vivid" ? 42 : 26)
    }

    function makeParticle(isBurst) {
        var pool = currentPool()
        var sp = pool[Math.floor(Math.random() * pool.length)]
        loadImage(sp)
        var w = Math.max(400, root.width)
        var h = Math.max(300, root.height)
        return {
            sprite: sp,
            x: Math.random() * w,
            y: isBurst ? (h + 10 + Math.random() * 50) : (Math.random() * h),
            vx: (Math.random() - 0.5) * (isBurst ? 55 : 22),
            vy: isBurst ? -(150 + Math.random() * 190) : -(22 + Math.random() * 38),
            size: isBurst ? (14 + Math.floor(Math.random() * 12)) : (11 + Math.floor(Math.random() * 9)),
            rot: (Math.random() - 0.5) * 0.5,
            vrot: (Math.random() - 0.5) * 1.1,
            swayPhase: Math.random() * Math.PI * 2,
            swayAmp: 12 + Math.random() * 20,
            alpha: isBurst ? 0.92 : (0.38 + Math.random() * 0.42),
            burst: isBurst
        }
    }

    function triggerWave(kind) {
        waveProgress = 0.0
        var d = root.theme ? root.theme.particleDensity : "normal"
        var mult = kind === "launch" ? 1.35 : 1.0
        var base = d === "subtle" ? 28 : (d === "vivid" ? 68 : 44)
        waveRemaining = Math.round(base * mult)
    }

    Component.onCompleted: {
        var all = spritePacks.cherry.concat(spritePacks.crit, spritePacks.potion, spritePacks.enchant, spritePacks.items)
        for (var i = 0; i < all.length; i++) {
            loadImage(all[i])
        }
    }

    Timer {
        interval: 33
        running: root.visible && !root.paused && root.theme && root.theme.particlesEnabled && root.theme.motionMode !== "reduced"
        repeat: true
        onTriggered: {
            var dt = 0.033
            var idleTarget = root.targetIdleCount()
            var list = root.particles
            var idleCount = 0
            for (var i = 0; i < list.length; i++) {
                if (!list[i].burst) idleCount++
            }
            while (idleCount < idleTarget && list.length < 130) {
                list.push(root.makeParticle(false))
                idleCount++
            }
            if (root.waveRemaining > 0) {
                var spawnNow = Math.min(root.waveRemaining, 4)
                for (var s = 0; s < spawnNow; s++) {
                    list.push(root.makeParticle(true))
                }
                root.waveRemaining -= spawnNow
            }
            if (root.waveProgress >= 0.0) {
                root.waveProgress += dt / 1.45
                if (root.waveProgress > 1.0) root.waveProgress = -1.0
            }

            var h = Math.max(300, root.height)
            var w = Math.max(400, root.width)
            for (var j = list.length - 1; j >= 0; j--) {
                var p = list[j]
                p.swayPhase += dt * 2.1
                p.x += (p.vx + Math.sin(p.swayPhase) * p.swayAmp) * dt
                p.y += p.vy * dt
                p.rot += p.vrot * dt
                if (p.y < -36) {
                    if (p.burst || idleCount > idleTarget) {
                        if (!p.burst) idleCount--
                        list.splice(j, 1)
                    } else {
                        var pool = root.currentPool()
                        p.sprite = pool[Math.floor(Math.random() * pool.length)]
                        p.x = Math.random() * w
                        p.y = h + 12 + Math.random() * 24
                    }
                }
            }
            root.requestPaint()
        }
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        if (!root.theme || !root.theme.particlesEnabled) return
        ctx.imageSmoothingEnabled = false

        if (root.waveProgress >= 0.0 && root.waveProgress <= 1.0) {
            var wy = root.height * (1.0 - root.waveProgress)
            var bandH = Math.max(120, root.height * 0.24)
            var wAlpha = Math.sin(root.waveProgress * Math.PI) * 0.20
            var grad = ctx.createLinearGradient(0, wy - bandH * 0.5, 0, wy + bandH * 0.5)
            grad.addColorStop(0, "rgba(0,0,0,0)")
            grad.addColorStop(0.5, root.theme.rgba(root.theme.accent, wAlpha))
            grad.addColorStop(1, "rgba(0,0,0,0)")
            ctx.fillStyle = grad
            ctx.fillRect(0, wy - bandH * 0.5, root.width, bandH)
        }

        var list = root.particles
        for (var i = 0; i < list.length; i++) {
            var p = list[i]
            if (!isImageLoaded(p.sprite)) continue
            ctx.save()
            ctx.globalAlpha = p.alpha
            ctx.translate(Math.round(p.x), Math.round(p.y))
            ctx.rotate(p.rot)
            var half = Math.round(p.size * 0.5)
            ctx.drawImage(p.sprite, -half, -half, p.size, p.size)
            ctx.restore()
        }
    }
}
