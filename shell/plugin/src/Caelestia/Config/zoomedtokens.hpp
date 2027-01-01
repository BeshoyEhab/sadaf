#pragma once

#include <qobject.h>

namespace caelestia::config {

class AppearanceConfig;
class AppearancePadding;
class AppearanceRounding;
class AppearanceSpacing;
class ConfigObject;
class SizeTokens;
class TokenConfig;

// The measurements of one panel that is larger or smaller than the rest of the shell. Everything
// below the item with `Tokens.zoom` shares one of these, and follows when the zoom changes.
// Not a transformation of the picture: that would blur the text.
class ZoomedTokens : public QObject {
    Q_OBJECT

public:
    explicit ZoomedTokens(QObject* parent = nullptr);

    [[nodiscard]] qreal zoom() const;
    void setZoom(qreal zoom);
    // Where the normal measurements come from
    void setSource(const AppearanceConfig* appearance, const TokenConfig* tokens);

    [[nodiscard]] const AppearanceRounding* rounding() const;
    [[nodiscard]] const AppearanceSpacing* spacing() const;
    [[nodiscard]] const AppearancePadding* padding() const;
    [[nodiscard]] const SizeTokens* sizes() const;

signals:
    void zoomChanged();

private:
    void update();
    void follow(const ConfigObject* source);

    qreal m_zoom = 1;
    const AppearanceConfig* m_appearance = nullptr;
    const TokenConfig* m_tokens = nullptr;
    QList<QMetaObject::Connection> m_connections;

    AppearanceRounding* m_rounding;
    AppearanceSpacing* m_spacing;
    AppearancePadding* m_padding;
    SizeTokens* m_sizes;
};

} // namespace caelestia::config
