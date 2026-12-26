# Renders the PLUG widget offscreen with stand-in Plasma/Kirigami modules.
#   python3 widget.py <out.png> <dark|light> <roundness 0-100> <en|de|fr|…> <vertical|horizontal>
import sys, os, json
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
if os.environ.get("PREVIEW_GL") is None: os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, Property, Signal, Slot, QUrl, QTimer
from PySide6.QtGui import QGuiApplication, QColor
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterSingletonInstance
import fake, gettext

out, mode, rnd, lang, ff = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
HERE = os.path.dirname(os.path.abspath(__file__))
UI = os.path.abspath(os.path.join(HERE, "../../plasmoid/org.avola.plug/contents/ui"))
THEMES = {"dark": ("#E9E9EC", "#E6C15A", "#1E1F24"), "light": ("#17181B", "#9C7A16", "#F4F4F6")}
text, hi, bg = THEMES[mode]

class Env(QObject):
    changed = Signal()
    def __init__(self): super().__init__()
    textColor = Property(QColor, lambda s: QColor(text), notify=changed)
    highlightColor = Property(QColor, lambda s: QColor(hi), notify=changed)
    backgroundColor = Property(QColor, lambda s: QColor(bg), notify=changed)
    roundness = Property(int, lambda s: rnd, notify=changed)
    formFactor = Property(int, lambda s: 3 if ff == "vertical" else 2, notify=changed)
    @Slot(str, result=str)
    def run(self, cmd):
        r = fake.run(cmd, lang)
        for k in os.environ.get("STATE", "").split():
            if r.startswith('{"paused"'): r = json.dumps({**json.loads(r), k: True, **({"spark": [], "categories": [{**c, "apps": []} if "apps" in c else c for c in json.loads(r)["categories"]], "waiting": []} if k == "off" else {})})
            if k == "fresh" and r.startswith('{"paused"'):          # just switched on: only System has something to show
                r = json.dumps({**json.loads(r), "waiting": [], "categories": [{**c, "apps": []} if "apps" in c and c["id"] != "system" else c for c in json.loads(r)["categories"]]})
        return r


app = QGuiApplication(sys.argv)
env = Env()
qmlRegisterSingletonInstance(Env, "PreviewEnv", 1, 0, "Env", env)
engine = QQmlApplicationEngine()
engine.addImportPath(os.path.join(HERE, "stubs"))
# Plasma's i18n functions, with the widget's real translations (contents/locale)
from PySide6.QtCore import QCoreApplication
T = gettext.translation("plasma_applet_org.avola.plug", os.path.join(UI, "../locale"), [lang], fallback=True)
class Tr(QObject):
    @Slot(str, result=str)
    def one(self, s): return T.gettext(s)
    @Slot(str, str, int, result=str)
    def many(self, a, b, n): return T.ngettext(a, b, n)
tr = Tr()
g = engine.globalObject()
g.setProperty("__tr", engine.newQObject(tr))
g.setProperty("i18n", engine.evaluate("(function(s){ var t = __tr.one(s); for (var i = 1; i < arguments.length; i++) t = t.split('%' + i).join(arguments[i]); return t; })"))
g.setProperty("i18np", engine.evaluate("(function(a,b,n){ var t = __tr.many(a, b, n); for (var i = 2; i < arguments.length; i++) t = t.split('%' + (i - 1)).join(arguments[i]); return t; })"))
g.setProperty("i18nc", engine.evaluate("(function(c,s){ return i18n.apply(null, Array.prototype.slice.call(arguments, 1)); })"))

host = f"""
import QtQuick
import QtQuick.Window
Window {{
    id: w
    width: {1240 if ff == 'vertical' else 900}; height: 860
    visible: true
    color: "{'#2A2C33' if mode == 'dark' else '#D9DADF'}"
    property var roots: []
    function make(focus, expanded) {{
        const c = Qt.createComponent("file://{UI}/main.qml");
        if (c.status !== Component.Ready) {{ console.log("ERR", c.errorString()); return null; }}
        const r = c.createObject(w);
        r.focusCat = focus; r.expanded = expanded; r.armed = "{os.environ.get("ARMED","")}";
        roots.push(r);
        return r;
    }}
    Rectangle {{ id: strip; x: 20; y: 20; width: {84 if ff == 'vertical' else 160}; height: {820 if ff == 'vertical' else 40}
                 radius: 14; color: "{bg}"; border.color: Qt.rgba(0.5,0.5,0.5,0.35) }}
    Rectangle {{ id: pop1; x: {124 if ff == 'vertical' else 20}; y: {20 if ff == 'vertical' else 80}; width: 396; height: 760; radius: 14; color: "{bg}"; border.color: Qt.rgba(0.5,0.5,0.5,0.35) }}
    Rectangle {{ id: pop2; x: {540 if ff == 'vertical' else 440}; y: {20 if ff == 'vertical' else 80}; width: 396; height: 760; radius: 14; color: "{bg}"; border.color: Qt.rgba(0.5,0.5,0.5,0.35); visible: {str(ff == 'vertical').lower()} }}
    Rectangle {{ id: pop3; x: 956; y: 20; width: 264; height: 520; radius: 14; color: "{bg}"; border.color: Qt.rgba(0.5,0.5,0.5,0.35); visible: {str(ff == 'vertical').lower()} }}
    Component.onCompleted: {{
        const a = make("{os.environ.get("FOCUS", "")}", true);
        a.compactRepresentation.createObject(strip, {{ "anchors.fill": strip }});
        a.fullRepresentation.createObject(pop1, {{ "anchors.fill": pop1 }});
        if ({str(ff == 'vertical').lower()}) {{
            const b = make("devices", true);
            b.fullRepresentation.createObject(pop2, {{ "anchors.fill": pop2 }});
            const d = make("ai", true);
            d.fullRepresentation.createObject(pop3, {{ "anchors.fill": pop3 }});
        }}
    }}
}}
"""
path = os.path.join(HERE, "_host.qml")
open(path, "w").write(host)

engine.load(QUrl.fromLocalFile(path))

if not engine.rootObjects():
    sys.exit("host did not load")
from PySide6.QtQuick import QQuickWindow
win = engine.rootObjects()[0]
def shoot():
    import shiboken6
    from PySide6.QtQuick import QQuickWindow
    qw = shiboken6.wrapInstance(shiboken6.getCppPointer(win)[0], QQuickWindow)
    qw.grabWindow().save(out)
    app.quit()
QTimer.singleShot(1500, shoot)
app.exec()
