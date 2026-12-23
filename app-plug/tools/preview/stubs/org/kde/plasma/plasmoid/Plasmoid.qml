pragma Singleton
import QtQuick
import PreviewEnv
QtObject {
    property int formFactor: Env.formFactor
    property int location: 0
    property QtObject configuration: QtObject {
        property int buttonRadius: Env.roundness
        property int buttonSize: 70
        property int buttonOpacity: 12
        property bool pin: false
        property string foldedSections: ""
    }
}
