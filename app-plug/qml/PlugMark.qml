// PLUG's mark (Markus 2026-12-23): an electric guitar in a ring. Three modes –
//   "plugged"   the cable in the jack (online)
//   "ripping"   the cable yanked out, with sparks (the app's own logo, and the moment of pausing)
//   "unplugged" an acoustic guitar (paused: nothing leaves the computer)
// Body: the classic double-cutaway shape, drawn for PLUG; headstock: Markus's own guitar (two curves on top,
// 3+3 tuners); pickups and bridge on one line. small = no ring, no details, thicker lines (bar, dock, rows).
// Colours come from the owner – the widget passes Kirigami.Theme, the window SystemPalette. Never hard-coded.
// The same file lives in Linux-Apps (app-plug/qml) and in the widget (org.avola.plug): keep the copies the same.
// The paths are generated (app-plug/tools/plug-mark.py) from the drawing on the design canvas "PLUG logo".
import QtQuick
import QtQuick.Shapes

Item {
    id: m
    property string mode: "ripping"
    property bool small: false
    property bool ring: !small
    property color accent: "gray"
    property color ink: "white"
    property color ground: "black"
    readonly property bool electric: mode !== "unplugged"
    readonly property bool detail: !small
    implicitWidth: 48
    implicitHeight: 48

    Shape {
        width: 54; height: 54
        anchors.centerIn: parent
        scale: Math.min(m.width, m.height) / (m.small ? 44 : 54)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: m.ring ? Qt.rgba(m.accent.r, m.accent.g, m.accent.b, 0.14) : "transparent"
            strokeColor: m.ring ? m.accent : "transparent"
            strokeWidth: 1.8
            PathAngleArc { centerX: 27; centerY: 27; radiusX: 24; radiusY: 24; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            fillColor: m.ink
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M35.07 16.83C35.09 16.15 35.09 15.50 35.31 14.96L41.40 9.58C41.30 9.82 41.33 10.02 41.46 10.27C41.62 10.53 41.64 10.71 41.63 10.92C41.61 11.13 41.71 11.38 41.84 11.58C41.92 11.68 41.90 11.80 41.83 11.92L38.07 17.28C37.63 17.64 37.12 17.86 36.60 18.11Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: m.detail ? m.ink : "transparent"
            strokeWidth: 0.48
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M40.12 11.80L38.80 10.15M38.79 12.89L37.54 11.34M37.28 14.20L36.13 12.69M40.48 12.84L41.85 13.99M39.53 14.33L40.85 15.44M38.48 15.98L39.90 16.84" }
        }
        ShapePath {
            fillColor: m.detail ? m.ink : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M38.80 9.40L39.54 10.02L38.81 10.90L38.06 10.28ZM37.54 10.59L38.28 11.21L37.54 12.09L36.80 11.47ZM36.13 11.94L36.87 12.56L36.14 13.44L35.39 12.82ZM41.85 13.24L42.59 13.87L41.85 14.74L41.11 14.12ZM40.85 14.69L41.59 15.31L40.86 16.19L40.11 15.57ZM39.90 16.09L40.64 16.71L39.90 17.59L39.16 16.96Z" }
        }
        ShapePath {
            fillColor: m.detail ? m.ground : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M39.83 11.56C39.80 11.60 39.77 11.65 39.76 11.71C39.75 11.76 39.74 11.82 39.76 11.87C39.77 11.93 39.79 11.98 39.82 12.02C39.86 12.07 39.90 12.10 39.95 12.13C40.00 12.15 40.05 12.17 40.11 12.17C40.16 12.17 40.22 12.16 40.27 12.14C40.32 12.11 40.36 12.08 40.40 12.04C40.44 11.99 40.46 11.94 40.48 11.89C40.49 11.84 40.49 11.78 40.48 11.73C40.47 11.67 40.45 11.62 40.41 11.58C40.38 11.53 40.34 11.50 40.29 11.47C40.24 11.45 40.18 11.43 40.13 11.43C40.07 11.43 40.02 11.44 39.97 11.46C39.91 11.49 39.87 11.52 39.83 11.56ZM38.51 12.65C38.47 12.69 38.45 12.74 38.43 12.80C38.42 12.85 38.42 12.91 38.43 12.96C38.44 13.01 38.46 13.07 38.50 13.11C38.53 13.15 38.57 13.19 38.62 13.22C38.67 13.24 38.73 13.25 38.78 13.26C38.84 13.26 38.89 13.25 38.94 13.22C39.00 13.20 39.04 13.17 39.08 13.12C39.11 13.08 39.14 13.03 39.15 12.98C39.16 12.92 39.17 12.87 39.16 12.81C39.14 12.76 39.12 12.71 39.09 12.66C39.05 12.62 39.01 12.58 38.96 12.56C38.91 12.53 38.86 12.52 38.80 12.52C38.75 12.52 38.69 12.53 38.64 12.55C38.59 12.57 38.55 12.61 38.51 12.65ZM37.00 13.96C36.96 14.00 36.93 14.05 36.92 14.11C36.91 14.16 36.91 14.22 36.92 14.27C36.93 14.33 36.95 14.38 36.98 14.42C37.02 14.47 37.06 14.50 37.11 14.53C37.16 14.55 37.21 14.57 37.27 14.57C37.33 14.57 37.38 14.56 37.43 14.54C37.48 14.51 37.53 14.48 37.56 14.44C37.60 14.39 37.62 14.34 37.64 14.29C37.65 14.24 37.65 14.18 37.64 14.13C37.63 14.07 37.61 14.02 37.57 13.98C37.54 13.93 37.50 13.90 37.45 13.87C37.40 13.85 37.34 13.83 37.29 13.83C37.23 13.83 37.18 13.84 37.13 13.86C37.08 13.89 37.03 13.92 37.00 13.96ZM40.19 12.61C40.16 12.65 40.13 12.70 40.12 12.75C40.11 12.81 40.10 12.86 40.12 12.92C40.13 12.97 40.15 13.02 40.18 13.07C40.22 13.11 40.26 13.15 40.31 13.17C40.36 13.20 40.41 13.21 40.47 13.21C40.52 13.21 40.58 13.20 40.63 13.18C40.68 13.16 40.73 13.12 40.76 13.08C40.80 13.04 40.82 12.99 40.84 12.94C40.85 12.88 40.85 12.83 40.84 12.77C40.83 12.72 40.81 12.67 40.77 12.62C40.74 12.58 40.70 12.54 40.65 12.52C40.60 12.49 40.54 12.48 40.49 12.47C40.43 12.47 40.38 12.48 40.33 12.51C40.28 12.53 40.23 12.56 40.19 12.61ZM39.25 14.09C39.21 14.14 39.19 14.19 39.17 14.24C39.16 14.29 39.16 14.35 39.17 14.40C39.18 14.46 39.20 14.51 39.24 14.55C39.27 14.60 39.31 14.64 39.36 14.66C39.41 14.69 39.47 14.70 39.52 14.70C39.58 14.70 39.63 14.69 39.68 14.67C39.73 14.65 39.78 14.61 39.82 14.57C39.85 14.53 39.88 14.48 39.89 14.42C39.90 14.37 39.91 14.31 39.89 14.26C39.88 14.20 39.86 14.15 39.83 14.11C39.79 14.06 39.75 14.03 39.70 14.00C39.65 13.98 39.60 13.96 39.54 13.96C39.49 13.96 39.43 13.97 39.38 13.99C39.33 14.02 39.28 14.05 39.25 14.09ZM38.20 15.74C38.16 15.78 38.14 15.83 38.12 15.89C38.11 15.94 38.11 16.00 38.12 16.05C38.13 16.11 38.15 16.16 38.19 16.20C38.22 16.24 38.26 16.28 38.31 16.31C38.36 16.33 38.42 16.35 38.47 16.35C38.53 16.35 38.58 16.34 38.63 16.31C38.68 16.29 38.73 16.26 38.76 16.22C38.80 16.17 38.82 16.12 38.84 16.07C38.85 16.01 38.85 15.96 38.84 15.90C38.83 15.85 38.81 15.80 38.78 15.75C38.74 15.71 38.70 15.67 38.65 15.65C38.60 15.62 38.55 15.61 38.49 15.61C38.43 15.61 38.38 15.62 38.33 15.64C38.28 15.66 38.23 15.70 38.20 15.74Z" }
        }
        ShapePath {
            fillColor: m.detail ? m.accent : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M34.68 17.29L36.21 18.58L36.05 18.77L34.52 17.49Z" }
        }
        ShapePath {
            fillColor: !m.electric ? m.accent : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M24.46 29.29C23.51 27.80 21.18 26.20 19.55 27.92C18.25 29.25 19.12 30.84 17.54 31.41C15.40 31.34 13.48 32.31 12.98 34.65C12.56 37.57 20.11 43.90 22.91 42.98C25.13 42.08 25.75 40.02 25.31 37.93C25.59 36.27 27.31 36.85 28.39 35.35C29.81 33.44 27.82 31.42 26.19 30.74Z" }
        }
        ShapePath {
            fillColor: !m.electric ? m.ink : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M35.14 16.75L23.78 30.03L25.58 31.54L36.69 18.05Z" }
        }
        ShapePath {
            fillColor: !m.electric ? m.ground : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M19.74 32.57C19.44 32.92 19.24 33.35 19.16 33.81C19.08 34.26 19.12 34.73 19.28 35.17C19.44 35.60 19.71 35.99 20.06 36.29C20.42 36.58 20.85 36.78 21.30 36.86C21.76 36.95 22.23 36.90 22.66 36.75C23.10 36.59 23.49 36.32 23.78 35.96C24.08 35.61 24.28 35.18 24.36 34.72C24.44 34.27 24.40 33.80 24.24 33.36C24.08 32.93 23.81 32.54 23.46 32.24C23.10 31.94 22.68 31.75 22.22 31.66C21.76 31.58 21.29 31.63 20.86 31.78C20.42 31.94 20.04 32.21 19.74 32.57Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: !m.electric && m.detail ? m.ground : "transparent"
            strokeWidth: 1.23
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M16.46 36.48L20.50 39.87" }
        }
        ShapePath {
            fillColor: m.electric ? m.accent : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M24.59 29.06C24.05 28.60 23.91 27.94 24.37 27.22C25.10 26.19 26.00 25.29 26.19 24.57C26.33 23.98 25.70 23.34 25.09 23.43C24.20 23.56 22.76 24.23 21.62 25.19C20.33 26.31 19.34 27.39 18.51 28.90C17.89 30.03 16.43 30.46 15.26 31.67C13.51 33.49 12.70 35.56 13.38 37.38C14.13 39.11 18.32 42.62 20.15 43.06C22.06 43.41 23.99 42.29 25.48 40.25C26.46 38.88 26.47 37.50 27.61 36.54C28.77 35.58 29.82 34.55 30.51 33.20C31.10 32.05 31.12 30.97 30.88 30.27C30.73 29.81 30.27 29.70 29.94 30.03C29.25 30.77 28.05 31.68 27.10 31.50C26.64 31.39 26.32 31.12 26.19 30.82Z" }
        }
        ShapePath {
            fillColor: m.electric ? m.ink : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M35.14 16.75L23.78 30.03L25.58 31.54L36.69 18.05Z" }
        }
        ShapePath {
            fillColor: m.electric && m.detail ? m.ground : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M22.23 30.10L25.78 33.08L25.24 33.72L21.69 30.75ZM20.88 31.71L24.43 34.69L23.89 35.33L20.34 32.36ZM19.52 33.33L23.07 36.31L22.53 36.95L18.99 33.97Z" }
        }
        ShapePath {
            fillColor: m.electric && m.detail ? m.ink : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M22.87 30.81L24.97 32.57L24.60 33.02L22.50 31.25ZM21.52 32.42L23.62 34.18L23.24 34.63L21.14 32.87ZM20.17 34.03L22.27 35.79L21.89 36.25L19.79 34.48Z" }
        }
        ShapePath {
            fillColor: m.electric && m.detail ? m.ground : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M18.42 35.36L21.26 37.75L20.64 38.49L17.79 36.10Z" }
        }
        ShapePath {
            fillColor: m.electric && m.detail ? m.ground : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M22.51 37.20C22.46 37.26 22.42 37.34 22.40 37.41C22.38 37.49 22.38 37.57 22.40 37.65C22.41 37.73 22.44 37.80 22.49 37.86C22.54 37.92 22.60 37.98 22.67 38.01C22.74 38.05 22.82 38.07 22.90 38.07C22.98 38.07 23.06 38.06 23.13 38.02C23.20 37.99 23.27 37.94 23.32 37.88C23.37 37.82 23.41 37.75 23.43 37.67C23.44 37.60 23.45 37.52 23.43 37.44C23.42 37.36 23.38 37.29 23.33 37.22C23.29 37.16 23.22 37.11 23.15 37.07C23.08 37.04 23.01 37.02 22.93 37.02C22.85 37.01 22.77 37.03 22.70 37.06C22.62 37.09 22.56 37.14 22.51 37.20ZM22.37 38.87C22.32 38.94 22.28 39.01 22.26 39.08C22.24 39.16 22.24 39.24 22.26 39.32C22.27 39.40 22.31 39.47 22.35 39.53C22.40 39.60 22.46 39.65 22.53 39.68C22.61 39.72 22.68 39.74 22.76 39.74C22.84 39.74 22.92 39.73 22.99 39.69C23.07 39.66 23.13 39.61 23.18 39.55C23.23 39.49 23.27 39.42 23.29 39.34C23.31 39.27 23.31 39.19 23.29 39.11C23.28 39.03 23.24 38.96 23.20 38.89C23.15 38.83 23.09 38.78 23.02 38.74C22.95 38.71 22.87 38.69 22.79 38.69C22.71 38.68 22.63 38.70 22.56 38.73C22.49 38.76 22.42 38.81 22.37 38.87ZM22.60 40.30C22.55 40.36 22.51 40.44 22.49 40.51C22.47 40.59 22.47 40.67 22.49 40.75C22.50 40.83 22.54 40.90 22.58 40.96C22.63 41.03 22.69 41.08 22.76 41.11C22.84 41.15 22.91 41.17 22.99 41.17C23.07 41.17 23.15 41.16 23.22 41.12C23.29 41.09 23.36 41.04 23.41 40.98C23.46 40.92 23.50 40.85 23.52 40.77C23.54 40.70 23.54 40.62 23.52 40.54C23.51 40.46 23.47 40.39 23.43 40.32C23.38 40.26 23.32 40.21 23.25 40.17C23.18 40.14 23.10 40.12 23.02 40.12C22.94 40.11 22.86 40.13 22.79 40.16C22.72 40.19 22.65 40.24 22.60 40.30Z" }
        }
        ShapePath {
            fillColor: m.electric && m.detail ? m.ground : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M19.92 40.58C20.41 40.00 21.24 40.26 21.85 40.77C22.46 41.29 22.86 42.06 22.38 42.64C21.88 43.22 21.05 42.97 20.44 42.45C19.83 41.94 19.43 41.16 19.92 40.58Z" }
        }
        ShapePath {
            fillColor: m.electric && m.detail ? Qt.rgba(m.ink.r, m.ink.g, m.ink.b, 0.35) : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M20.64 41.19C20.57 41.28 20.52 41.38 20.50 41.50C20.48 41.61 20.49 41.73 20.53 41.84C20.57 41.95 20.63 42.04 20.72 42.12C20.81 42.19 20.92 42.24 21.03 42.26C21.15 42.28 21.26 42.27 21.37 42.23C21.48 42.19 21.58 42.13 21.65 42.04C21.73 41.95 21.78 41.84 21.80 41.73C21.82 41.61 21.81 41.50 21.77 41.39C21.73 41.28 21.66 41.18 21.57 41.11C21.48 41.03 21.38 40.98 21.26 40.96C21.15 40.94 21.03 40.95 20.92 40.99C20.81 41.03 20.72 41.10 20.64 41.19Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: m.mode === "plugged" ? m.ink : "transparent"
            strokeWidth: m.small ? 2.8 : 1.76
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M23.00 48.40C23.55 50.47 25.53 51.67 28.10 51.07C28.53 50.97 28.66 50.96 28.78 50.95C29.14 50.80 29.63 50.63 30.11 50.46" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: m.mode === "ripping" ? m.ink : "transparent"
            strokeWidth: m.small ? 2.8 : 1.76
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M36.70 42.20C39.26 42.98 38.87 45.64 36.55 46.21C34.23 46.79 33.33 43.75 35.23 43.96C37.37 44.14 35.41 48.94 30.11 50.46" }
        }
        ShapePath {
            fillColor: m.mode === "plugged" ? m.ink : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M21.42 40.08L22.24 43.14L20.97 43.48L20.15 40.42ZM22.96 42.59L24.05 46.67C24.12 46.92 24.12 47.19 24.05 47.44C23.98 47.69 23.85 47.92 23.66 48.11C23.48 48.30 23.25 48.43 22.99 48.50C22.74 48.57 22.47 48.57 22.22 48.50C21.96 48.43 21.73 48.30 21.55 48.11C21.36 47.92 21.23 47.69 21.16 47.44L20.07 43.36Z" }
        }
        ShapePath {
            fillColor: m.mode === "ripping" ? m.ink : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M28.51 40.10L31.63 40.65L31.40 41.95L28.28 41.40ZM31.43 39.77L35.59 40.50C35.85 40.55 36.09 40.66 36.29 40.83C36.49 41.00 36.65 41.22 36.74 41.46C36.83 41.71 36.85 41.98 36.80 42.23C36.76 42.49 36.64 42.73 36.48 42.94C36.31 43.14 36.09 43.29 35.84 43.38C35.60 43.47 35.33 43.49 35.07 43.45L30.91 42.71Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: m.mode === "ripping" ? m.ink : "transparent"
            strokeWidth: m.small ? 1.94 : 1.23
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M24.60 41.01L26.68 40.46M23.94 43.44L25.56 44.80M21.66 44.52L21.83 46.50" }
        }
    }
}
