pragma Singleton
import QtQuick
import PreviewEnv
QtObject {
    property color negativeTextColor: "#DA4453"
    property color textColor: Env.textColor
    property color highlightColor: Env.highlightColor
    property color backgroundColor: Env.backgroundColor
    property color highlightedTextColor: Env.backgroundColor
    property color disabledTextColor: Qt.rgba(textColor.r, textColor.g, textColor.b, 0.5)
    property font defaultFont: Qt.font({ family: "Noto Sans", pointSize: 10 })
    property font smallFont: Qt.font({ family: "Noto Sans", pointSize: 8.5 })
}
