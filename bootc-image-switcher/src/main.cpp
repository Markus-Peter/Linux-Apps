// Bootc Image Switcher – the window. All it does in C++ is start commands and hand their
// output to the QML window; reading is done by `backend`, every change by `helper` through
// pkexec (admin password every time).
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

class Runner : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString libexec READ libexec CONSTANT)
public:
    QString libexec() const {
        const QString env = qEnvironmentVariable("BIS_LIBEXEC");   // for trying from a checkout
        return env.isEmpty() ? QStringLiteral(BIS_LIBEXEC) : env;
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
    if (translator.load(QLocale(), QStringLiteral("slide"), QStringLiteral("_"), QStringLiteral(":/i18n")))
        app.installTranslator(&translator);
    app.setApplicationName(QStringLiteral("bootc-image-switcher"));
    app.setApplicationDisplayName(QStringLiteral("Bootc Image Switcher"));
    app.setDesktopFileName(QStringLiteral("io.github.markuspeter.BootcImageSwitcher"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("io.github.markuspeter.BootcImageSwitcher"), QIcon::fromTheme(QStringLiteral("system-software-update"))));
    // Plasma sets KDE's own style (org.kde.desktop); elsewhere Fusion, which follows the
    // desktop's colour palette. Colours are never set here.
    // One window only: a second start just asks the first one to come to the front.
    const QString sock = QStringLiteral("bootc-image-switcher-") + qEnvironmentVariable("USER");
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
    const QString dir = qEnvironmentVariable("BIS_QML_DIR");         // for trying from a checkout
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
