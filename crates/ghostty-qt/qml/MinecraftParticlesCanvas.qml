import QtQuick

Item {
    id: root
    property var theme
    property int burstSeq: 0
    property string burstKind: "preview"
    property bool paused: false

    readonly property int maxPoolSize: 88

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
    property int wavePendingCount: 0
    property real waveEmitAccum: 0.0
    property int waveTotalPlanned: 0
    property int waveEmittedSoFar: 0
    property bool poolReady: false

    readonly property bool isSoftwareRhi: GraphicsInfo.api === GraphicsInfo.Software || GraphicsInfo.api === GraphicsInfo.Unknown
    readonly property bool shouldAnimate: root.visible
        && !root.paused
        && root.theme !== null && root.theme !== undefined
        && root.theme.particlesEnabled
        && root.theme.motionMode !== "reduced"
        && (root.theme.particlesIdleEnabled || root.activeBurstCount > 0 || root.wavePendingCount > 0)

    onBurstSeqChanged: {
        if (burstSeq > 0 && root.theme && root.theme.particlesEnabled) {
            if (burstKind === "launch" && !root.theme.launchBurstEnabled) return
            triggerWave(burstKind)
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
        if (!root.theme || !root.theme.particlesEnabled || !root.theme.particlesIdleEnabled) return 0
        if (root.theme.motionMode === "reduced") return 0
        var d = root.theme.particleDensity
        return d === "subtle" ? 12 : (d === "vivid" ? 30 : 20)
    }

    function clearAllParticles() {
        for (var i = 0; i < maxPoolSize; i++) {
            if (simState[i]) simState[i].active = false
            var item = spriteRepeater.itemAt(i)
            if (item) item.visible = false
        }
        activeBurstCount = 0
        wavePendingCount = 0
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

    function spawnSlot(idx, isBurst, randomY, frac) {
        var pool = currentPool()
        var w = Math.max(400, root.width)
        var h = Math.max(300, root.height)
        var st = simState[idx]
        var sizePx = isBurst ? (14 + Math.floor(Math.random() * 10)) : (11 + Math.floor(Math.random() * 7))

        var px = 0
        var py = 0
        var vy = 0
        if (isBurst) {
            // Smooth multi-crest rising wave across bottom edge (no rectangular scan bar!)
            var crest = Math.pow(Math.abs(Math.sin(frac * Math.PI * 1.8)), 0.72) * 44
            px = Math.max(12, Math.min(w - 24, frac * w + (Math.random() - 0.5) * 48))
            py = h + 10 + crest + Math.random() * 28
            vy = -(165 + Math.random() * 155)
        } else {
            px = Math.random() * Math.max(100, w - 24)
            py = randomY ? (Math.random() * h) : (h + 12 + Math.random() * 36)
            vy = -(22 + Math.random() * 32)
        }

        st.active = true
        st.burst = isBurst
        st.x = px
        st.y = py
        st.vx = (Math.random() - 0.5) * (isBurst ? 42 : 16)
        st.vy = vy
        st.rotDeg = (Math.random() - 0.5) * 32
        st.vRotDeg = (Math.random() - 0.5) * (isBurst ? 68 : 34)
        st.phase = isBurst ? (frac * Math.PI * 3 + Math.random() * 0.5) : (Math.random() * Math.PI * 2)
        st.swayAmp = isBurst ? (18 + Math.random() * 22) : (10 + Math.random() * 16)
        st.baseAlpha = isBurst ? 0.88 : (0.36 + Math.random() * 0.34)

        var item = spriteRepeater.itemAt(idx)
        if (item) {
            item.source = pool[Math.floor(Math.random() * pool.length)]
            item.width = sizePx
            item.height = sizePx
            item.x = px
            item.y = py
            item.rotation = st.rotDeg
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

    function triggerWave(kind) {
        if (!poolReady) return
        var d = root.theme ? root.theme.particleDensity : "normal"
        var mult = kind === "launch" ? 1.35 : 1.0
        var base = d === "subtle" ? 28 : (d === "vivid" ? 56 : 42)
        waveTotalPlanned = Math.min(64, Math.round(base * mult))
        wavePendingCount = waveTotalPlanned
        waveEmittedSoFar = 0
        waveEmitAccum = 1.0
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
            spawnSlot(slot, false, true, 0)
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
                spawnSlot(slot, false, false, 0)
            }
        }

        // Emit wave crest smoothly over ~0.35s
        if (wavePendingCount > 0) {
            waveEmitAccum += safeDt * 18.0
            while (wavePendingCount > 0 && waveEmitAccum >= 1.0) {
                waveEmitAccum -= 1.0
                var wSlot = findFreeSlot()
                if (wSlot >= 0) {
                    var frac = (waveEmittedSoFar % Math.max(1, waveTotalPlanned)) / Math.max(1, waveTotalPlanned - 1)
                    spawnSlot(wSlot, true, false, frac)
                }
                waveEmittedSoFar++
                wavePendingCount--
            }
        }

        var burstAlive = 0
        for (var i = 0; i < maxPoolSize; i++) {
            var st = simState[i]
            if (!st.active) continue

            st.phase += safeDt * (st.burst ? 2.6 : 1.7)
            st.x += (st.vx + Math.sin(st.phase) * st.swayAmp) * safeDt
            st.y += st.vy * safeDt
            st.rotDeg += st.vRotDeg * safeDt

            if (st.x < -28) st.x = w + 12
            if (st.x > w + 28) st.x = -12

            var fadeOut = st.y < 84 ? Math.max(0.0, st.y / 84.0) : 1.0
            var item = spriteRepeater.itemAt(i)

            if (st.y < -30) {
                if (st.burst || currentAmbient > ambientTarget) {
                    st.active = false
                    if (st.burst === false) currentAmbient--
                    if (item) item.visible = false
                } else {
                    // Recycle ambient particle at bottom edge
                    spawnSlot(i, false, false, 0)
                }
                continue
            }

            if (st.burst) burstAlive++
            if (item) {
                item.x = st.x
                item.y = st.y
                item.rotation = st.rotDeg
                item.opacity = st.baseAlpha * fadeOut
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
                rotDeg: 0, vRotDeg: 0, phase: 0, swayAmp: 12, baseAlpha: 0.5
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
