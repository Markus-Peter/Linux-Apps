#include "icontint.h"

#include <QCryptographicHash>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QPainter>
#include <QPalette>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>
#include <cmath>

static QString home(const QString &p) { return QDir::homePath() + p; }
static QString stateFile() {
    QString st = qEnvironmentVariable("XDG_STATE_HOME");
    if (st.isEmpty()) st = home(QStringLiteral("/.local/state"));
    return st + QStringLiteral("/avola/icons.json");
}
static QString iconsDir() {
    QString d = qEnvironmentVariable("XDG_DATA_HOME");
    if (d.isEmpty()) d = home(QStringLiteral("/.local/share"));
    return d + QStringLiteral("/icons");
}
static QString appsDir() {
    QString d = qEnvironmentVariable("XDG_DATA_HOME");
    if (d.isEmpty()) d = home(QStringLiteral("/.local/share"));
    return d + QStringLiteral("/applications");
}
static QString kread(const QString &file, const QString &group, const QString &key) {
    QProcess p;
    p.start(QStringLiteral("kreadconfig6"), {QStringLiteral("--file"), file, QStringLiteral("--group"), group,
                                             QStringLiteral("--key"), key});
    if (!p.waitForFinished(3000)) return {};
    return QString::fromUtf8(p.readAllStandardOutput()).trimmed();
}

QStringList IconTinter::styles() {
    return {QStringLiteral("shaded"), QStringLiteral("flat"), QStringLiteral("inverted"),
            QStringLiteral("two-accents"), QStringLiteral("hue-shift"), QStringLiteral("soft-mono")};
}

IconTinter::IconTinter(QObject *parent) : QObject(parent) {
    // Draw from the theme the user had, never from our own tinted copy
    m_base = baseTheme();
    if (!m_base.isEmpty()) QIcon::setThemeName(m_base);
}

QVariantMap IconTinter::state() {
    QFile f(stateFile());
    QVariantMap m;
    if (f.open(QIODevice::ReadOnly)) m = QJsonDocument::fromJson(f.readAll()).object().toVariantMap();
    if (!m.contains(QStringLiteral("mode"))) m[QStringLiteral("mode")] = QStringLiteral("original");
    if (!m.contains(QStringLiteral("scope"))) m[QStringLiteral("scope")] = QStringLiteral("all");
    return m;
}

QString IconTinter::baseTheme() {
    const QString cur = kread(QStringLiteral("kdeglobals"), QStringLiteral("Icons"), QStringLiteral("Theme"));
    if (!cur.isEmpty() && !cur.startsWith(QStringLiteral("Avola-Tinted"))) return cur;
    const QString saved = state().value(QStringLiteral("base")).toString();
    return saved.isEmpty() ? QStringLiteral("breeze-dark") : saved;
}

QVariantList IconTinter::apps() {
    QStringList dirs{appsDir(), home(QStringLiteral("/.local/share/flatpak/exports/share/applications")),
                     QStringLiteral("/var/lib/flatpak/exports/share/applications")};
    for (const QString &d : qEnvironmentVariable("XDG_DATA_DIRS", QStringLiteral("/usr/local/share:/usr/share")).split(u':'))
        if (!d.isEmpty()) dirs << d + QStringLiteral("/applications");
    const QVariantMap chosen = state().value(QStringLiteral("apps")).toMap();
    QSet<QString> seen;
    QVariantList out;
    for (const QString &dir : dirs) {
        QDirIterator it(dir, {QStringLiteral("*.desktop")}, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString path = it.next();
            const QString id = QFileInfo(path).fileName();
            if (seen.contains(id)) continue;
            seen.insert(id);
            QSettings s(path, QSettings::IniFormat);
            s.beginGroup(QStringLiteral("Desktop Entry"));
            if (s.value(QStringLiteral("Type")).toString() != QStringLiteral("Application")) continue;
            if (s.value(QStringLiteral("NoDisplay")).toString() == QStringLiteral("true") ||
                s.value(QStringLiteral("Hidden")).toString() == QStringLiteral("true")) continue;
            const QString name = s.value(QStringLiteral("Name")).toString();
            QString icon = s.value(QStringLiteral("X-PTLA-OriginalIcon")).toString();
            if (icon.isEmpty()) icon = s.value(QStringLiteral("Icon")).toString();
            if (name.isEmpty() || icon.isEmpty()) continue;
            const bool image = path.startsWith(QStringLiteral("/usr/"));
            const bool flat = path.contains(QStringLiteral("flatpak/exports"));
            const QVariantMap c = chosen.value(id).toMap();
            out << QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("name"), name},
                               {QStringLiteral("icon"), icon},
                               {QStringLiteral("group"), image ? QStringLiteral("Part of Avola")
                                                               : flat ? QStringLiteral("Flatpak") : QStringLiteral("Added by you")},
                               {QStringLiteral("chosen"), c.value(QStringLiteral("on"), true)},
                               {QStringLiteral("style"), c.value(QStringLiteral("style"), QStringLiteral("shaded"))}};
        }
    }
    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("name")).toString().toLower() <
               b.toMap().value(QStringLiteral("name")).toString().toLower();
    });
    return out;
}

QImage IconTinter::render(const QString &icon, int size) {
    QIcon ic = icon.startsWith(u'/') ? QIcon(icon) : QIcon::fromTheme(icon);
    if (ic.isNull()) return {};
    QImage img = ic.pixmap(QSize(size, size)).toImage().convertToFormat(QImage::Format_ARGB32);
    if (img.width() != size) img = img.scaled(size, size, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    return img;
}

// with colours given (setColours), avola-partner works out the partner colours for them too
static QStringList g_partnerArgs{QStringLiteral("json")};

void IconTinter::setColours(const QColor &accent, const QColor &window, const QColor &text) {
    if (!accent.isValid() || !window.isValid() || !text.isValid()) return;
    m_accent = accent; m_window = window; m_text = text;
    g_partnerArgs = {QStringLiteral("json"), QStringLiteral("--accent"), accent.name(), QStringLiteral("--mode"),
                     window.lightnessF() < 0.5 ? QStringLiteral("dark") : QStringLiteral("light")};
}

void IconTinter::colours(QColor &acc, QColor &dark, QColor &light, QColor &acc2) {
    const QPalette p = QGuiApplication::palette();
    acc = m_accent.isValid() ? m_accent : p.color(QPalette::Highlight);
    const QColor w = m_window.isValid() ? m_window : p.color(QPalette::Window),
                 t = m_text.isValid() ? m_text : p.color(QPalette::WindowText);
    const bool darkMode = w.lightnessF() < 0.5;
    dark = darkMode ? w : t;
    light = darkMode ? t : w;
    // the second accent: Avola's partner colour (Colours in the bar), else the opposite hue
    acc2 = QColor::fromHslF(std::fmod(acc.hslHueF() + 0.5 + 1.0, 1.0), std::clamp(acc.hslSaturationF(), 0.5f, 0.72f), 0.6f);
    QProcess pr;
    pr.start(QStringLiteral("avola-partner"), g_partnerArgs);
    if (pr.waitForFinished(3000)) {
        const QJsonObject j = QJsonDocument::fromJson(pr.readAllStandardOutput()).object();
        const auto parts = j.value(QStringLiteral("partners")).toArray();
        if (!parts.isEmpty()) acc2 = QColor(parts.first().toObject().value(QStringLiteral("colour")).toString());
    }
}

// --- the six styles (port of tools/icon-tint.py) -----------------------------------------------
static QColor mix(const QColor &a, const QColor &b, double t) {
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t,
                            a.blueF() + (b.blueF() - a.blueF()) * t);
}
static QColor grad(double t, const QList<QColor> &stops) {
    t = std::clamp(t, 0.0, 1.0);
    const int n = stops.size() - 1;
    const int i = std::min(int(t * n), n - 1);
    return mix(stops[i], stops[i + 1], t * n - i);
}

QImage IconTinter::tint(const QImage &srcIn, const QString &style, QColor acc, QColor dark, QColor light, QColor acc2) {
    QImage src = srcIn.convertToFormat(QImage::Format_ARGB32);
    QImage out(src.size(), QImage::Format_ARGB32);
    // luminance, stretched between the 3rd and 97th percentile of the visible pixels
    std::vector<double> lums;
    lums.reserve(src.width() * src.height());
    for (int y = 0; y < src.height(); ++y) {
        const QRgb *row = reinterpret_cast<const QRgb *>(src.constScanLine(y));
        for (int x = 0; x < src.width(); ++x)
            if (qAlpha(row[x]) > 40)
                lums.push_back((0.2126 * qRed(row[x]) + 0.7152 * qGreen(row[x]) + 0.0722 * qBlue(row[x])) / 255.0);
    }
    double lo = 0, hi = 1;
    if (!lums.empty()) {
        std::sort(lums.begin(), lums.end());
        lo = lums[size_t(lums.size() * 0.03)];
        hi = lums[std::min(lums.size() - 1, size_t(lums.size() * 0.97))];
    }
    const QColor deep = mix(dark, acc, 0.35), high = mix(light, acc, 0.25);
    const double h0 = acc.hsvHueF() < 0 ? 0 : acc.hsvHueF();
    for (int y = 0; y < src.height(); ++y) {
        const QRgb *row = reinterpret_cast<const QRgb *>(src.constScanLine(y));
        QRgb *o = reinterpret_cast<QRgb *>(out.scanLine(y));
        for (int x = 0; x < src.width(); ++x) {
            const QRgb px = row[x];
            const int a = qAlpha(px);
            if (a == 0) { o[x] = 0; continue; }
            // un-premultiply is not needed: Format_ARGB32 is straight alpha
            double l = (0.2126 * qRed(px) + 0.7152 * qGreen(px) + 0.0722 * qBlue(px)) / 255.0;
            l = std::clamp((l - lo) / std::max(hi - lo, 1e-3), 0.0, 1.0);
            QColor c;
            if (style == QStringLiteral("flat")) c = l > 0.62 ? light : acc;
            else if (style == QStringLiteral("inverted")) c = grad(1 - l, {deep, acc, high});
            else if (style == QStringLiteral("two-accents"))
                c = grad(l, {mix(dark, acc2, 0.6), acc2, acc, mix(light, acc, 0.3)});
            else if (style == QStringLiteral("hue-shift")) {
                QColor s = QColor::fromRgb(px);
                double h = s.hsvHueF() < 0 ? 0.5 : s.hsvHueF();
                double hn = std::fmod(h0 + (h - 0.5) * 0.12 + 1.0, 1.0);
                c = QColor::fromHsvF(hn, s.hsvSaturationF(), s.valueF());
            } else if (style == QStringLiteral("soft-mono"))
                c = mix(grad(l, {mix(dark, light, 0.25), light}), acc, 0.2);
            else c = grad(l, {deep, acc, high});                        // shaded (default)
            o[x] = qRgba(c.red(), c.green(), c.blue(), a);
        }
    }
    return out;
}

static QString cacheDir() {
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/ptla/icons");
}

QString IconTinter::original(const QString &icon) {
    const QImage img = render(icon, 96);
    if (img.isNull()) return {};
    QDir().mkpath(cacheDir());
    const QString f = cacheDir() + u'/' + QString::fromLatin1(QCryptographicHash::hash(icon.toUtf8(), QCryptographicHash::Md5).toHex()) + QStringLiteral("-orig.png");
    if (!QFile::exists(f)) img.save(f);
    return QUrl::fromLocalFile(f).toString();
}

QString IconTinter::preview(const QString &icon, const QString &style) {
    QColor acc, dark, light, acc2;
    colours(acc, dark, light, acc2);
    const QImage img = render(icon, 96);
    if (img.isNull()) return {};
    QDir().mkpath(cacheDir());
    const QByteArray key = (icon + style + acc.name() + dark.name() + light.name() + acc2.name()).toUtf8();
    const QString f = cacheDir() + u'/' + QString::fromLatin1(QCryptographicHash::hash(key, QCryptographicHash::Md5).toHex()) + QStringLiteral(".png");
    if (!QFile::exists(f)) tint(img, style, acc, dark, light, acc2).save(f);
    return QUrl::fromLocalFile(f).toString();
}

// --- writing the theme and switching KDE's setting --------------------------------------------
static void writeJson(const QVariantMap &m) {
    QDir().mkpath(QFileInfo(stateFile()).path());
    QFile f(stateFile() + QStringLiteral(".tmp"));
    if (!f.open(QIODevice::WriteOnly)) return;
    f.write(QJsonDocument(QJsonObject::fromVariantMap(m)).toJson());
    f.close();
    QFile::remove(stateFile());
    QFile::rename(stateFile() + QStringLiteral(".tmp"), stateFile());
}

static bool changeIcons(const QString &theme) {
    // KDE's own tool: switches the icon theme and tells every app to reload its icons
    for (const QString &p : {QStringLiteral("/usr/libexec/plasma-changeicons"), QStringLiteral("/usr/lib/plasma-changeicons"),
                             QStringLiteral("/usr/lib64/libexec/plasma-changeicons")})
        if (QFile::exists(p)) return QProcess::execute(p, {theme}) == 0;
    return QProcess::execute(QStringLiteral("kwriteconfig6"), {QStringLiteral("--file"), QStringLiteral("kdeglobals"),
                             QStringLiteral("--group"), QStringLiteral("Icons"), QStringLiteral("--key"),
                             QStringLiteral("Theme"), theme}) == 0;
}

// Menu entries that name their icon by a full path (AppImages, some apps) get Icon=<our name>;
// the old value is kept in X-PTLA-OriginalIcon so "Original" puts it back.
static void restoreOverrides() {
    QDirIterator it(appsDir(), {QStringLiteral("*.desktop")}, QDir::Files);
    while (it.hasNext()) {
        const QString p = it.next();
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly)) continue;
        QString txt = QString::fromUtf8(f.readAll());
        f.close();
        if (!txt.contains(QStringLiteral("X-PTLA-OriginalIcon="))) continue;
        if (txt.contains(QStringLiteral("X-PTLA-Copy=true"))) { QFile::remove(p); continue; }
        static const QRegularExpression orig(QStringLiteral("^X-PTLA-OriginalIcon=(.*)$"), QRegularExpression::MultilineOption);
        const auto m = orig.match(txt);
        txt.replace(QRegularExpression(QStringLiteral("^Icon=.*$"), QRegularExpression::MultilineOption),
                    QStringLiteral("Icon=") + m.captured(1));
        txt.remove(QRegularExpression(QStringLiteral("^X-PTLA-OriginalIcon=.*\\n?"), QRegularExpression::MultilineOption));
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) f.write(txt.toUtf8());
    }
}

static void overrideIcon(const QString &id, const QString &oldIcon, const QString &newName) {
    QString src = appsDir() + u'/' + id;
    bool copy = false;
    if (!QFile::exists(src)) {                  // a system entry: a user copy, as KDE's menu editor does
        for (const QString &d : qEnvironmentVariable("XDG_DATA_DIRS", QStringLiteral("/usr/local/share:/usr/share")).split(u':'))
            if (QFile::exists(d + QStringLiteral("/applications/") + id)) { src = d + QStringLiteral("/applications/") + id; break; }
        for (const QString &d : {QStringLiteral("/var/lib/flatpak/exports/share/applications/"),
                                 home(QStringLiteral("/.local/share/flatpak/exports/share/applications/"))})
            if (QFile::exists(d + id)) src = d + id;
        copy = true;
    }
    QFile f(src);
    if (!f.open(QIODevice::ReadOnly)) return;
    QString txt = QString::fromUtf8(f.readAll());
    f.close();
    if (txt.contains(QStringLiteral("X-PTLA-OriginalIcon="))) return;
    txt.replace(QRegularExpression(QStringLiteral("^Icon=.*$"), QRegularExpression::MultilineOption), QStringLiteral("Icon=") + newName);
    const int at = txt.indexOf(QStringLiteral("[Desktop Entry]"));
    const int eol = txt.indexOf(u'\n', at);
    txt.insert(eol + 1, QStringLiteral("X-PTLA-OriginalIcon=") + oldIcon + u'\n' + (copy ? QStringLiteral("X-PTLA-Copy=true\n") : QString()));
    QDir().mkpath(appsDir());
    QFile w(appsDir() + u'/' + id);
    if (w.open(QIODevice::WriteOnly | QIODevice::Truncate)) w.write(txt.toUtf8());
}

// The untinted original of a renamed icon (ptla-tint-<id>) in the user's hicolor folder: when the
// tinted theme isn't the active one (a theme change put its own icon set in, or the tinted theme is
// being rewritten) KDE finds the app's real logo there instead of a blank page (VM 2026-12-21).
static QString hicolorDir() { return iconsDir() + QStringLiteral("/hicolor"); }
static void removeFallbacks() {
    QDirIterator it(hicolorDir(), {QStringLiteral("ptla-tint-*.png")}, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) QFile::remove(it.next());
}

// --- tray icons (Markus 2026-12-21) ------------------------------------------------------------
// Apps in the system tray name their icon through KDE's StatusNotifierItem (D-Bus). An icon that is
// named (not sent as a picture) can get a tinted copy in our icon set like the app icons; KDE and
// the app stay untouched. busctl is always there; Qt's D-Bus module isn't linked for this alone.
static QString busctl(const QStringList &args) {
    QProcess p;
    p.start(QStringLiteral("busctl"), QStringList{QStringLiteral("--user")} + args);
    if (!p.waitForFinished(3000)) return {};
    return QString::fromUtf8(p.readAllStandardOutput()).trimmed();
}
static QStringList quoted(const QString &out) {                // busctl: as 2 "a" "b" / s "x"
    QStringList r;
    static const QRegularExpression q(QStringLiteral("\"((?:[^\"\\\\]|\\\\.)*)\""));
    auto it = q.globalMatch(out);
    while (it.hasNext()) r << it.next().captured(1);
    return r;
}
static QStringList trayNamesNow() {
    QStringList names;
    const QStringList items = quoted(busctl({QStringLiteral("get-property"), QStringLiteral("org.kde.StatusNotifierWatcher"),
                                             QStringLiteral("/StatusNotifierWatcher"), QStringLiteral("org.kde.StatusNotifierWatcher"),
                                             QStringLiteral("RegisteredStatusNotifierItems")}));
    for (const QString &item : items) {                        // ":1.42/StatusNotifierItem" or "org.x/path"
        const int slash = item.indexOf(u'/');
        const QString svc = slash > 0 ? item.left(slash) : item;
        const QString path = slash > 0 ? item.mid(slash) : QStringLiteral("/StatusNotifierItem");
        // an icon in the app's own folder (IconThemePath) is found there first – leave those alone
        const QStringList themePath = quoted(busctl({QStringLiteral("get-property"), svc, path,
                                                     QStringLiteral("org.kde.StatusNotifierItem"), QStringLiteral("IconThemePath")}));
        if (!themePath.isEmpty() && !themePath.first().isEmpty()) continue;
        for (const QString &prop : {QStringLiteral("IconName"), QStringLiteral("AttentionIconName")}) {
            const QStringList v = quoted(busctl({QStringLiteral("get-property"), svc, path,
                                                 QStringLiteral("org.kde.StatusNotifierItem"), prop}));
            if (!v.isEmpty() && !v.first().isEmpty() && !v.first().startsWith(u'/')) names << v.first();
        }
    }
    return names;
}
// Monochrome icons (symbolic ones, KDE's own tray glyphs) already follow the text colour – only
// coloured pictures are tinted.
static bool colourful(const QImage &img) {
    double sat = 0; int n = 0;
    for (int y = 0; y < img.height(); y += 2)
        for (int x = 0; x < img.width(); x += 2) {
            const QColor c = img.pixelColor(x, y);
            if (c.alphaF() < 0.5) continue;
            sat += c.hsvSaturationF(); ++n;
        }
    return n > 0 && sat / n > 0.18;
}

// --- KDE's monochrome bar icons in the bar-icon colour (Markus 2026-12-21) ----------------------
// The tray's own icons (volume, network, battery, the bell, weather …) are monochrome SVGs that KDE
// paints in the text colour. With Avola settings → Colours in the bar → icons on Accent or Partner,
// the tinted set gets copies of exactly those – SVG text with only the text colour changed, so
// they stay sharp at the size the bar uses. Fixed colours inside (a red low battery) stay as KDE
// drew them. Only the Status context plus the notification bell; generic action icons (arrows,
// paste) stay KDE's, because apps use them in their toolbars too.
static QString barColour(const QColor &acc) {
    QProcess pr;
    pr.start(QStringLiteral("avola-partner"), g_partnerArgs);
    if (!pr.waitForFinished(3000)) return {};
    const QJsonObject j = QJsonDocument::fromJson(pr.readAllStandardOutput()).object();
    const QString mode = j.value(QStringLiteral("icons")).toString();
    if (mode == QStringLiteral("accent")) return acc.name();
    if (mode == QStringLiteral("partner")) {
        const QColor c(j.value(QStringLiteral("iconsColour")).toString());
        return c.isValid() ? c.name() : QString();
    }
    return {};                                                   // "text": KDE's own colour is right
}
static QStringList iconRoots(const QString &theme) {
    QStringList out;
    QStringList bases{iconsDir(), QDir::homePath() + QStringLiteral("/.icons")};
    for (const QString &d : qEnvironmentVariable("XDG_DATA_DIRS", QStringLiteral("/usr/local/share:/usr/share")).split(u':'))
        if (!d.isEmpty()) bases << d + QStringLiteral("/icons");
    for (const QString &b : bases)
        if (QFile::exists(b + u'/' + theme + QStringLiteral("/index.theme"))) out << b + u'/' + theme;
    return out;
}
// index.theme as {directory: its section text}, in order, plus Inherits
static QList<QPair<QString, QString>> themeDirs(const QString &root, QStringList &inherits) {
    QFile f(root + QStringLiteral("/index.theme"));
    QList<QPair<QString, QString>> out;
    if (!f.open(QIODevice::ReadOnly)) return out;
    QString sec, body;
    auto flush = [&]() { if (!sec.isEmpty() && sec != QStringLiteral("Icon Theme")) out << qMakePair(sec, body); };
    for (const QString &raw : QString::fromUtf8(f.readAll()).split(u'\n')) {
        const QString l = raw.trimmed();
        if (l.startsWith(u'[') && l.endsWith(u']')) { flush(); sec = l.mid(1, l.size() - 2); body.clear(); continue; }
        if (sec == QStringLiteral("Icon Theme") && l.startsWith(QStringLiteral("Inherits=")))
            inherits = l.mid(9).split(u',', Qt::SkipEmptyParts);
        if (!l.isEmpty() && !l.startsWith(u'#')) body += l + u'\n';
    }
    flush();
    return out;
}
static QString monoCopy(QString svg, const QString &colour) {
    if (!svg.contains(QStringLiteral("ColorScheme-Text"))) return {};
    // KDE swaps the block called current-color-scheme for its own colours: rename it so ours stay
    static const QRegularExpression block(QStringLiteral(R"(<style[^>]*id=["']current-color-scheme["'][^>]*>.*?</style>)"),
                                          QRegularExpression::DotMatchesEverythingOption);
    static const QRegularExpression text(QStringLiteral(R"((\.ColorScheme-Text\s*\{[^}]*?color\s*:\s*)#[0-9a-fA-F]{3,8})"));
    const auto m = block.match(svg);
    if (m.hasMatch()) {
        QString b = m.captured(0);
        if (!b.contains(text)) return {};
        b.replace(text, QStringLiteral("\\1") + colour);
        b.replace(QStringLiteral("current-color-scheme"), QStringLiteral("avola-bar-colours"));
        svg.replace(m.capturedStart(0), m.capturedLength(0), b);
    } else {
        const int open = svg.indexOf(QStringLiteral("<svg"));
        const int end = open < 0 ? -1 : svg.indexOf(u'>', open);
        if (end < 0) return {};
        svg.insert(end + 1, QStringLiteral("<style id=\"avola-bar-colours\" type=\"text/css\">.ColorScheme-Text{color:%1;}</style>").arg(colour));
    }
    return svg;
}
// the icons of the widgets that can sit in the tray (their own metadata names them; Markus 2026-12-21:
// the "Status and Notifications" list too – Input Method, Display Configuration, Disks & Devices …)
static QSet<QString> trayWidgetIcons() {
    QSet<QString> out;
    QStringList roots{QDir::homePath() + QStringLiteral("/.local/share/plasma/plasmoids")};
    for (const QString &d : qEnvironmentVariable("XDG_DATA_DIRS", QStringLiteral("/usr/local/share:/usr/share")).split(u':'))
        if (!d.isEmpty()) roots << d + QStringLiteral("/plasma/plasmoids");
    for (const QString &r : roots)
        for (const QFileInfo &w : QDir(r).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            QFile f(w.absoluteFilePath() + QStringLiteral("/metadata.json"));
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QJsonObject j = QJsonDocument::fromJson(f.readAll()).object();
            const QJsonValue na = j.value(QStringLiteral("X-Plasma-NotificationArea"));
            if (na.toString() != QStringLiteral("true") && !na.toBool()) continue;
            const QString icon = j.value(QStringLiteral("KPlugin")).toObject().value(QStringLiteral("Icon")).toString();
            if (!icon.isEmpty() && !icon.contains(u'/')) { out.insert(icon); out.insert(icon + QStringLiteral("-symbolic")); }
        }
    return out;
}
static int writeBarIcons(const QString &base, const QString &dir, const QString &colour,
                         QStringList &dirs, QString &sections) {
    const QSet<QString> widgets = trayWidgetIcons();
    static const QSet<QString> bell{QStringLiteral("notifications"), QStringLiteral("notifications-disabled"),
                                    QStringLiteral("notification-active"), QStringLiteral("notification-inactive"),
                                    QStringLiteral("notification-disabled"), QStringLiteral("preferences-desktop-notification-bell")};
    QSet<QString> seenDirs, seenFiles;                         // the first theme in the chain wins
    QStringList chain{base};
    int n = 0;
    for (int i = 0; i < chain.size() && i < 6; ++i) {
        if (chain[i] == QStringLiteral("hicolor")) continue;
        for (const QString &root : iconRoots(chain[i])) {
            QStringList inh;
            for (const auto &d : themeDirs(root, inh)) {
                const bool status = d.second.contains(QStringLiteral("Context=Status"));
                QDir src(root + u'/' + d.first);
                if (!src.exists()) continue;
                bool wrote = false;
                for (const QFileInfo &fi : src.entryInfoList({QStringLiteral("*.svg")}, QDir::Files)) {
                    const QString name = fi.completeBaseName();
                    if (!status && !bell.contains(name) && !widgets.contains(name)) continue;
                    const QString key = d.first + u'/' + fi.fileName();
                    if (seenFiles.contains(key)) continue;
                    seenFiles.insert(key);
                    QFile in(fi.absoluteFilePath());          // follows KDE's symlinks
                    if (!in.open(QIODevice::ReadOnly) || in.size() > 200000) continue;
                    const QString out = monoCopy(QString::fromUtf8(in.readAll()), colour);
                    if (out.isEmpty()) continue;
                    QDir().mkpath(dir + u'/' + d.first);
                    QFile o(dir + u'/' + d.first + u'/' + fi.fileName());
                    if (o.open(QIODevice::WriteOnly)) { o.write(out.toUtf8()); wrote = true; ++n; }
                }
                if (wrote && !seenDirs.contains(d.first)) {
                    seenDirs.insert(d.first);
                    dirs << d.first;
                    sections += QStringLiteral("\n[") + d.first + QStringLiteral("]\n") + d.second;
                }
            }
            for (const QString &t : inh)
                if (!chain.contains(t)) chain << t;
        }
    }
    return n;
}
// what the tinted set depends on – the login check rewrites it only when one of these changed
static QString signature(const QVariantMap &st, const QString &base, const QList<QColor> &cols, const QString &bar) {
    QByteArray k = base.toUtf8() + bar.toUtf8();
    for (const QColor &c : cols) k += c.name().toUtf8();
    for (const char *key : {"mode", "scope", "apps", "tray", "trayStyle", "trayIcons"})
        k += QJsonDocument(QJsonObject::fromVariantMap({{QString::fromLatin1(key), st.value(QString::fromLatin1(key))}})).toJson(QJsonDocument::Compact);
    QFile os(QStringLiteral("/usr/lib/os-release"));             // a new image may bring new KDE icons
    if (os.open(QIODevice::ReadOnly)) k += os.readAll();
    return QString::fromLatin1(QCryptographicHash::hash(k, QCryptographicHash::Md5).toHex());
}

QString IconTinter::apply(const QVariantMap &stIn) {
    // one at a time: a theme change starts `ptla --retint` more than once, and two runs rewriting
    // the same folder made every app lose its icons for a moment (VM 2026-12-21)
    QDir().mkpath(QFileInfo(stateFile()).path());
    QLockFile lock(stateFile() + QStringLiteral(".lock"));
    lock.setStaleLockTime(120000);
    if (!lock.tryLock(120000)) return QStringLiteral("Another icon update is still running.");
    QVariantMap st = stIn;
    if (!m_base.isEmpty()) st[QStringLiteral("base")] = m_base;
    const QString cur = kread(QStringLiteral("kdeglobals"), QStringLiteral("Icons"), QStringLiteral("Theme"));
    if (st.value(QStringLiteral("mode")).toString() != QStringLiteral("theme")) {
        writeJson(st);
        restoreOverrides();
        if (cur.startsWith(QStringLiteral("Avola-Tinted"))) changeIcons(m_base);
        for (const QString &n : {QStringLiteral("Avola-Tinted-A"), QStringLiteral("Avola-Tinted-B")})
            QDir(iconsDir() + u'/' + n).removeRecursively();
        removeFallbacks();
        return QStringLiteral("Icons are KDE's original ones again.");
    }
    // Never rewrite the slot apps may still be using: the one KDE has now, and the one written last
    // (a theme change may have put another icon set into kdeglobals while apps still show it).
    const QString last = st.value(QStringLiteral("slot")).toString();
    const QString inUse = cur.startsWith(QStringLiteral("Avola-Tinted")) ? cur : last;
    const QString target = inUse == QStringLiteral("Avola-Tinted-A") ? QStringLiteral("Avola-Tinted-B") : QStringLiteral("Avola-Tinted-A");
    st[QStringLiteral("slot")] = target;
    writeJson(st);
    const QString slotDir = iconsDir() + u'/' + target;
    const QString dir = slotDir + QStringLiteral(".tmp");        // built here, swapped in when complete
    QDir(dir).removeRecursively();
    const QList<int> sizes{32, 48, 64, 128, 256};
    QStringList dirs;
    for (int s : sizes) {
        dirs << QStringLiteral("%1x%1/apps").arg(s);
        QDir().mkpath(dir + QStringLiteral("/%1x%1/apps").arg(s));
    }
    QColor acc, dark, light, acc2;
    colours(acc, dark, light, acc2);
    const bool all = st.value(QStringLiteral("scope")).toString() != QStringLiteral("chosen");
    const QVariantMap chosen = st.value(QStringLiteral("apps")).toMap();
    restoreOverrides();
    int n = 0;
    QSet<QString> done;
    for (const QVariant &v : apps()) {
        const QVariantMap a = v.toMap();
        const QVariantMap c = chosen.value(a.value(QStringLiteral("id")).toString()).toMap();
        const bool on = all || c.value(QStringLiteral("on"), true).toBool();   // "All apps" = every app
        if (!on) continue;
        const QString icon = a.value(QStringLiteral("icon")).toString();
        const QString style = c.value(QStringLiteral("style"), QStringLiteral("shaded")).toString();
        const bool path = icon.startsWith(u'/');
        const QString name = path ? QStringLiteral("ptla-tint-") + QFileInfo(a.value(QStringLiteral("id")).toString()).completeBaseName()
                                  : icon;
        if (done.contains(name)) continue;
        bool any = false;
        for (int s : sizes) {
            const QImage img = render(icon, s);
            if (img.isNull()) continue;
            tint(img, style, acc, dark, light, acc2).save(dir + QStringLiteral("/%1x%1/apps/").arg(s) + name + QStringLiteral(".png"));
            if (path) {                                      // the untinted fallback (removeFallbacks)
                const QString fb = hicolorDir() + QStringLiteral("/%1x%1/apps/").arg(s);
                QDir().mkpath(fb);
                img.save(fb + name + QStringLiteral(".png"));
            }
            any = true;
        }
        if (!any) continue;
        done.insert(name);
        if (path) overrideIcon(a.value(QStringLiteral("id")).toString(), icon, name);
        ++n;
    }
    // tray icons: the ones seen now plus every one seen before (apps not running right now keep
    // their tinted copy), unless App icons says "tray": false
    if (st.value(QStringLiteral("tray"), true).toBool()) {
        QStringList tray = st.value(QStringLiteral("trayIcons")).toStringList();
        for (const QString &t : trayNamesNow())
            if (!tray.contains(t)) tray << t;
        st[QStringLiteral("trayIcons")] = tray;
        writeJson(st);
        const QString style = st.value(QStringLiteral("trayStyle"), QStringLiteral("shaded")).toString();
        for (const QString &name : tray) {
            if (done.contains(name) || name.endsWith(QStringLiteral("-symbolic"))) continue;
            const QImage probe = render(name, 48);
            if (probe.isNull() || !colourful(probe)) continue;
            for (int s : sizes) {
                const QImage img = render(name, s);
                if (!img.isNull())
                    tint(img, style, acc, dark, light, acc2).save(dir + QStringLiteral("/%1x%1/apps/").arg(s) + name + QStringLiteral(".png"));
            }
            done.insert(name);
            ++n;
        }
    }
    // KDE's monochrome bar icons in the bar-icon colour (with "Tray icons: Tinted too")
    QString barSections;
    const QString bar = st.value(QStringLiteral("tray"), true).toBool() ? barColour(acc) : QString();
    if (!bar.isEmpty()) writeBarIcons(m_base, dir, bar, dirs, barSections);
    QFile idx(dir + QStringLiteral("/index.theme"));
    if (idx.open(QIODevice::WriteOnly)) {
        QString t = QStringLiteral("[Icon Theme]\nName=Avola tinted (%1)\nComment=Your app icons in the theme's colours – written by PTLA-portal\n"
                                   "Inherits=%2,hicolor\nDirectories=%3\n").arg(m_base, m_base, dirs.join(u','));
        for (int s : sizes) t += QStringLiteral("\n[%1x%1/apps]\nSize=%1\nContext=Applications\nType=Fixed\n").arg(s);
        idx.write((t + barSections).toUtf8());
    }
    idx.close();
    // swap the finished folder in (target is not in use, see above), then switch KDE to it; the
    // other slot stays until the next run, so apps still reloading never find a missing folder
    QDir(slotDir).removeRecursively();
    QDir().rename(dir, slotDir);
    changeIcons(target);
    st[QStringLiteral("sig")] = signature(st, m_base, {acc, dark, light, acc2}, bar);
    writeJson(st);
    return QStringLiteral("%1 icons in the theme's colours.").arg(n);
}

bool IconTinter::retint(bool onlyIfChanged) {
    const QVariantMap st = state();
    if (st.value(QStringLiteral("mode")).toString() != QStringLiteral("theme")) return false;
    if (onlyIfChanged) {
        QColor acc, dark, light, acc2;
        colours(acc, dark, light, acc2);
        const QString bar = st.value(QStringLiteral("tray"), true).toBool() ? barColour(acc) : QString();
        if (st.value(QStringLiteral("sig")).toString() == signature(st, m_base, {acc, dark, light, acc2}, bar)) return true;
    }
    apply(st);
    return true;
}
