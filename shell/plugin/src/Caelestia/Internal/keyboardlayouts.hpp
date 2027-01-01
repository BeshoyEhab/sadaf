#pragma once

#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qvariant.h>

namespace caelestia::internal {

// What every key types in each of the keyboard's layouts, so that a word typed in the wrong one can
// still be understood.
class KeyboardLayouts : public QObject {
    Q_OBJECT
    QML_ELEMENT

    // As Hyprland names them, with commas between: "us,ara" and ",digits"
    Q_PROPERTY(QString layouts READ layouts WRITE setLayouts NOTIFY layoutsChanged)
    Q_PROPERTY(QString variants READ variants WRITE setVariants NOTIFY variantsChanged)
    // One list of texts for each layout. The same place is the same key; empty when it types nothing.
    Q_PROPERTY(QVariantList keys READ keys NOTIFY keysChanged)

public:
    explicit KeyboardLayouts(QObject* parent = nullptr);

    [[nodiscard]] QString layouts() const;
    void setLayouts(const QString& layouts);
    [[nodiscard]] QString variants() const;
    void setVariants(const QString& variants);
    [[nodiscard]] QVariantList keys();

signals:
    void layoutsChanged();
    void variantsChanged();
    void keysChanged();

private:
    void forget();

    QString m_layouts;
    QString m_variants;
    QVariantList m_keys;
    // Reading a layout takes some milliseconds, so only when someone asks
    bool m_known = false;
};

} // namespace caelestia::internal
