# Renders the PLUG window offscreen.  python3 window.py <out.png> <dark|light> <roundness> <en|de> <overview|app>
import sys, os, json
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
if os.environ.get("PREVIEW_GL") is None: os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, Signal, Slot, Property, QUrl, QTimer, QTranslator
from PySide6.QtGui import QGuiApplication, QPalette, QColor, QFont
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle
import fake, i18n_de
out, mode, rnd, lang, page = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
HERE = os.path.dirname(os.path.abspath(__file__))
QML = os.path.abspath(os.path.join(HERE, "../../qml/Main.qml"))
T = {"dark": dict(window="#1E1F24", text="#E9E9EC", hi="#E6C15A", base="#17181C"),
     "light": dict(window="#F4F4F6", text="#17181B", hi="#9C7A16", base="#FFFFFF")}[mode]

class Runner(QObject):
    finished = Signal(int, int, str)
    def __init__(self): super().__init__(); self.n = 0
    @Slot("QVariantList", result=int)
    def run(self, argv):
        self.n += 1; i = self.n
        txt = json.dumps(fake.window_status(lang, rnd)) if "status" in argv else ""
        QTimer.singleShot(10, lambda: self.finished.emit(i, 0, txt))
        return i
    libexec = Property(str, lambda s: "/usr/libexec/app-plug", constant=True)

class Tr(QTranslator):
    def translate(self, ctx, src, dis=None, n=-1):
        t = i18n_de.WIN.get(src)
        return t.replace("%n", str(n)) if t and n >= 0 else t
app = QGuiApplication(sys.argv)
app.setFont(QFont("Noto Sans", 10))
p = QPalette()
for role, c in [(QPalette.Window, T["window"]), (QPalette.WindowText, T["text"]), (QPalette.Base, T["base"]), (QPalette.Text, T["text"]),
                (QPalette.Button, T["window"]), (QPalette.ButtonText, T["text"]), (QPalette.Highlight, T["hi"]),
                (QPalette.HighlightedText, T["base"]), (QPalette.ToolTipBase, T["base"]), (QPalette.ToolTipText, T["text"])]:
    p.setColor(role, QColor(c))
app.setPalette(p)
QQuickStyle.setStyle("Fusion")
if lang == "de":
    tr = Tr(); app.installTranslator(tr)
runner = Runner()
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("runner", runner)
engine.load(QUrl.fromLocalFile(QML))
win = engine.rootObjects()[0]
win.setProperty("width", 1440); win.setProperty("height", 900)
win.setProperty("page", page)
def shoot():
    import shiboken6
    from PySide6.QtQuick import QQuickWindow
    qw = shiboken6.wrapInstance(shiboken6.getCppPointer(win)[0], QQuickWindow)
    qw.grabWindow().save(out)
    app.quit()
QTimer.singleShot(1500, shoot)
app.exec()
