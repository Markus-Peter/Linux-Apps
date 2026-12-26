// PTLA-portal – the window. All it does in C++ is start commands and hand their
// output to the QML window; everything is done by `backend` (Flatpak asks with its own prompt,
// as in Discover; the rest goes into the home folder).
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QLocale>
#include <QTranslator>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQuickWindow>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "icontint.h"

class Runner : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString libexec READ libexec CONSTANT)
public:
    QString libexec() const {
        const QString env = qEnvironmentVariable("PTLA_LIBEXEC");   // for trying from a checkout
        return env.isEmpty() ? QStringLiteral(PTLA_LIBEXEC) : env;
    }
    // Starts argv[0] with the rest as arguments (no shell). Returns an id for the signals.
    Q_INVOKABLE int run(const QStringList &argv) {
        const int id = ++m_next;
        if (argv.isEmpty()) return id;
        auto *p = new QProcess(this);
        p->setProcessChannelMode(QProcess::MergedChannels);
        connect(p, &QProcess::readyReadStandardOutput, this, [this, p, id] {
            const QString chunk = QString::fromUtf8(p->readAllStandardOutput());
            m_buf[id] += chunk;
            emit output(id, chunk);
        });
        connect(p, &QProcess::finished, this, [this, p, id](int code, QProcess::ExitStatus st) {
            const QString rest = QString::fromUtf8(p->readAllStandardOutput());
            if (!rest.isEmpty()) emit output(id, rest);
            emit finished(id, st == QProcess::NormalExit ? code : -1, m_buf.take(id) + rest);
            p->deleteLater();
        });
        connect(p, &QProcess::errorOccurred, this, [this, p, id, argv](QProcess::ProcessError e) {
            if (e != QProcess::FailedToStart) return;
            p->deleteLater();
            // queued: the caller must have stored the id before it hears back
            QMetaObject::invokeMethod(this, [this, id, argv] {
                emit finished(id, -2, argv.first() + QStringLiteral(": could not be started"));
            }, Qt::QueuedConnection);
        });
        p->start(argv.first(), argv.mid(1));
        return id;
    }
signals:
    void output(int id, const QString &text);
    void finished(int id, int code, const QString &text);
private:
    int m_next = 0;
    QHash<int, QString> m_buf;
};

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    // the desktop's language (KDE: System Settings → Region & Language); no file for it → English
    QTranslator translator;
    if (translator.load(QLocale(), QStringLiteral("ptla"), QStringLiteral("_"), QStringLiteral(":/i18n")))
        app.installTranslator(&translator);
    app.setApplicationName(QStringLiteral("ptla"));
    app.setApplicationDisplayName(QStringLiteral("PTLA-portal"));
    app.setDesktopFileName(QStringLiteral("io.github.markuspeter.PTLA"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("io.github.markuspeter.PTLA"), QIcon::fromTheme(QStringLiteral("system-software-install"))));
    // --retint: redraw the tinted app icons in the current colours (the shell calls this after a
    // theme or accent change); no window
    if (app.arguments().contains(QStringLiteral("--retint"))) {
        IconTinter t;
        // --accent/--window/--text #rrggbb: the colours the desktop is about to get (avola-colours
        // builds the icons before it switches KDE's colours, so everything changes at once)
        const QStringList a = app.arguments();
        const auto arg = [&a](const char *k) { const int i = a.indexOf(QLatin1String(k)); return i >= 0 && i + 1 < a.size() ? QColor(a[i + 1]) : QColor(); };
        t.setColours(arg("--accent"), arg("--window"), arg("--text"));
        t.retint(a.contains(QStringLiteral("--if-changed")));   // --if-changed: the login check
        return 0;
    }
    // --first-login (the autostart entry): open by itself only until the welcome was seen once
    const bool firstLogin = app.arguments().contains(QStringLiteral("--first-login"));
    if (firstLogin) {
        QString st = qEnvironmentVariable("XDG_STATE_HOME");
        if (st.isEmpty()) st = QDir::homePath() + QStringLiteral("/.local/state");
        if (QFile::exists(st + QStringLiteral("/avola/ptla-welcome.done"))) return 0;
    }
    // Plasma sets KDE's own style (org.kde.desktop); elsewhere Fusion, which follows the
    // desktop's colour palette. Colours are never set here.
    // One window only: a second start just asks the first one to come to the front.
    const QString sock = QStringLiteral("ptla-") + qEnvironmentVariable("USER");
    {
        QLocalSocket probe;
        probe.connectToServer(sock);
        if (probe.waitForConnected(300)) {
            probe.write("raise\n");
            probe.waitForBytesWritten(300);
            return 0;
        }
    }
    QLocalServer::removeServer(sock);
    QLocalServer server;
    server.setSocketOptions(QLocalServer::UserAccessOption);
    server.listen(sock);

    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(QStringLiteral("Fusion"));

    Runner runner;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("runner"), &runner);
    engine.rootContext()->setContextProperty(QStringLiteral("firstLogin"), firstLogin);
    IconTinter tinter;
    engine.rootContext()->setContextProperty(QStringLiteral("tinter"), &tinter);
    const QString dir = qEnvironmentVariable("PTLA_QML_DIR");         // for trying from a checkout
    engine.load(dir.isEmpty() ? QUrl(QStringLiteral("qrc:/qml/Main.qml"))
                              : QUrl::fromLocalFile(dir + QStringLiteral("/Main.qml")));
    if (engine.rootObjects().isEmpty()) return 1;
    auto *win = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QObject::connect(&server, &QLocalServer::newConnection, &server, [&server, win] {
        while (QLocalSocket *c = server.nextPendingConnection()) {
            c->deleteLater();
            if (win) { win->show(); win->raise(); win->requestActivate(); }
        }
    });
    return app.exec();
}

#include "main.moc"
