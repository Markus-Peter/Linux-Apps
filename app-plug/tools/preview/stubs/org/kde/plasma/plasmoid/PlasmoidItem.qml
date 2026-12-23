import QtQuick
Item {
    property bool expanded: false
    property bool hideOnWindowDeactivate: true
    property string toolTipMainText
    property string toolTipSubText
    property Component compactRepresentation
    property Component fullRepresentation
    property var preferredRepresentation
    property int switchWidth: 0
    property int switchHeight: 0
}
