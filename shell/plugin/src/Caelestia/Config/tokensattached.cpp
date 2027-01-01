#include "tokensattached.hpp"
#include "anim.hpp"
#include "appearanceconfig.hpp"
#include "config.hpp"
#include "font.hpp"
#include "monitorconfigmanager.hpp"
#include "screenresolver.hpp"
#include "tokens.hpp"
#include "zoomedtokens.hpp"

#include <qquickitem.h>

namespace caelestia::config {

namespace {

const AppearanceConfig* resolveAppearance(GlobalConfig* config) {
    if (config)
        return config->appearance();
    return GlobalConfig::instance()->appearance();
}

} // namespace

Tokens::Tokens(QObject* parent)
    : QQuickAttachedPropertyPropagator(parent)
    , m_font(new FontTokens(this))
    , m_anim(new AnimTokens(this)) {
    bindAnim();
    bindFont();
    initialize();
}

void Tokens::classBegin() {}

void Tokens::componentComplete() {
    ensureScreen();
}

QString Tokens::screen() const {
    return m_screen;
}

void Tokens::inheritScreen(const QString& screen) {
    if (screen == m_screen)
        return;

    m_screen = screen;

    if (m_screen.isEmpty()) {
        m_config = nullptr;
        m_tokens = nullptr;
    } else {
        m_config = MonitorConfigManager::instance()->configForScreen(m_screen);
        m_tokens = MonitorConfigManager::instance()->tokensForScreen(m_screen);
    }

    bindFont();
    propagateScreen();
    announceSource();
}

namespace {
int reading = 0; // Inside a getter, so probably inside a binding
}

// The screen can become known while a binding reads from here. Telling that binding at once would be
// a loop for it; everyone is told a moment later. The zoomed sizes change then too.
void Tokens::announceSource() {
    if (reading == 0) {
        bindZoomed();
        emit sourceChanged();
    } else if (!m_announced) {
        m_announced = true;
        QMetaObject::invokeMethod(
            this,
            [this] {
                m_announced = false;
                bindZoomed();
                emit sourceChanged();
            },
            Qt::QueuedConnection);
    }
}

void Tokens::ensureScreen() {
    if (!m_screen.isEmpty())
        return;

    const auto screen = screenNameForObject<Tokens>(parent());
    if (!screen.isEmpty())
        inheritScreen(screen);
}

void Tokens::propagateScreen() {
    const auto children = attachedChildren();
    for (auto* const child : children) {
        auto* const tokens = qobject_cast<Tokens*>(child);
        if (tokens)
            tokens->inheritScreen(m_screen);
    }
}

void Tokens::attachedParentChange(
    QQuickAttachedPropertyPropagator* newParent, QQuickAttachedPropertyPropagator* oldParent) {
    Q_UNUSED(oldParent);
    auto* const tokens = qobject_cast<Tokens*>(newParent);
    if (tokens) {
        inheritZoomed(tokens->m_zoomed);
        // The new parent may not have looked for its screen yet. Taking over "none" for a moment
        // would work out every size twice.
        tokens->ensureScreen();
        if (!tokens->screen().isEmpty())
            inheritScreen(tokens->screen());
    }
    if (m_screen.isEmpty())
        ensureScreen();
}

qreal Tokens::zoom() const {
    return m_zoomed ? m_zoomed->zoom() : 1;
}

void Tokens::setZoom(qreal zoom) {
    if (!m_ownZoom) {
        m_ownZoom = true;
        auto* const own = new ZoomedTokens(this);
        own->setZoom(zoom);
        useZoomed(own);
        return;
    }
    m_zoomed->setZoom(zoom);
}

void Tokens::inheritZoomed(ZoomedTokens* zoomed) {
    if (!m_ownZoom && zoomed != m_zoomed)
        useZoomed(zoomed);
}

void Tokens::useZoomed(ZoomedTokens* zoomed) {
    if (m_zoomed)
        disconnect(m_zoomed, nullptr, this, nullptr);
    m_zoomed = zoomed;
    if (zoomed) {
        connect(zoomed, &ZoomedTokens::zoomChanged, this, [this] {
            m_font->setZoom(zoom());
            emit zoomChanged();
        });
    }
    m_font->setZoom(zoom());
    bindZoomed();

    const auto children = attachedChildren();
    for (auto* const child : children) {
        if (auto* const tokens = qobject_cast<Tokens*>(child))
            tokens->inheritZoomed(zoomed);
    }
    emit zoomChanged();
    emit sourceChanged();
}

// Only the owner knows the screen for sure; the others share what it has
void Tokens::bindZoomed() {
    if (m_ownZoom && m_zoomed)
        m_zoomed->setSource(resolveAppearance(m_config), m_tokens ? m_tokens : TokenConfig::instance());
}

// Animations and the like are not items, so nothing tells them about their parents. Called while a
// binding is worked out, so it must not tell anyone about a change.
void Tokens::ensureZoomed() {
    if (m_zoomed || attachedParent() || qobject_cast<QQuickItem*>(parent()))
        return;
    for (auto* object = parent(); object;) {
        auto* const tokens = object == parent()
                                 ? nullptr
                                 : qobject_cast<Tokens*>(qmlAttachedPropertiesObject<Tokens>(object, false));
        if (tokens && (tokens->m_zoomed || tokens->attachedParent())) {
            m_zoomed = tokens->m_zoomed;
            break;
        }
        const auto* const item = qobject_cast<QQuickItem*>(object);
        object = item && item->parentItem() ? item->parentItem() : object->parent();
    }
    if (!m_zoomed)
        return;
    connect(m_zoomed, &ZoomedTokens::zoomChanged, this, [this] {
        m_font->setZoom(zoom());
        emit zoomChanged();
    });
    m_font->setZoom(zoom());
}

void Tokens::resolve() {
    ++reading;
    ensureScreen();
    ensureZoomed();
    --reading;
}

void Tokens::bindAnim() {
    m_anim->bindDurations(GlobalConfig::instance()->appearance()->anim()->durations());
    m_anim->bindCurves(TokenConfig::instance()->appearance()->curves());
}

void Tokens::bindFont() {
    auto* appearance = m_config ? m_config->appearance() : GlobalConfig::instance()->appearance();
    m_font->bindFont(appearance->font());
}

#define TOKENS_ATTACHED_GETTER(Type, name)                                                                             \
    const Type* Tokens::name() const {                                                                                 \
        const_cast<Tokens*>(this)->resolve();                                                                          \
        if (m_zoomed)                                                                                                  \
            return m_zoomed->name();                                                                                   \
        auto* a = resolveAppearance(m_config);                                                                         \
        return a ? a->name() : nullptr;                                                                                \
    }

TOKENS_ATTACHED_GETTER(AppearanceRounding, rounding)
TOKENS_ATTACHED_GETTER(AppearanceSpacing, spacing)
TOKENS_ATTACHED_GETTER(AppearancePadding, padding)

#undef TOKENS_ATTACHED_GETTER

const AppearanceTransparency* Tokens::transparency() const {
    return GlobalConfig::instance()->appearance()->transparency(); // Transparency is always global
}

const SizeTokens* Tokens::sizes() const {
    const_cast<Tokens*>(this)->resolve();
    if (m_zoomed)
        return m_zoomed->sizes();
    if (m_tokens)
        return m_tokens->sizes();
    return TokenConfig::instance()->sizes();
}

const FontTokens* Tokens::font() const {
    const_cast<Tokens*>(this)->ensureZoomed();
    return m_font;
}

const AnimTokens* Tokens::anim() const {
    return m_anim;
}

TokenConfig* Tokens::forScreen(const QString& screen) {
    return TokenConfig::forScreen(screen);
}

Tokens* Tokens::qmlAttachedProperties(QObject* object) {
    auto* const tokens = new Tokens(object);
    tokens->ensureScreen();
    return tokens;
}

} // namespace caelestia::config
