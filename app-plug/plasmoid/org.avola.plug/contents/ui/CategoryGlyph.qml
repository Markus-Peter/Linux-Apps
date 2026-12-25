// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// The symbol of a category (Markus 2026-12-23: "AI as letters, office a sheet …"), drawn in one colour:
// ai, web, office, mail, system, games, devices, other.
import QtQuick
import QtQuick.Shapes
import org.kde.plasma.components as PlasmaComponents

Item {
    id: g
    property string glyph: "other"
    property color color: "white"
    readonly property var paths: ({
        web:     "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18ZM3 12h18M12 3c3 3.2 3 14.8 0 18M12 3c-3 3.2-3 14.8 0 18",
        office:  "M6 3h12a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2ZM4 9h16M4 15h16M10 3v18",
        mail:    "M5 5h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2ZM3.5 6l8.5 7 8.5-7",
        system:  "M12 8.5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7ZM12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1",
        games:   "M7 8h10a4 4 0 0 1 4 4l-1 5a2 2 0 0 1-3.5 1L14 16h-4l-2.5 2A2 2 0 0 1 4 17l-1-5a4 4 0 0 1 4-4ZM8 11v3M6.5 12.5h3",
        devices: "M4 15v-3a8 8 0 0 1 16 0v3M4 15h3v6H5a1 1 0 0 1-1-1ZM20 15h-3v6h2a1 1 0 0 0 1-1ZM17 21c0 1-2 1.5-4 1.5",
        other:   "M6 12h.01M12 12h.01M18 12h.01"
    })
    PlasmaComponents.Label {
        visible: g.glyph === "ai"
        anchors.centerIn: parent
        text: "AI"
        color: g.color
        font.pixelSize: g.height * 0.72
        font.weight: Font.Bold
        font.letterSpacing: g.height * 0.04
    }
    Shape {
        visible: g.glyph !== "ai"
        width: 24; height: 24
        anchors.centerIn: parent
        scale: Math.min(g.width, g.height) / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: g.color
            strokeWidth: g.glyph === "other" ? 3.2 : 1.8
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: g.paths[g.glyph] || g.paths.other }
        }
    }
}
