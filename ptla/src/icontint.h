// PTLA-portal – App icons in the theme's colours (Markus 2026-12-20).
// Own code is allowed here: KDE recolours only monochrome icons; there is no KDE setting for
// full-colour app icons. What it does:
//   - draws a tinted copy of each chosen app's icon into a small icon theme in the home folder
//     (~/.local/share/icons/Avola-Tinted-A|B, Inherits= the icon theme the user had),
//   - switches KDE's own icon setting to it with KDE's own tool (plasma-changeicons);
//     "Original" switches it back. Undo = KDE's icon setting.
//   - only copies are tinted; the apps and their logos stay as they are (Avola never ships or shows
//     recoloured logos; users may tint their own icons locally).
// Choices per app (on/off, style) are kept in ~/.local/state/avola/icons.json and redrawn in the
// new colours after a theme change (`ptla --retint`).
#pragma once
#include <QColor>
#include <QImage>
#include <QObject>
#include <QVariant>

class IconTinter : public QObject {
    Q_OBJECT
public:
    explicit IconTinter(QObject *parent = nullptr);
    // every app in the menu: [{id, name, icon, group, chosen, style}]
    Q_INVOKABLE QVariantList apps();
    // the saved choices {mode: "original"|"theme", scope: "all"|"chosen", apps: {id: {on, style}}}
    Q_INVOKABLE QVariantMap state();
    // a preview of one icon in one style, as a file URL (cached)
    Q_INVOKABLE QString preview(const QString &icon, const QString &style);
    Q_INVOKABLE QString original(const QString &icon);
    // save the choices and apply them (writes the theme, switches KDE's icon setting)
    Q_INVOKABLE QString apply(const QVariantMap &state);
    // redraw with the current colours (after a theme change); false when icons are "Original"
    // onlyIfChanged (the login check): nothing happens when colours, choices and the image are the same
    bool retint(bool onlyIfChanged = false);
    // the colours the desktop is about to get (`ptla --retint --accent … --window … --text …`): the shell
    // builds the icons first and switches KDE's colours after, so every icon reloads with the new set
    // at that moment – Plasma's icons reload on a colour change, not on an icon-theme change
    void setColours(const QColor &accent, const QColor &window, const QColor &text);
    static QStringList styles();
    static QImage tint(const QImage &src, const QString &style, QColor acc, QColor dark, QColor light, QColor acc2);
private:
    QImage render(const QString &icon, int size);
    void colours(QColor &acc, QColor &dark, QColor &light, QColor &acc2);
    QString baseTheme();
    QString m_base;
    QColor m_accent, m_window, m_text;          // set: use these instead of the running palette
};
