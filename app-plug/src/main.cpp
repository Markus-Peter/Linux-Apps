// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// PLUG – the window. All it does in C++ is start `app-plug …` and hand the answer to the QML window. It never runs
// as root: the engine (plugd) and polkit decide about every change.
//   window [--page overview|apps|app:ID|devices|settings]      a second start brings the first window to the front
#include <QCommandLineParser>
#include <QGuiApplication>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLocale>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTranslator>

class Runner : public QObject {
    Q_OBJECT
public:
    Q_INVOKABLE bool hasIcon(const QString &name) const { return QIcon::hasThemeIcon(name); }
    // Starts argv[0] with the rest as arguments (no shell). Returns an id for finished().
    Q_INVOKABLE int run(const QStringList &argv) {
        const int id = ++m_next;
        auto *p = new QProcess(this);
        connect(p, &QProcess::finished, this, [this, p, id](int code, QProcess::ExitStatus st) {
            QString text = QString::fromUtf8(p->readAllStandardOutput());
            if (code || text.isEmpty()) text += QString::fromUtf8(p->readAllStandardError());
            emit finished(id, st == QProcess::NormalExit ? code : -1, text);
            p->deleteLater();
        });
        connect(p, &QProcess::errorOccurred, this, [this, p, id, argv](QProcess::ProcessError e) {
            if (e != QProcess::FailedToStart) return;
            p->deleteLater();
            // queued: the caller must have stored the id before it hears back
            QMetaObject::invokeMethod(this, [this, id, argv] {
                emit finished(id, -2, argv.value(0) + QStringLiteral(": could not be started"));
            }, Qt::QueuedConnection);
        });
        p->start(argv.value(0), argv.mid(1));
        return id;
    }
signals:
    void finished(int id, int code, const QString &text);
private:
    int m_next = 0;
};

// image://theme/<name>: the app's icon from the desktop's icon theme (Breeze, a tinted set …), as in the widget
class ThemeIcons : public QQuickImageProvider {
public:
    ThemeIcons() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &want) override {
        const QPixmap p = QIcon::fromTheme(id).pixmap(want.isValid() && !want.isEmpty() ? want : QSize(64, 64));
        if (size) *size = p.size();
        return p;                                                // none: the window shows the file or the first letter
    }
};

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("app-plug"));
    app.setApplicationDisplayName(QStringLiteral("PLUG"));
    app.setDesktopFileName(QStringLiteral("io.github.markuspeter.Plug"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("io.github.markuspeter.Plug"), QIcon::fromTheme(QStringLiteral("network-connect"))));
    // the desktop's language; no file for it → English
    QTranslator translator;
    if (translator.load(QLocale(), QStringLiteral("plug"), QStringLiteral("_"), QStringLiteral(":/i18n")))
        app.installTranslator(&translator);
    QCommandLineParser opt;
    opt.addOption({QStringLiteral("page"), QStringLiteral("overview | apps | app:ID | devices | settings"), QStringLiteral("page")});
    opt.process(app);
    const QString page = opt.value(QStringLiteral("page"));

    const QString sock = QStringLiteral("app-plug-window-") + qEnvironmentVariable("USER");
    {
        QLocalSocket first;
        first.connectToServer(sock);
        if (first.waitForConnected(300)) {
            first.write((page + QLatin1Char('\n')).toUtf8());
            first.waitForBytesWritten(300);
            return 0;
        }
    }
    QLocalServer::removeServer(sock);
    QLocalServer server;
    server.setSocketOptions(QLocalServer::UserAccessOption);
    server.listen(sock);

    // Plasma sets KDE's own style; elsewhere Fusion, which follows the desktop's palette. Colours are never set here.
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(QStringLiteral("Fusion"));
    Runner runner;
    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIcons);
    engine.rootContext()->setContextProperty(QStringLiteral("runner"), &runner);
    engine.rootContext()->setContextProperty(QStringLiteral("startPage"), page.startsWith(QLatin1String("category")) ? QStringLiteral("apps") : page);
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) return 1;
    auto *win = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QObject::connect(&server, &QLocalServer::newConnection, &server, [&server, win] {
        while (QLocalSocket *c = server.nextPendingConnection()) {
            QObject::connect(c, &QLocalSocket::disconnected, c, &QObject::deleteLater);
            auto read = [c, win] {
                if (!c->canReadLine()) return;
                QMetaObject::invokeMethod(win, "openPage", Q_ARG(QVariant, QString::fromUtf8(c->readLine(300)).trimmed()));
            };
            QObject::connect(c, &QLocalSocket::readyRead, win, read);
            read();
            win->show(); win->raise(); win->requestActivate();
        }
    });
    return app.exec();
}

#include "main.moc"
