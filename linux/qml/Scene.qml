import QtQuick

Item {
    id: scene
    property int brightness: 60
    property int temperature: 1
    property int contrast: 50
    property bool moving: false
    property int sight: 0
    property int tint: 0
    property bool zoom: false
    clip: true
    Canvas {
        anchors.fill: parent
        scale: scene.zoom ? 1.7 : 1
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let c = getContext("2d"), w = width, h = height;
            let g = c.createLinearGradient(0, 0, 0, h);
            g.addColorStop(0, "#242152");
            g.addColorStop(.32, "#bd798e");
            g.addColorStop(.58, "#ffbf86");
            g.addColorStop(1, "#253674");
            c.fillStyle = g;
            c.fillRect(0, 0, w, h);
            c.fillStyle = "#fff2bc";
            c.beginPath();
            c.arc(.66 * w, .36 * h, h * .092, 0, Math.PI * 2);
            c.fill();
            for (let i = 0; i < 4; i++) {
                c.fillStyle = ["#935473", "#603e69", "#393467", "#151b40"][i];
                c.beginPath();
                c.moveTo(0, h);
                for (let x = 0; x <= w + 2; x += 2) {
                    let t = x / w;
                    let ridge = .57 + i * .09 - Math.abs(t - .6) * .57 + .064 * Math.sin(20 * t + 2 * i) + .025 * Math.cos(53 * t + i) + .01 * Math.sin(188 * t);
                    c.lineTo(x, h * ridge);
                }
                c.lineTo(w, h);
                c.fill();
                if (i === 2) {
                    c.fillStyle = g;
                    c.fillRect(0, h * .62, w, h * .38);
                    for (let k = 0; k < 85; k++) {
                        c.fillStyle = "rgba(255,229,175,0.38)";
                        c.fillRect(w * (.66 + .09 * Math.sin(91 * k)), h * (.63 + k * .004), w * .035, 1);
                    }
                }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: scene.temperature === 0 ? "#3291ff" : "#ff8218"
        opacity: scene.temperature === 1 ? 0 : .3
    }
    Rectangle {
        anchors.fill: parent
        color: "#000"
        opacity: (100 - scene.brightness) * .006
    }
    Rectangle {
        anchors.fill: parent
        color: scene.contrast < 50 ? "#999999" : "#fff"
        opacity: Math.abs(scene.contrast - 50) * .003
    }
    Rectangle {
        visible: scene.moving
        width: 18
        height: 18
        radius: 9
        color: "white"
        y: parent.height * .45
        SequentialAnimation on x  {
            running: scene.moving && scene.visible
            loops: Animation.Infinite
            NumberAnimation {
                from: 0
                to: scene.width - 18
                duration: 1350
            }
            NumberAnimation {
                from: scene.width - 18
                to: 0
                duration: 1350
            }
        }
    }
    Text {
        anchors.centerIn: parent
        color: scene.tint === 1 ? "red" : scene.tint === 2 ? "#42ffb7" : "white"
        text: ["", "＋", "⊕", "⌖", "✛", "◎", "·"][scene.sight] || ""
        font.pixelSize: 32
    }
}
