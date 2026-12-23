pragma Singleton
import QtQuick
QtObject {
    property real gridUnit: 18
    property real smallSpacing: 4
    property real largeSpacing: 8
    property real cornerRadius: 5
    property int shortDuration: 100
    property int longDuration: 200
    property QtObject iconSizes: QtObject { property int small: 16; property int smallMedium: 22; property int medium: 32; property int large: 48 }
}
