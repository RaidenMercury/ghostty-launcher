import QtQuick

Item {
    id: root
    property var theme
    property int burstSeq: 0
    property string burstKind: "preview"
    property bool paused: false
    property string renderRole: "all" // "all" | "ambient" | "burst"

    readonly property bool allowsAmbient: renderRole === "all" || renderRole === "ambient"
    readonly property bool allowsBurst: renderRole === "all" || renderRole === "burst"
    readonly property int maxPoolSize: 96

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

    // Parallel state arrays avoid per-frame JS garbage collection
    property var simState: []
    property int activeBurstCount: 0
    property bool poolReady: false
    property real lastLaunchBoomAt: 0

    readonly property bool isSoftwareRhi: GraphicsInfo.api === GraphicsInfo.Software || GraphicsInfo.api === GraphicsInfo.Unknown
    readonly property bool shouldAnimate: root.visible
        && !root.paused
        && root.theme !== null && root.theme !== undefined
        && root.theme.particlesEnabled
        && !root.theme.isReducedMotion
        && ((root.allowsAmbient && root.theme.particlesIdleEnabled) || (root.allowsBurst && root.activeBurstCount > 0))

    onBurstSeqChanged: {
        if (!root.allowsBurst) return
        if (burstSeq > 0 && root.theme && root.theme.particlesEnabled) {
            if (burstKind === "launch") {
                if (!root.theme.launchBurstEnabled) return
                // Evita duplicar si el botón Hero ya detonó el boom visual al hacer click
                if (Date.now() - root.lastLaunchBoomAt < 2500) return
            }
            triggerBoom(burstKind, -1, -1)
        }
    }

    Connections {
        target: root.theme
        function onParticlePackChanged() { refreshAmbientSprites() }
        function onParticleDensityChanged() { seedInitialAmbient() }
        function onParticlesIdleEnabledChanged() {
            if (root.theme && !root.theme.particlesIdleEnabled) clearAmbientParticles()
            else seedInitialAmbient()
        }
        function onParticlesEnabledChanged() {
            if (root.theme && !root.theme.particlesEnabled) clearAllParticles()
            else seedInitialAmbient()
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
        if (!root.allowsAmbient || !root.theme || !root.theme.particlesEnabled || !root.theme.particlesIdleEnabled) return 0
        if (root.theme.isReducedMotion) return 0
        var d = root.theme.particleDensity
        return d === "subtle" ? 12 : (d === "vivid" ? 30 : 20)
    }

    function clearAllParticles() {
        for (var i = 0; i < maxPoolSize; i++) {
            if (simState[i]) simState[i].active = false
            var item = spriteRepeater.itemAt(i)
            if (item) {
                item.visible = false
                item.scale = 1.0
            }
        }
        activeBurstCount = 0
    }

    function clearAmbientParticles() {
        for (var i = 0; i < maxPoolSize; i++) {
            var st = simState[i]
            if (st && st.active && !st.burst) {
                st.active = false
                var item = spriteRepeater.itemAt(i)
                if (item) item.visible = false
            }
        }
    }

    function refreshAmbientSprites() {
        var pool = currentPool()
        for (var i = 0; i < maxPoolSize; i++) {
            var st = simState[i]
            if (st && st.active && !st.burst) {
                var item = spriteRepeater.itemAt(i)
                if (item) item.source = pool[Math.floor(Math.random() * pool.length)]
            }
        }
    }

    function spawnSlot(idx, isBurst, randomY, originX, originY, angleRad, speed) {
        var pool = currentPool()
        var w = Math.max(400, root.width)
        var h = Math.max(300, root.height)
        var st = simState[idx]
        var sizePx = isBurst ? (14 + Math.floor(Math.random() * 12)) : (11 + Math.floor(Math.random() * 7))

        var px = 0
        var py = 0
        var vx = 0
        var vy = 0
        if (isBurst) {
            var jitterR = 4 + Math.random() * 14
            px = originX + Math.cos(angleRad) * jitterR - sizePx * 0.5
            py = originY + Math.sin(angleRad) * jitterR - sizePx * 0.5
            vx = Math.cos(angleRad) * speed
            vy = Math.sin(angleRad) * speed - 24
        } else {
            px = Math.random() * Math.max(100, w - 24)
            py = randomY ? (Math.random() * h) : (h + 12 + Math.random() * 36)
            vx = (Math.random() - 0.5) * 16
            vy = -(22 + Math.random() * 32)
        }

        st.active = true
        st.burst = isBurst
        st.x = px
        st.y = py
        st.vx = vx
        st.vy = vy
        st.rotDeg = (Math.random() - 0.5) * (isBurst ? 180 : 32)
        st.vRotDeg = (Math.random() - 0.5) * (isBurst ? 210 : 34)
        st.phase = Math.random() * Math.PI * 2
        st.swayAmp = isBurst ? (14 + Math.random() * 20) : (10 + Math.random() * 16)
        st.baseAlpha = isBurst ? 0.94 : (0.18 + Math.random() * 0.20)
        st.life = 0.0
        st.maxLife = isBurst ? (1.05 + Math.random() * 0.72) : 0.0
        st.drag = isBurst ? (1.75 + Math.random() * 0.85) : 0.0

        var item = spriteRepeater.itemAt(idx)
        if (item) {
            item.source = pool[Math.floor(Math.random() * pool.length)]
            item.width = sizePx
            item.height = sizePx
            item.x = px
            item.y = py
            item.rotation = st.rotDeg
            item.scale = isBurst ? 0.45 : 1.0
            item.opacity = st.baseAlpha
            item.visible = true
        }
    }

    function findFreeSlot() {
        for (var i = 0; i < maxPoolSize; i++) {
            if (!simState[i].active) return i
        }
        return -1
    }

    function burst(kind) {
        if (!root.allowsBurst || !root.theme || !root.theme.particlesEnabled) return
        triggerBoom(kind || "mascot", -1, -1)
    }

    function burstAt(kind, originX, originY) {
        if (!root.allowsBurst || !root.theme || !root.theme.particlesEnabled) return
        if (kind === "launch") {
            if (!root.theme.launchBurstEnabled) return
            root.lastLaunchBoomAt = Date.now()
        }
        triggerBoom(kind || "mascot", originX, originY)
    }

    function triggerBoom(kind, originX, originY) {
        if (!root.allowsBurst || !poolReady) return
        var w = Math.max(400, root.width)
        var h = Math.max(300, root.height)
        var ox = (originX !== undefined && originX >= 0) ? originX : (w * 0.5)
        var oy = (originY !== undefined && originY >= 0) ? originY : (h * 0.5)

        var d = root.theme ? root.theme.particleDensity : "normal"
        var mult = kind === "launch" ? 1.25 : 1.0
        var base = d === "subtle" ? 28 : (d === "vivid" ? 56 : 42)
        var count = Math.min(64, Math.max(20, Math.round(base * mult)))
        var maxDist = Math.max(w, h) * 0.72

        for (var i = 0; i < count; i++) {
            var slot = findFreeSlot()
            if (slot < 0) break
            // Explosión radial 360° tipo lumamc.org: distribución uniforme + jitter orgánico + 2 velocidades
            var angle = (i / count) * Math.PI * 2 + (Math.random() - 0.5) * 0.34
            var fastBand = (i % 3 !== 0)
            var speed = fastBand
                ? (maxDist * (0.48 + Math.random() * 0.52))
                : (maxDist * (0.20 + Math.random() * 0.30))
            spawnSlot(slot, true, false, ox, oy, angle, speed)
        }
        activeBurstCount = Math.max(activeBurstCount, count)
    }

    function seedInitialAmbient() {
        if (!poolReady) return
        var target = targetIdleCount()
        var currentAmbient = 0
        for (var i = 0; i < maxPoolSize; i++) {
            if (simState[i].active && !simState[i].burst) currentAmbient++
        }
        while (currentAmbient < target) {
            var slot = findFreeSlot()
            if (slot < 0) break
            spawnSlot(slot, false, true, 0, 0, 0, 0)
            currentAmbient++
        }
    }

    function stepSimulation(dt) {
        if (!poolReady || !root.theme || !root.theme.particlesEnabled) return
        var safeDt = Math.min(0.05, Math.max(0.004, dt))
        var h = Math.max(300, root.height)
        var w = Math.max(400, root.width)

        var ambientTarget = targetIdleCount()
        var currentAmbient = 0
        for (var c = 0; c < maxPoolSize; c++) {
            if (simState[c].active && !simState[c].burst) currentAmbient++
        }

        // Top up ambient slots gently if below target
        if (currentAmbient < ambientTarget) {
            var slot = findFreeSlot()
            if (slot >= 0) {
                spawnSlot(slot, false, false, 0, 0, 0, 0)
            }
        }

        var burstAlive = 0
        for (var i = 0; i < maxPoolSize; i++) {
            var st = simState[i]
            if (!st.active) continue

            var item = spriteRepeater.itemAt(i)
            if (st.burst) {
                st.life += safeDt
                var progress = st.life / Math.max(0.2, st.maxLife)
                if (progress >= 1.0 || st.x < -64 || st.x > w + 64 || st.y < -64 || st.y > h + 64) {
                    st.active = false
                    if (item) {
                        item.visible = false
                        item.scale = 1.0
                    }
                    continue
                }
                var damp = Math.exp(-st.drag * safeDt)
                st.vx *= damp
                st.vy = st.vy * damp + 52 * safeDt // suave caída orgánica tras explotar
                st.phase += safeDt * 3.8
                st.x += (st.vx + Math.sin(st.phase) * st.swayAmp) * safeDt
                st.y += st.vy * safeDt
                st.rotDeg += st.vRotDeg * safeDt * (0.4 + 0.6 * (1.0 - progress))

                var popScale = progress < 0.14 ? (0.45 + (progress / 0.14) * 0.70) : (1.15 - (progress - 0.14) * 0.35)
                var alphaCurve = progress > 0.55 ? Math.max(0.0, 1.0 - (progress - 0.55) / 0.45) : 1.0
                burstAlive++
                if (item) {
                    item.x = st.x
                    item.y = st.y
                    item.rotation = st.rotDeg
                    item.scale = popScale
                    item.opacity = st.baseAlpha * alphaCurve
                }
            } else {
                st.phase += safeDt * 1.7
                st.x += (st.vx + Math.sin(st.phase) * st.swayAmp) * safeDt
                st.y += st.vy * safeDt
                st.rotDeg += st.vRotDeg * safeDt

                if (st.x < -28) st.x = w + 12
                if (st.x > w + 28) st.x = -12

                var fadeOut = st.y < 84 ? Math.max(0.0, st.y / 84.0) : 1.0
                if (st.y < -30) {
                    if (currentAmbient > ambientTarget) {
                        st.active = false
                        currentAmbient--
                        if (item) item.visible = false
                    } else {
                        spawnSlot(i, false, false, 0, 0, 0, 0)
                    }
                    continue
                }
                if (item) {
                    item.x = st.x
                    item.y = st.y
                    item.rotation = st.rotDeg
                    item.scale = 1.0
                    item.opacity = st.baseAlpha * fadeOut
                }
            }
        }
        activeBurstCount = burstAlive
    }

    Component.onCompleted: {
        var init = []
        for (var i = 0; i < maxPoolSize; i++) {
            init.push({
                active: false, burst: false,
                x: 0, y: 0, vx: 0, vy: 0,
                rotDeg: 0, vRotDeg: 0, phase: 0, swayAmp: 12, baseAlpha: 0.5,
                life: 0.0, maxLife: 1.2, drag: 2.0
            })
        }
        simState = init
        poolReady = true
        seedInitialAmbient()
    }

    // Native VSync 60/120Hz GPU SceneGraph animation loop (zero idle CPU when paused)
    FrameAnimation {
        running: root.shouldAnimate && !root.isSoftwareRhi
        onTriggered: root.stepSimulation(frameTime)
    }

    // Software RHI fallback (offscreen headless rendering only)
    Timer {
        interval: 20
        running: root.shouldAnimate && root.isSoftwareRhi
        repeat: true
        onTriggered: root.stepSimulation(0.020)
    }

    Repeater {
        id: spriteRepeater
        model: root.maxPoolSize
        delegate: Image {
            visible: false
            smooth: false
            mipmap: false
            cache: true
            asynchronous: true
            fillMode: Image.PreserveAspectFit
        }
    }
}
