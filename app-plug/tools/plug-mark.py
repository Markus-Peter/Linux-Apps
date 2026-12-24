#!/usr/bin/env python3
# Writes PLUG's mark as QML (qml/PlugMark.qml and the widget's copy) from plug-mark-paths.json.
# The paths come from the drawing on the design canvas "PLUG logo", already placed in the 54 × 54 ring.
#   python3 tools/plug-mark.py        (run from app-plug/)
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
P = json.load(open(os.path.join(HERE, "plug-mark-paths.json")))

def sp(path, fill='"transparent"', stroke='"transparent"', w=0):
    return f'''        ShapePath {{
            fillColor: {fill}
            strokeColor: {stroke}
            strokeWidth: {w}
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {{ path: "{path}" }}
        }}
'''
E, D = 'm.electric', 'm.detail'
show = lambda cond, col: f'{cond} ? {col} : "transparent"'
body = [
    sp(P['head'], 'm.ink'),
    sp(P['tunerLines'], stroke=show(D, 'm.ink'), w=0.48),
    sp(P['tunerBtns'], show(D, 'm.ink')),
    sp(P['posts'], show(D, 'm.ground')),
    sp(P['nut'], show(D, 'm.accent')),
    sp(P['acBody'], show('!' + E, 'm.accent')),
    sp(P['neck'], show('!' + E, 'm.ink')),
    sp(P['acHole'], show('!' + E, 'm.ground')),
    sp(P['acBridge'], stroke=show(f'!{E} && {D}', 'm.ground'), w=1.23),
    sp(P['body'], show(E, 'm.accent')),
    sp(P['neck'], show(E, 'm.ink')),
    sp(P['pickups'], show(f'{E} && {D}', 'm.ground')),
    sp(P['covers'], show(f'{E} && {D}', 'm.ink')),
    sp(P['bridge'], show(f'{E} && {D}', 'm.ground')),
    sp(P['knobs'], show(f'{E} && {D}', 'm.ground')),
    sp(P['jackPlate'], show(f'{E} && {D}', 'm.ground')),
    sp(P['jackHole'], show(f'{E} && {D}', 'Qt.rgba(m.ink.r, m.ink.g, m.ink.b, 0.35)')),
    sp(P['cablePlugged'], stroke=show('m.mode === "plugged"', 'm.ink'), w='m.small ? 2.8 : 1.76'),
    sp(P['cableRipping'], stroke=show('m.mode === "ripping"', 'm.ink'), w='m.small ? 2.8 : 1.76'),
    sp(P['plugPlugged'], show('m.mode === "plugged"', 'm.ink')),
    sp(P['plugRipping'], show('m.mode === "ripping"', 'm.ink')),
    sp(P['sparks'], stroke=show('m.mode === "ripping"', 'm.ink'), w='m.small ? 1.94 : 1.23'),
]
qml = f'''// PLUG's mark (Markus 2026-12-23): an electric guitar in a ring. Three modes –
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

Item {{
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

    Shape {{
        width: 54; height: 54
        anchors.centerIn: parent
        scale: Math.min(m.width, m.height) / (m.small ? 44 : 54)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {{
            fillColor: m.ring ? Qt.rgba(m.accent.r, m.accent.g, m.accent.b, 0.14) : "transparent"
            strokeColor: m.ring ? m.accent : "transparent"
            strokeWidth: 1.8
            PathAngleArc {{ centerX: 27; centerY: 27; radiusX: 24; radiusY: 24; startAngle: 0; sweepAngle: 360 }}
        }}
{''.join(body)}    }}
}}
'''
for rel in ("../qml/PlugMark.qml", "../plasmoid/org.avola.plug/contents/ui/PlugMark.qml"):
    open(os.path.join(HERE, rel), "w").write(qml)

# the app icon: the same drawing, cable ripping out, in Avola's gold (an icon file cannot follow the desktop's colours)
INK, GOLD, GROUND = "#E9E9EC", "#E6C15A", "#1E1F24"
f = lambda k, c: f'<path d="{P[k]}" fill="{c}"/>'
l = lambda k, c, w: f'<path d="{P[k]}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
svg = "\n".join(['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 54 54" width="128" height="128">',
    f'<circle cx="27" cy="27" r="25" fill="{GROUND}"/><circle cx="27" cy="27" r="25" fill="{GOLD}" fill-opacity=".14" stroke="{GOLD}" stroke-width="1.8"/>',
    f("head", INK), l("tunerLines", INK, .48), f("tunerBtns", INK), f("posts", GROUND), f("nut", GOLD), f("body", GOLD), f("neck", INK),
    f("pickups", GROUND), f("covers", INK), f("bridge", GROUND), f("knobs", GROUND), f("jackPlate", GROUND),
    l("cableRipping", INK, 1.76), f("plugRipping", INK), l("sparks", INK, 1.23), "</svg>\n"])
open(os.path.join(HERE, "../data/io.github.markuspeter.Plug.svg"), "w").write(svg)
print("PlugMark.qml written (2 copies), icon written")
