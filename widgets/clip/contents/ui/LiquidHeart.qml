import QtQuick
import org.kde.kirigami as Kirigami

// Heart toggle that fills with sloshing liquid when switched on, drains when switched off,
// and pops with a ring when it fills up.
Item {
    id: heart
    property bool on: false
    property color fill: "#f38ba8"           // Mocha red
    property color outline: Kirigami.Theme.disabledTextColor
    signal toggled()

    implicitWidth: Kirigami.Units.iconSizes.smallMedium
    implicitHeight: implicitWidth

    property real level: on ? 1 : 0
    Behavior on level { NumberAnimation { duration: 700; easing.type: heart.on ? Easing.OutCubic : Easing.InOutQuad } }
    property real phase: 0
    NumberAnimation on phase {
        from: 0; to: Math.PI * 2; duration: 900; loops: Animation.Infinite
        running: heart.level > 0.01 && heart.level < 0.99
    }
    onLevelChanged: canvas.requestPaint()
    onPhaseChanged: canvas.requestPaint()
    onOutlineChanged: canvas.requestPaint()

    onOnChanged: if (on) pop.restart()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        transformOrigin: Item.Center
        function heartPath(ctx, w, h) {
            ctx.beginPath();
            ctx.moveTo(w * 0.5, h * 0.88);
            ctx.bezierCurveTo(w * 0.12, h * 0.62, w * 0.03, h * 0.40, w * 0.13, h * 0.24);
            ctx.bezierCurveTo(w * 0.25, h * 0.06, w * 0.44, h * 0.10, w * 0.5, h * 0.27);
            ctx.bezierCurveTo(w * 0.56, h * 0.10, w * 0.75, h * 0.06, w * 0.87, h * 0.24);
            ctx.bezierCurveTo(w * 0.97, h * 0.40, w * 0.88, h * 0.62, w * 0.5, h * 0.88);
            ctx.closePath();
        }
        onPaint: {
            const ctx = getContext("2d");
            const w = width, h = height;
            ctx.reset();
            const lv = heart.level;
            if (lv > 0.001) {
                ctx.save();
                heartPath(ctx, w, h);
                ctx.clip();
                // liquid surface: a sine wave whose height calms down when empty or full
                const amp = h * 0.07 * Math.sin(Math.PI * lv);
                const top = h * (0.90 - 0.84 * lv);
                ctx.beginPath();
                ctx.moveTo(0, h);
                for (let x = 0; x <= w; x += 1) {
                    ctx.lineTo(x, top + amp * Math.sin(heart.phase + x / w * Math.PI * 2.2));
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fillStyle = heart.fill;
                ctx.fill();
                ctx.restore();
            }
            heartPath(ctx, w, h);
            ctx.lineWidth = Math.max(1.4, w * 0.075);
            ctx.lineJoin = "round";
            ctx.strokeStyle = lv > 0.5 ? heart.fill : heart.outline;
            ctx.stroke();
        }
    }

    // ring that bursts outward when the heart fills
    Rectangle {
        id: ring
        anchors.centerIn: parent
        width: parent.width; height: width
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: heart.fill
        opacity: 0
        scale: 0.6
    }
    SequentialAnimation {
        id: pop
        PauseAnimation { duration: 380 }
        ParallelAnimation {
            SequentialAnimation {
                NumberAnimation { target: canvas; property: "scale"; to: 1.25; duration: 110; easing.type: Easing.OutQuad }
                NumberAnimation { target: canvas; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutBack }
            }
            NumberAnimation { target: ring; property: "scale"; from: 0.6; to: 1.9; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: ring; property: "opacity"; from: 0.9; to: 0; duration: 420; easing.type: Easing.OutQuad }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        cursorShape: Qt.PointingHandCursor
        onClicked: heart.toggled()
    }
}
