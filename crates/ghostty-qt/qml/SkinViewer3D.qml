import QtQuick

Item {
    id: root
    property var theme
    property string skinUrl: ""
    property string capeUrl: ""
    property bool slim: false
    property real rotY: -0.48
    property real rotX: 0.16
    property real walkPhase: 0.0

    width: 190
    height: 210

    readonly property string steveSkinUrl: "qrc:/qt/qml/com/ghostty/launcher/assets/steve.png"

    readonly property string effectiveSkinUrl: {
        var raw = (skinUrl || "").trim()
        if (raw.indexOf("data:image/") === 0 || raw.indexOf("http://") === 0 || raw.indexOf("https://") === 0) {
            return raw
        }
        return ""
    }

    readonly property string effectiveCapeUrl: {
        var raw = (capeUrl || "").trim()
        if (raw.indexOf("http://") === 0) return "https://" + raw.substring(7)
        if (raw.indexOf("https://") === 0 || raw.indexOf("data:image/") === 0) return raw
        return ""
    }

    Image {
        id: skinProbe
        visible: false
        source: root.effectiveSkinUrl
        onStatusChanged: if (status === Image.Ready) viewerCanvas.requestPaint()
    }

    readonly property bool isModern64Skin: skinProbe.status === Image.Ready && skinProbe.implicitHeight >= 64
    readonly property real texScale: (skinProbe.status === Image.Ready && skinProbe.implicitWidth > 64) ? (skinProbe.implicitWidth / 64.0) : 1.0

    Component.onCompleted: {
        viewerCanvas.loadImage(steveSkinUrl)
        if (effectiveSkinUrl.length > 0) viewerCanvas.loadImage(effectiveSkinUrl)
        if (effectiveCapeUrl.length > 0) viewerCanvas.loadImage(effectiveCapeUrl)
    }

    onEffectiveSkinUrlChanged: {
        if (effectiveSkinUrl.length > 0) viewerCanvas.loadImage(effectiveSkinUrl)
        viewerCanvas.requestPaint()
    }
    onEffectiveCapeUrlChanged: {
        if (effectiveCapeUrl.length > 0) viewerCanvas.loadImage(effectiveCapeUrl)
        viewerCanvas.requestPaint()
    }
    onSlimChanged: viewerCanvas.requestPaint()

    Timer {
        interval: 60
        running: root.visible && (!root.theme || root.theme.motionMode !== "reduced")
        repeat: true
        onTriggered: {
            root.walkPhase += 0.085
            if (!dragArea.pressed) {
                root.rotY += 0.012
            }
            viewerCanvas.requestPaint()
        }
    }

    Canvas {
        id: viewerCanvas
        anchors.fill: parent
        smooth: false
        antialiasing: false
        onImageLoaded: requestPaint()

        function rotatePoint(x, y, z, ry, rx) {
            var cosY = Math.cos(ry), sinY = Math.sin(ry)
            var x1 = x * cosY + z * sinY
            var z1 = -x * sinY + z * cosY
            var cosX = Math.cos(rx), sinX = Math.sin(rx)
            var y2 = y * cosX - z1 * sinX
            var z2 = y * sinX + z1 * cosX
            return { x: x1, y: y2, z: z2 }
        }

        function rotatePartPoint(lx, ly, lz, px, py, pz, pitchX, ry, rx) {
            var cP = Math.cos(pitchX), sP = Math.sin(pitchX)
            var ry1 = ly * cP - lz * sP
            var rz1 = ly * sP + lz * cP
            return rotatePoint(px + lx, py + ry1, pz + rz1, ry, rx)
        }

        function addBoxFaces(faces, w, h, d, px, py, pz, pitchX, uvs, texImg, fallbackColors, isOverlay) {
            var hw = w * 0.5, hd = d * 0.5
            var y0 = isOverlay ? -0.25 : 0
            var y1 = h + (isOverlay ? 0.25 : 0)
            var corners = [
                [-hw, y0,  hd], [ hw, y0,  hd], [ hw, y1,  hd], [-hw, y1,  hd], // front 0,1,2,3
                [ hw, y0, -hd], [-hw, y0, -hd], [-hw, y1, -hd], [ hw, y1, -hd]  // back  4,5,6,7
            ]
            var world = []
            for (var i = 0; i < 8; i++) {
                world.push(rotatePartPoint(corners[i][0], corners[i][1], corners[i][2], px, py, pz, pitchX, root.rotY, root.rotX))
            }
            var defs = [
                { idx: [0, 1, 2, 3], uv: uvs.front, shade: 0.96, fc: fallbackColors.front },
                { idx: [4, 5, 6, 7], uv: uvs.back,  shade: 0.72, fc: fallbackColors.back  },
                { idx: [5, 0, 3, 6], uv: uvs.left,  shade: 0.80, fc: fallbackColors.side  },
                { idx: [1, 4, 7, 2], uv: uvs.right, shade: 0.82, fc: fallbackColors.side  },
                { idx: [5, 4, 1, 0], uv: uvs.top,   shade: 1.00, fc: fallbackColors.top   },
                { idx: [3, 2, 7, 6], uv: uvs.bottom,shade: 0.55, fc: fallbackColors.bottom}
            ]
            for (var f = 0; f < defs.length; f++) {
                var df = defs[f]
                var p0 = world[df.idx[0]], p1 = world[df.idx[1]], p2 = world[df.idx[2]], p3 = world[df.idx[3]]
                var crossZ = (p1.x - p0.x) * (p3.y - p0.y) - (p1.y - p0.y) * (p3.x - p0.x)
                if (crossZ <= 0 && !isOverlay) continue
                var avgZ = (p0.z + p1.z + p2.z + p3.z) * 0.25 + (isOverlay ? 0.15 : 0.0)
                faces.push({
                    pts: [p0, p1, p2, p3],
                    z: avgZ,
                    uv: df.uv,
                    tex: texImg,
                    shade: df.shade,
                    fallback: df.fc
                })
            }
        }

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.imageSmoothingEnabled = false
            var cx = width * 0.5
            var cy = height * 0.52
            var scale = Math.min(width, height) / 36.0

            var hasRemoteSkin = root.effectiveSkinUrl.length > 0 && isImageLoaded(root.effectiveSkinUrl)
            var hasDefaultSteve = isImageLoaded(root.steveSkinUrl)
            var hasSkin = hasRemoteSkin || hasDefaultSteve
            var hasCape = root.effectiveCapeUrl.length > 0 && isImageLoaded(root.effectiveCapeUrl)
            var skinImg = hasRemoteSkin ? root.effectiveSkinUrl : (hasDefaultSteve ? root.steveSkinUrl : "")
            var isModern = hasRemoteSkin ? root.isModern64Skin : true
            var capeImg = hasCape ? root.effectiveCapeUrl : ""

            // Soft ambient floor shadow beneath feet for true 3D grounding
            ctx.save()
            var footGrad = ctx.createRadialGradient(cx, cy + 16.5 * scale, 1, cx, cy + 16.5 * scale, 11.5 * scale)
            footGrad.addColorStop(0.0, "rgba(0, 0, 0, 0.42)")
            footGrad.addColorStop(0.6, "rgba(0, 0, 0, 0.14)")
            footGrad.addColorStop(1.0, "rgba(0, 0, 0, 0.0)")
            ctx.fillStyle = footGrad
            ctx.fillRect(cx - 12 * scale, cy + 12 * scale, 24 * scale, 9 * scale)
            ctx.restore()

            var swing = Math.sin(root.walkPhase) * 0.22
            var armW = root.slim ? 3.0 : 4.0
            var armX = 4.0 + armW * 0.5

            var faces = []
            // Head (-4..4, -16..-8, -4..4)
            addBoxFaces(faces, 8, 8, 8, 0, -16, 0, 0, {
                front: [8,8,8,8], back: [24,8,8,8], left: [0,8,8,8], right: [16,8,8,8], top: [8,0,8,8], bottom: [16,0,8,8]
            }, skinImg, { front: "#c89875", back: "#3b2517", side: "#b88767", top: "#3b2517", bottom: "#9c6f52" }, false)

            // Hat overlay (only when remote/custom skin is loaded)
            if (skinImg.length > 0 && isModern) {
                addBoxFaces(faces, 8.6, 8.6, 8.6, 0, -16.3, 0, 0, {
                    front: [40,8,8,8], back: [56,8,8,8], left: [32,8,8,8], right: [48,8,8,8], top: [40,0,8,8], bottom: [48,0,8,8]
                }, skinImg, { front: "transparent", back: "transparent", side: "transparent", top: "transparent", bottom: "transparent" }, true)
            }

            // Body (-4..4, -8..4, -2..2)
            addBoxFaces(faces, 8, 12, 4, 0, -8, 0, 0, {
                front: [20,20,8,12], back: [32,20,8,12], left: [16,20,4,12], right: [28,20,4,12], top: [20,16,8,4], bottom: [28,16,8,4]
            }, skinImg, { front: "#00a4b4", back: "#0092a2", side: "#008898", top: "#00a4b4", bottom: "#3d459e" }, false)

            // Jacket (outer body 64x64)
            if (skinImg.length > 0 && isModern) {
                addBoxFaces(faces, 8.5, 12, 4.5, 0, -8, 0, 0, {
                    front: [20,36,8,12], back: [32,36,8,12], left: [16,36,4,12], right: [28,36,4,12], top: [20,32,8,4], bottom: [28,32,8,4]
                }, skinImg, { front: "transparent", back: "transparent", side: "transparent", top: "transparent", bottom: "transparent" }, true)
            }

            // Right Arm
            addBoxFaces(faces, armW, 12, 4, -armX, -8, 0, swing, {
                front: [44,20,armW,12], back: [44+armW+4,20,armW,12], left: [40,20,4,12], right: [44+armW,20,4,12], top: [44,16,armW,4], bottom: [44+armW,16,armW,4]
            }, skinImg, { front: "#c89875", back: "#b88767", side: "#b88767", top: "#00a4b4", bottom: "#c89875" }, false)

            if (skinImg.length > 0 && isModern) {
                addBoxFaces(faces, armW + 0.5, 12, 4.5, -armX, -8, 0, swing, {
                    front: [44,36,armW,12], back: [44+armW+4,36,armW,12], left: [40,36,4,12], right: [44+armW,36,4,12], top: [44,32,armW,4], bottom: [44+armW,32,armW,4]
                }, skinImg, { front: "transparent", back: "transparent", side: "transparent", top: "transparent", bottom: "transparent" }, true)
            }

            // Left Arm
            addBoxFaces(faces, armW, 12, 4, armX, -8, 0, -swing, {
                front: [36,52,armW,12], back: [36+armW+4,52,armW,12], left: [32,52,4,12], right: [36+armW,52,4,12], top: [36,48,armW,4], bottom: [36+armW,48,armW,4]
            }, skinImg, { front: "#c89875", back: "#b88767", side: "#b88767", top: "#00a4b4", bottom: "#c89875" }, false)

            if (skinImg.length > 0 && isModern) {
                addBoxFaces(faces, armW + 0.5, 12, 4.5, armX, -8, 0, -swing, {
                    front: [52,52,armW,12], back: [52+armW+4,52,armW,12], left: [48,52,4,12], right: [52+armW,52,armW,12], top: [52,48,armW,4], bottom: [52+armW,48,armW,4]
                }, skinImg, { front: "transparent", back: "transparent", side: "transparent", top: "transparent", bottom: "transparent" }, true)
            }

            // Right Leg
            addBoxFaces(faces, 4, 12, 4, -2, 4, 0, -swing * 0.85, {
                front: [4,20,4,12], back: [12,20,4,12], left: [0,20,4,12], right: [8,20,4,12], top: [4,16,4,4], bottom: [8,16,4,4]
            }, skinImg, { front: "#3d459e", back: "#333a8a", side: "#333a8a", top: "#3d459e", bottom: "#444448" }, false)

            if (skinImg.length > 0 && isModern) {
                addBoxFaces(faces, 4.5, 12, 4.5, -2, 4, 0, -swing * 0.85, {
                    front: [4,36,4,12], back: [12,36,4,12], left: [0,36,4,12], right: [8,36,4,12], top: [4,32,4,4], bottom: [8,32,4,4]
                }, skinImg, { front: "transparent", back: "transparent", side: "transparent", top: "transparent", bottom: "transparent" }, true)
            }

            // Left Leg
            addBoxFaces(faces, 4, 12, 4, 2, 4, 0, swing * 0.85, {
                front: [20,52,4,12], back: [28,52,4,12], left: [16,52,4,12], right: [24,52,4,12], top: [20,48,4,4], bottom: [24,48,4,4]
            }, skinImg, { front: "#3d459e", back: "#333a8a", side: "#333a8a", top: "#3d459e", bottom: "#444448" }, false)

            if (skinImg.length > 0 && isModern) {
                addBoxFaces(faces, 4.5, 12, 4.5, 2, 4, 0, swing * 0.85, {
                    front: [4,52,4,12], back: [12,52,4,12], left: [0,52,4,12], right: [8,52,4,12], top: [4,48,4,4], bottom: [8,48,4,4]
                }, skinImg, { front: "transparent", back: "transparent", side: "transparent", top: "transparent", bottom: "transparent" }, true)
            }

            // Cape (if present)
            if (hasCape) {
                addBoxFaces(faces, 10, 16, 1, 0, -8, -2.8, -0.18 - Math.abs(swing) * 0.25, {
                    front: [12,1,10,16], back: [1,1,10,16], left: [0,1,1,16], right: [11,1,1,16], top: [1,0,10,1], bottom: [11,0,10,1]
                }, capeImg, { front: "#7f1d1d", back: "#991b1b", side: "#450a0a", top: "#991b1b", bottom: "#450a0a" }, false)
            }

            faces.sort(function(a, b) { return a.z - b.z })

            for (var i = 0; i < faces.length; i++) {
                var fc = faces[i]
                var q0 = { x: cx + fc.pts[0].x * scale, y: cy + fc.pts[0].y * scale }
                var q1 = { x: cx + fc.pts[1].x * scale, y: cy + fc.pts[1].y * scale }
                var q2 = { x: cx + fc.pts[2].x * scale, y: cy + fc.pts[2].y * scale }
                var q3 = { x: cx + fc.pts[3].x * scale, y: cy + fc.pts[3].y * scale }

                if (fc.tex.length > 0 && fc.uv) {
                    var uvScale = (fc.tex === root.effectiveSkinUrl) ? root.texScale : 1.0
                    var sx = fc.uv[0] * uvScale, sy = fc.uv[1] * uvScale, sw = fc.uv[2] * uvScale, sh = fc.uv[3] * uvScale
                    ctx.save()
                    ctx.imageSmoothingEnabled = false
                    ctx.beginPath()
                    ctx.moveTo(q0.x, q0.y)
                    ctx.lineTo(q1.x, q1.y)
                    ctx.lineTo(q2.x, q2.y)
                    ctx.lineTo(q3.x, q3.y)
                    ctx.closePath()
                    ctx.clip()

                    var dx1 = (q1.x - q0.x) / sw
                    var dy1 = (q1.y - q0.y) / sw
                    var dx2 = (q3.x - q0.x) / sh
                    var dy2 = (q3.y - q0.y) / sh
                    ctx.setTransform(dx1, dy1, dx2, dy2, q0.x, q0.y)
                    ctx.imageSmoothingEnabled = false
                    ctx.drawImage(fc.tex, sx, sy, sw, sh, 0, 0, sw, sh)
                    ctx.restore()

                    if (fc.shade < 0.99) {
                        ctx.save()
                        ctx.beginPath()
                        ctx.moveTo(q0.x, q0.y); ctx.lineTo(q1.x, q1.y); ctx.lineTo(q2.x, q2.y); ctx.lineTo(q3.x, q3.y); ctx.closePath()
                        ctx.fillStyle = Qt.rgba(0, 0, 0, (1.0 - fc.shade) * 0.7)
                        ctx.fill()
                        ctx.restore()
                    }
                } else if (fc.fallback !== "transparent") {
                    ctx.save()
                    ctx.beginPath()
                    ctx.moveTo(q0.x, q0.y); ctx.lineTo(q1.x, q1.y); ctx.lineTo(q2.x, q2.y); ctx.lineTo(q3.x, q3.y); ctx.closePath()
                    var col = Qt.color(fc.fallback)
                    ctx.fillStyle = Qt.rgba(col.r * fc.shade, col.g * fc.shade, col.b * fc.shade, 1.0)
                    ctx.fill()
                    ctx.restore()
                }
            }
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        property real lastX: 0
        property real lastY: 0
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: function(mouse) {
            lastX = mouse.x
            lastY = mouse.y
        }
        onPositionChanged: function(mouse) {
            if (!pressed) return
            var dx = mouse.x - lastX
            var dy = mouse.y - lastY
            lastX = mouse.x
            lastY = mouse.y
            root.rotY += dx * 0.016
            root.rotX = Math.max(-0.55, Math.min(0.55, root.rotX + dy * 0.012))
            viewerCanvas.requestPaint()
        }
    }
}
