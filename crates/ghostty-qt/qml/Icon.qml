import QtQuick

Canvas {
    id: root
    property string name: "box"
    property color color: "#f3f4f6"
    property real strokeWidth: 2.0
    property bool filled: false
    property real size: 16
    property bool spinning: name === "loader"
    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    onSpinningChanged: if (!spinning) rotation = 0

    RotationAnimation on rotation {
        from: 0
        to: 360
        duration: 850
        loops: Animation.Infinite
        running: root.visible && root.spinning
    }

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onFilledChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var s = Math.min(width, height) / 24.0
        ctx.scale(s, s)
        ctx.strokeStyle = root.color
        ctx.fillStyle = root.color
        ctx.lineWidth = root.strokeWidth
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        var n = root.name
        if (n === "gamepad") {
            // Ergonomic Gamepad2 silhouette matching Lucide Gamepad2
            ctx.beginPath()
            ctx.moveTo(6.5, 6.5)
            ctx.lineTo(17.5, 6.5)
            ctx.bezierCurveTo(20.6, 6.5, 22.0, 9.8, 21.5, 14.2)
            ctx.bezierCurveTo(21.1, 17.3, 19.6, 18.6, 17.8, 17.8)
            ctx.bezierCurveTo(16.6, 17.2, 15.8, 15.6, 14.8, 15.2)
            ctx.lineTo(9.2, 15.2)
            ctx.bezierCurveTo(8.2, 15.6, 7.4, 17.2, 6.2, 17.8)
            ctx.bezierCurveTo(4.4, 18.6, 2.9, 17.3, 2.5, 14.2)
            ctx.bezierCurveTo(2.0, 9.8, 3.4, 6.5, 6.5, 6.5)
            ctx.closePath()
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(6.4, 11.0); ctx.lineTo(9.6, 11.0)
            ctx.moveTo(8.0, 9.4); ctx.lineTo(8.0, 12.6)
            ctx.stroke()
            ctx.fillStyle = root.color
            ctx.beginPath(); ctx.arc(15.2, 12.1, 1.05, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(17.5, 10.2, 1.05, 0, Math.PI * 2); ctx.fill()
        } else if (n === "compass") {
            ctx.beginPath()
            ctx.arc(12, 12, 9.5, 0, Math.PI * 2)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(16.2, 7.8); ctx.lineTo(14.1, 14.1); ctx.lineTo(7.8, 16.2); ctx.lineTo(9.9, 9.9); ctx.closePath()
            ctx.stroke()
        } else if (n === "package" || n === "box") {
            ctx.beginPath()
            ctx.moveTo(12, 2.5); ctx.lineTo(20.5, 7.2); ctx.lineTo(20.5, 16.8); ctx.lineTo(12, 21.5); ctx.lineTo(3.5, 16.8); ctx.lineTo(3.5, 7.2); ctx.closePath()
            ctx.moveTo(3.5, 7.2); ctx.lineTo(12, 12); ctx.lineTo(20.5, 7.2)
            ctx.moveTo(12, 12); ctx.lineTo(12, 21.5)
            ctx.stroke()
        } else if (n === "settings") {
            // Verdadero engranaje de 8 dientes (Lucide Settings) sin líneas radiales tipo timón
            var teeth = 8
            var rOuter = 9.7
            var rInner = 6.9
            ctx.beginPath()
            for (var ti = 0; ti < teeth; ti++) {
                var baseA = (ti * 2 * Math.PI) / teeth - Math.PI / 2
                var step = (2 * Math.PI) / teeth
                var a0 = baseA - step * 0.16
                var a1 = baseA + step * 0.16
                var a2 = baseA + step * 0.34
                var a3 = baseA + step * 0.66
                var x0 = 12 + Math.cos(a0) * rOuter, y0 = 12 + Math.sin(a0) * rOuter
                if (ti === 0) ctx.moveTo(x0, y0); else ctx.lineTo(x0, y0)
                ctx.lineTo(12 + Math.cos(a1) * rOuter, 12 + Math.sin(a1) * rOuter)
                ctx.lineTo(12 + Math.cos(a2) * rInner, 12 + Math.sin(a2) * rInner)
                ctx.lineTo(12 + Math.cos(a3) * rInner, 12 + Math.sin(a3) * rInner)
            }
            ctx.closePath()
            ctx.stroke()
            ctx.beginPath()
            ctx.arc(12, 12, 3.0, 0, Math.PI * 2)
            ctx.stroke()
        } else if (n === "plus") {
            ctx.beginPath()
            ctx.moveTo(12, 5); ctx.lineTo(12, 19)
            ctx.moveTo(5, 12); ctx.lineTo(19, 12)
            ctx.stroke()
        } else if (n === "x" || n === "close") {
            ctx.beginPath()
            ctx.moveTo(18, 6); ctx.lineTo(6, 18)
            ctx.moveTo(6, 6); ctx.lineTo(18, 18)
            ctx.stroke()
        } else if (n === "check") {
            ctx.beginPath()
            ctx.moveTo(20, 6); ctx.lineTo(9, 17); ctx.lineTo(4, 12)
            ctx.stroke()
        } else if (n === "chevron-down" || n === "chevron_down") {
            ctx.beginPath()
            ctx.moveTo(6, 9); ctx.lineTo(12, 15); ctx.lineTo(18, 9)
            ctx.stroke()
        } else if (n === "chevron-right") {
            ctx.beginPath()
            ctx.moveTo(9, 6); ctx.lineTo(15, 12); ctx.lineTo(9, 18)
            ctx.stroke()
        } else if (n === "search") {
            ctx.beginPath()
            ctx.arc(11, 11, 7, 0, Math.PI * 2)
            ctx.moveTo(21, 21); ctx.lineTo(16.2, 16.2)
            ctx.stroke()
        } else if (n === "play") {
            ctx.beginPath()
            ctx.moveTo(6, 4); ctx.lineTo(20, 12); ctx.lineTo(6, 20); ctx.closePath()
            if (root.filled) ctx.fill(); else ctx.stroke()
        } else if (n === "square") {
            ctx.beginPath()
            ctx.roundedRect(5, 5, 14, 14, 2, 2)
            if (root.filled) ctx.fill(); else ctx.stroke()
        } else if (n === "star") {
            ctx.beginPath()
            ctx.moveTo(12, 2.5); ctx.lineTo(14.9, 8.5); ctx.lineTo(21.5, 9.4); ctx.lineTo(16.7, 14.1); ctx.lineTo(17.9, 20.7); ctx.lineTo(12, 17.6); ctx.lineTo(6.1, 20.7); ctx.lineTo(7.3, 14.1); ctx.lineTo(2.5, 9.4); ctx.lineTo(9.1, 8.5); ctx.closePath()
            if (root.filled) ctx.fill(); else ctx.stroke()
        } else if (n === "folder" || n === "folder-open") {
            ctx.beginPath()
            ctx.moveTo(3, 6); ctx.lineTo(9, 6); ctx.lineTo(11, 8.5); ctx.lineTo(21, 8.5); ctx.lineTo(21, 19); ctx.lineTo(3, 19); ctx.closePath()
            ctx.stroke()
        } else if (n === "terminal") {
            ctx.beginPath()
            ctx.roundedRect(3, 4, 18, 16, 2, 2)
            ctx.moveTo(7, 9); ctx.lineTo(11, 12); ctx.lineTo(7, 15)
            ctx.moveTo(12, 15); ctx.lineTo(17, 15)
            ctx.stroke()
        } else if (n === "sliders") {
            ctx.beginPath()
            ctx.moveTo(4, 6); ctx.lineTo(20, 6)
            ctx.moveTo(4, 12); ctx.lineTo(20, 12)
            ctx.moveTo(4, 18); ctx.lineTo(20, 18)
            ctx.stroke()
            ctx.beginPath()
            ctx.arc(9, 6, 2.2, 0, Math.PI * 2)
            ctx.arc(15, 12, 2.2, 0, Math.PI * 2)
            ctx.arc(10, 18, 2.2, 0, Math.PI * 2)
            ctx.fill()
        } else if (n === "trash") {
            ctx.beginPath()
            ctx.moveTo(4, 6); ctx.lineTo(20, 6)
            ctx.moveTo(9, 6); ctx.lineTo(9, 4); ctx.lineTo(15, 4); ctx.lineTo(15, 6)
            ctx.moveTo(6, 6); ctx.lineTo(7, 20); ctx.lineTo(17, 20); ctx.lineTo(18, 6)
            ctx.moveTo(10, 10); ctx.lineTo(10, 16)
            ctx.moveTo(14, 10); ctx.lineTo(14, 16)
            ctx.stroke()
        } else if (n === "upload") {
            ctx.beginPath()
            ctx.moveTo(12, 15); ctx.lineTo(12, 3)
            ctx.moveTo(7, 8); ctx.lineTo(12, 3); ctx.lineTo(17, 8)
            ctx.moveTo(4, 17); ctx.lineTo(4, 20); ctx.lineTo(20, 20); ctx.lineTo(20, 17)
            ctx.stroke()
        } else if (n === "download") {
            ctx.beginPath()
            ctx.moveTo(12, 3); ctx.lineTo(12, 15)
            ctx.moveTo(7, 10); ctx.lineTo(12, 15); ctx.lineTo(17, 10)
            ctx.moveTo(4, 17); ctx.lineTo(4, 20); ctx.lineTo(20, 20); ctx.lineTo(20, 17)
            ctx.stroke()
        } else if (n === "refresh") {
            ctx.beginPath()
            ctx.arc(12, 12, 8, 0.3, Math.PI * 1.75)
            ctx.moveTo(20, 4); ctx.lineTo(20, 9); ctx.lineTo(15, 9)
            ctx.stroke()
        } else if (n === "copy") {
            ctx.beginPath()
            ctx.roundedRect(9, 9, 11, 11, 2, 2)
            ctx.moveTo(5, 15); ctx.lineTo(4, 15); ctx.lineTo(4, 4); ctx.lineTo(15, 4); ctx.lineTo(15, 5)
            ctx.stroke()
        } else if (n === "cpu") {
            ctx.beginPath()
            ctx.roundedRect(6, 6, 12, 12, 2, 2)
            ctx.roundedRect(9, 9, 6, 6, 1, 1)
            ctx.moveTo(9, 2); ctx.lineTo(9, 6); ctx.moveTo(15, 2); ctx.lineTo(15, 6)
            ctx.moveTo(9, 18); ctx.lineTo(9, 22); ctx.moveTo(15, 18); ctx.lineTo(15, 22)
            ctx.moveTo(2, 9); ctx.lineTo(6, 9); ctx.moveTo(2, 15); ctx.lineTo(6, 15)
            ctx.moveTo(18, 9); ctx.lineTo(22, 9); ctx.moveTo(18, 15); ctx.lineTo(22, 15)
            ctx.stroke()
        } else if (n === "hard-drive" || n === "memory") {
            ctx.beginPath()
            ctx.roundedRect(3, 6, 18, 12, 2, 2)
            ctx.moveTo(3, 13); ctx.lineTo(21, 13)
            ctx.moveTo(7, 16); ctx.lineTo(7.1, 16)
            ctx.moveTo(11, 16); ctx.lineTo(11.1, 16)
            ctx.stroke()
        } else if (n === "shield") {
            ctx.beginPath()
            ctx.moveTo(12, 3); ctx.lineTo(19, 6); ctx.lineTo(19, 12); ctx.lineTo(12, 21); ctx.lineTo(5, 12); ctx.lineTo(5, 6); ctx.closePath()
            ctx.stroke()
        } else if (n === "user") {
            ctx.beginPath()
            ctx.arc(12, 8, 4, 0, Math.PI * 2)
            ctx.moveTo(5, 20); ctx.bezierCurveTo(5, 15, 19, 15, 19, 20)
            ctx.stroke()
        } else if (n === "shirt") {
            ctx.beginPath()
            ctx.moveTo(8, 4); ctx.lineTo(16, 4); ctx.lineTo(21, 8); ctx.lineTo(18, 11); ctx.lineTo(16, 9.5); ctx.lineTo(16, 20); ctx.lineTo(8, 20); ctx.lineTo(8, 9.5); ctx.lineTo(6, 11); ctx.lineTo(3, 8); ctx.closePath()
            ctx.stroke()
        } else if (n === "pin") {
            ctx.beginPath()
            ctx.moveTo(9, 4); ctx.lineTo(15, 4); ctx.lineTo(14, 11); ctx.lineTo(17, 14); ctx.lineTo(7, 14); ctx.lineTo(10, 11); ctx.closePath()
            ctx.moveTo(12, 14); ctx.lineTo(12, 21)
            ctx.stroke()
        } else if (n === "grip") {
            ctx.beginPath()
            var ys = [5.5, 12, 18.5]
            for (var r = 0; r < 3; r++) {
                ctx.moveTo(10.8, ys[r])
                ctx.arc(8.8, ys[r], 1.85, 0, Math.PI * 2)
                ctx.moveTo(17.2, ys[r])
                ctx.arc(15.2, ys[r], 1.85, 0, Math.PI * 2)
            }
            ctx.fill()
        } else if (n === "palette") {
            ctx.beginPath()
            ctx.arc(12, 12, 9, 0, Math.PI * 2)
            ctx.stroke()
            ctx.beginPath()
            ctx.arc(8.5, 10, 1.3, 0, Math.PI * 2)
            ctx.arc(12, 7.5, 1.3, 0, Math.PI * 2)
            ctx.arc(15.5, 10, 1.3, 0, Math.PI * 2)
            ctx.fill()
        } else if (n === "activity") {
            ctx.beginPath()
            ctx.moveTo(2, 12); ctx.lineTo(7, 12); ctx.lineTo(10, 4); ctx.lineTo(14, 20); ctx.lineTo(17, 12); ctx.lineTo(22, 12)
            ctx.stroke()
        } else if (n === "external-link") {
            ctx.beginPath()
            ctx.moveTo(14, 4); ctx.lineTo(20, 4); ctx.lineTo(20, 10)
            ctx.moveTo(10, 14); ctx.lineTo(20, 4)
            ctx.moveTo(18, 14); ctx.lineTo(18, 19); ctx.lineTo(5, 19); ctx.lineTo(5, 6); ctx.lineTo(10, 6)
            ctx.stroke()
        } else if (n === "clock") {
            ctx.beginPath()
            ctx.arc(12, 12, 9, 0, Math.PI * 2)
            ctx.moveTo(12, 7); ctx.lineTo(12, 12); ctx.lineTo(15.5, 14)
            ctx.stroke()
        } else if (n === "save") {
            ctx.beginPath()
            ctx.moveTo(19, 21); ctx.lineTo(5, 21); ctx.lineTo(3, 19); ctx.lineTo(3, 5); ctx.lineTo(5, 3); ctx.lineTo(16, 3); ctx.lineTo(21, 8); ctx.lineTo(21, 19); ctx.closePath()
            ctx.moveTo(17, 21); ctx.lineTo(17, 13); ctx.lineTo(7, 13); ctx.lineTo(7, 21)
            ctx.moveTo(7, 3); ctx.lineTo(7, 8); ctx.lineTo(15, 8)
            ctx.stroke()
        } else if (n === "share") {
            ctx.beginPath()
            ctx.arc(18, 5, 2.8, 0, Math.PI * 2)
            ctx.moveTo(8.8, 12)
            ctx.arc(6, 12, 2.8, 0, Math.PI * 2)
            ctx.moveTo(20.8, 19)
            ctx.arc(18, 19, 2.8, 0, Math.PI * 2)
            ctx.moveTo(8.6, 13.5); ctx.lineTo(15.4, 17.5)
            ctx.moveTo(15.4, 6.5); ctx.lineTo(8.6, 10.5)
            ctx.stroke()
        } else if (n === "sparkles") {
            ctx.beginPath()
            ctx.moveTo(12, 3); ctx.lineTo(13.8, 8.2); ctx.lineTo(19, 10); ctx.lineTo(13.8, 11.8); ctx.lineTo(12, 17); ctx.lineTo(10.2, 11.8); ctx.lineTo(5, 10); ctx.lineTo(10.2, 8.2); ctx.closePath()
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(19, 15); ctx.lineTo(19, 21)
            ctx.moveTo(16, 18); ctx.lineTo(22, 18)
            ctx.stroke()
        } else if (n === "layers") {
            ctx.beginPath()
            ctx.moveTo(12, 3); ctx.lineTo(21, 8); ctx.lineTo(12, 13); ctx.lineTo(3, 8); ctx.closePath()
            ctx.moveTo(3, 12.5); ctx.lineTo(12, 17.5); ctx.lineTo(21, 12.5)
            ctx.moveTo(3, 17); ctx.lineTo(12, 22); ctx.lineTo(21, 17)
            ctx.stroke()
        } else if (n === "image") {
            ctx.beginPath()
            ctx.roundedRect(3, 4, 18, 16, 2.5, 2.5)
            ctx.moveTo(3, 16); ctx.lineTo(8.5, 11); ctx.lineTo(13.5, 15.5); ctx.lineTo(16.5, 13); ctx.lineTo(21, 17)
            ctx.stroke()
            ctx.beginPath(); ctx.arc(8.5, 8.5, 1.5, 0, Math.PI * 2); ctx.fill()
        } else if (n === "monitor") {
            ctx.beginPath()
            ctx.roundedRect(3, 4, 18, 12, 2, 2)
            ctx.moveTo(8, 20); ctx.lineTo(16, 20)
            ctx.moveTo(12, 16); ctx.lineTo(12, 20)
            ctx.stroke()
        } else if (n === "loader") {
            ctx.beginPath()
            ctx.arc(12, 12, 8, -0.4, Math.PI * 1.4)
            ctx.stroke()
        } else if (n === "circle_dot") {
            ctx.beginPath()
            ctx.arc(12, 12, 8.5, 0, Math.PI * 2)
            ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 12, 2.6, 0, Math.PI * 2); ctx.fill()
        } else if (n === "alert") {
            ctx.beginPath()
            ctx.moveTo(12, 3); ctx.lineTo(21, 19); ctx.lineTo(3, 19); ctx.closePath()
            ctx.moveTo(12, 9); ctx.lineTo(12, 13.5)
            ctx.moveTo(12, 16.5); ctx.lineTo(12.05, 16.5)
            ctx.stroke()
        } else if (n === "help") {
            ctx.beginPath()
            ctx.arc(12, 12, 9, 0, Math.PI * 2)
            ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 16.5, 0.8, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.moveTo(9.8, 9.2); ctx.bezierCurveTo(9.8, 7.2, 14.5, 7.2, 14.2, 10.2); ctx.lineTo(12, 12); ctx.lineTo(12, 13.5); ctx.stroke()
        } else if (n === "microsoft") {
            ctx.fillStyle = root.color
            ctx.fillRect(3, 3, 8.2, 8.2)
            ctx.fillRect(12.8, 3, 8.2, 8.2)
            ctx.fillRect(3, 12.8, 8.2, 8.2)
            ctx.fillRect(12.8, 12.8, 8.2, 8.2)
        } else if (n === "zap") {
            ctx.beginPath()
            ctx.moveTo(13, 2); ctx.lineTo(4.5, 13.5); ctx.lineTo(12, 13.5); ctx.lineTo(11, 22); ctx.lineTo(19.5, 10.5); ctx.lineTo(12, 10.5); ctx.closePath()
            ctx.stroke()
        } else if (n === "video") {
            ctx.beginPath()
            ctx.roundedRect(2.5, 6.5, 13.5, 11, 2.2, 2.2)
            ctx.moveTo(16, 10); ctx.lineTo(21.5, 7); ctx.lineTo(21.5, 17); ctx.lineTo(16, 14)
            ctx.stroke()
        } else if (n === "more" || n === "more-horizontal") {
            ctx.beginPath(); ctx.arc(5.5, 12, 1.55, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(12, 12, 1.55, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(18.5, 12, 1.55, 0, Math.PI * 2); ctx.fill()
        } else {
            ctx.beginPath()
            ctx.arc(12, 12, 7, 0, Math.PI * 2)
            ctx.stroke()
        }
    }
}
