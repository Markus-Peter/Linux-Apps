# Renders the PLUG window offscreen.  python3 window.py <out.png> <dark|light> <roundness> <en|de|fr|…> <overview|apps|app:ollama|devices|settings>   (STATE=off|paused, ARMED=app:…|all|cat:…)
import sys, os, json
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
if os.environ.get("PREVIEW_GL") is None: os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, Signal, Slot, Property, QUrl, QLocale, QTimer, QTranslator
from PySide6.QtGui import QGuiApplication, QPalette, QColor, QFont, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle
import fake
out, mode, rnd, lang, page = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
HERE = os.path.dirname(os.path.abspath(__file__))
QML = os.path.abspath(os.path.join(HERE, "../../qml/Main.qml"))
T = {"dark": dict(window="#1E1F24", text="#E9E9EC", hi="#E6C15A", base="#17181C"),
     "light": dict(window="#F4F4F6", text="#17181B", hi="#9C7A16", base="#FFFFFF")}[mode]

class Runner(QObject):
    finished = Signal(int, int, str)
    def __init__(self): super().__init__(); self.n = 0
    @Slot(str, result=bool)
    def hasIcon(self, n): return QIcon.hasThemeIcon(n)
    @Slot("QVariantList", result=int)
    def run(self, argv):
        self.n += 1; i = self.n
        d = fake.window_status(lang, rnd)
        for k in os.environ.get("STATE", "").split(): d[k] = True
        if d.get("off"): d.update(categories=d["categories"][-1:], waiting=[])
        txt = json.dumps(d) if "status" in argv else ""
        QTimer.singleShot(10, lambda: self.finished.emit(i, 0, txt))
        return i
    libexec = Property(str, lambda s: "/usr/libexec/app-plug", constant=True)

app = QGuiApplication(sys.argv)
app.setFont(QFont("Noto Sans", 10))
p = QPalette()
for role, c in [(QPalette.Window, T["window"]), (QPalette.WindowText, T["text"]), (QPalette.Base, T["base"]), (QPalette.Text, T["text"]),
                (QPalette.Button, T["window"]), (QPalette.ButtonText, T["text"]), (QPalette.Highlight, T["hi"]),
                (QPalette.HighlightedText, T["base"]), (QPalette.ToolTipBase, T["base"]), (QPalette.ToolTipText, T["text"])]:
    p.setColor(role, QColor(c))
app.setPalette(p)
QQuickStyle.setStyle("Fusion")
tr = QTranslator()                                               # the window's real translations
if tr.load(os.path.join(HERE, f"../../i18n/plug_{lang}.qm")): app.installTranslator(tr)
QLocale.setDefault(QLocale(lang))
runner = Runner()
from PySide6.QtQuick import QQuickImageProvider
class Icons(QQuickImageProvider):                                # as src/main.cpp
    def __init__(self): super().__init__(QQuickImageProvider.ImageType.Pixmap)
    def requestPixmap(self, i, size, want): return QIcon.fromTheme(i).pixmap(want)
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("runner", runner)
engine.rootContext().setContextProperty("startPage", page)
engine.addImageProvider("theme", Icons())
engine.load(QUrl.fromLocalFile(QML))
win = engine.rootObjects()[0]
win.setProperty("width", int(os.environ.get("W", 1280))); win.setProperty("height", int(os.environ.get("H", 820)))
QTimer.singleShot(900, lambda: win.setProperty("armed", os.environ.get("ARMED", "")))
def shoot():
    import shiboken6
    from PySide6.QtQuick import QQuickWindow
    qw = shiboken6.wrapInstance(shiboken6.getCppPointer(win)[0], QQuickWindow)
    qw.grabWindow().save(out)
    app.quit()
QTimer.singleShot(1500, shoot)
app.exec()
