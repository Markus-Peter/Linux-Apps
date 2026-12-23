// A row of mutually exclusive buttons (segmented choice), compact: small type, little
// padding, the text may wrap onto a second line instead of making the button wide.
//   Seg { options: [["std1", "Breeze"], ["std2", "Smooth"]]; value: "std1"; onPicked: (v) => … }
// The lit button follows `value`; a click only emits picked() – the owner sets value.
// The buttons follow the desktop's Roundness (PillButton).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

RowLayout {
    id: seg
    property var options: []          // [[value, label], …]
    property string value: ""
    property bool enabledAll: true
    signal picked(string value)

    spacing: 3
    Repeater {
        model: seg.options
        PillButton {
            id: b
            required property var modelData
            Layout.fillWidth: true
            // longer text gets more room (up to ~5 grid units, then it wraps onto a 2nd line)
            Layout.preferredWidth: Math.min(lbl.implicitWidth, Kirigami.Units.gridUnit * 5) + leftPadding + rightPadding
            // one height for every choice row (Markus 2026-12-21: a two-line label made them huge)
            Layout.alignment: Qt.AlignVCenter
            text: modelData[1]
            checked: seg.value === modelData[0]
            enabled: seg.enabledAll
            onClicked: seg.picked(modelData[0])
            topPadding: 3; bottomPadding: 3; leftPadding: 4; rightPadding: 4
            contentItem: PlasmaComponents.Label {
                id: lbl
                text: b.text
                font: Kirigami.Theme.smallFont
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Kirigami.Theme.textColor
            }
        }
    }
}
