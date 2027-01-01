#include "zoomedtokens.hpp"
#include "appearanceconfig.hpp"
#include "tokens.hpp"

#include <qmetaobject.h>

#include <cmath>

namespace caelestia::config {

namespace {

// Every whole number in there is a length, except for this one
bool isLength(const QMetaProperty& property) {
    return property.metaType().id() == QMetaType::Int && qstrcmp(property.name(), "mediaProgressSweep") != 0;
}

void copyLengths(const QObject* from, QObject* to, qreal zoom) {
    const auto* meta = from->metaObject();
    for (int i = ConfigObject::basePropertyOffset(); i < meta->propertyCount(); ++i) {
        const auto property = meta->property(i);
        const auto value = property.read(from);
        if (auto* const part = value.value<QObject*>())
            copyLengths(part, property.read(to).value<QObject*>(), zoom);
        else if (isLength(property))
            property.write(to, static_cast<int>(std::lround(value.toInt() * zoom)));
        else
            property.write(to, value);
    }
}

} // namespace

ZoomedTokens::ZoomedTokens(QObject* parent)
    : QObject(parent)
    , m_rounding(new AppearanceRounding(this))
    , m_spacing(new AppearanceSpacing(this))
    , m_padding(new AppearancePadding(this))
    , m_sizes(new SizeTokens(this)) {}

qreal ZoomedTokens::zoom() const {
    return m_zoom;
}

void ZoomedTokens::setZoom(qreal zoom) {
    if (!std::isfinite(zoom) || zoom <= 0 || qFuzzyCompare(zoom, m_zoom))
        return;
    m_zoom = zoom;
    update();
    emit zoomChanged();
}

void ZoomedTokens::setSource(const AppearanceConfig* appearance, const TokenConfig* tokens) {
    if (appearance == m_appearance && tokens == m_tokens)
        return;
    m_appearance = appearance;
    m_tokens = tokens;

    for (const auto& connection : std::as_const(m_connections))
        disconnect(connection);
    m_connections.clear();

    m_rounding->bindTokens(tokens->appearance()->rounding());
    m_spacing->bindTokens(tokens->appearance()->spacing());
    m_padding->bindTokens(tokens->appearance()->padding());

    follow(appearance->rounding());
    follow(appearance->spacing());
    follow(appearance->padding());
    const auto parts = tokens->sizes()->findChildren<ConfigObject*>();
    for (const auto* const part : parts)
        follow(part);
    update();
}

void ZoomedTokens::follow(const ConfigObject* source) {
    m_connections << connect(source, &ConfigObject::propertiesChanged, this, &ZoomedTokens::update);
}

void ZoomedTokens::update() {
    if (!m_appearance || !m_tokens)
        return;
    m_rounding->set_scale(m_appearance->rounding()->scale() * m_zoom);
    m_spacing->set_scale(m_appearance->spacing()->scale() * m_zoom);
    m_padding->set_scale(m_appearance->padding()->scale() * m_zoom);
    copyLengths(m_tokens->sizes(), m_sizes, m_zoom);
}

const AppearanceRounding* ZoomedTokens::rounding() const {
    return m_rounding;
}

const AppearanceSpacing* ZoomedTokens::spacing() const {
    return m_spacing;
}

const AppearancePadding* ZoomedTokens::padding() const {
    return m_padding;
}

const SizeTokens* ZoomedTokens::sizes() const {
    return m_sizes;
}

} // namespace caelestia::config
