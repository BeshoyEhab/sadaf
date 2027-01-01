#include "keyboardlayouts.hpp"

#include <array>
#include <memory>
#include <qstringlist.h>
#include <xkbcommon/xkbcommon.h>

namespace caelestia::internal {

namespace {

// The keys with letters and signs: evdev codes from the 1 to the slash, and the key beside the left shift
constexpr xkb_keycode_t FIRST_KEY = 10;
constexpr xkb_keycode_t LAST_KEY = 61;
constexpr xkb_keycode_t EXTRA_KEY = 94;
// Alone and with shift
constexpr xkb_level_index_t LEVELS = 2;

QString textOf(xkb_keymap* keymap, xkb_keycode_t key, xkb_level_index_t level) {
    const xkb_keysym_t* symbols = nullptr;
    if (xkb_keymap_key_get_syms_by_level(keymap, key, 0, level, &symbols) != 1) {
        return {};
    }
    std::array<char, 8> text{};
    if (xkb_keysym_to_utf8(symbols[0], text.data(), text.size()) <= 0) {
        return {};
    }
    const auto result = QString::fromUtf8(text.data());
    return !result.isEmpty() && result.at(0).isPrint() && !result.at(0).isSpace() ? result : QString();
}

QStringList textsOf(xkb_context* context, const QByteArray& layout, const QByteArray& variant) {
    const xkb_rule_names names{
        .rules = nullptr, .model = nullptr, .layout = layout.constData(), .variant = variant.constData(), .options = ""
    };
    const std::unique_ptr<xkb_keymap, decltype(&xkb_keymap_unref)> keymap(
        xkb_keymap_new_from_names(context, &names, XKB_KEYMAP_COMPILE_NO_FLAGS), &xkb_keymap_unref);
    QStringList texts;
    if (!keymap) {
        return texts;
    }
    for (xkb_level_index_t level = 0; level < LEVELS; ++level) {
        for (auto key = FIRST_KEY; key <= LAST_KEY; ++key) {
            texts << textOf(keymap.get(), key, level);
        }
        texts << textOf(keymap.get(), EXTRA_KEY, level);
    }
    return texts;
}

} // namespace

KeyboardLayouts::KeyboardLayouts(QObject* parent)
    : QObject(parent) {}

QString KeyboardLayouts::layouts() const {
    return m_layouts;
}

void KeyboardLayouts::setLayouts(const QString& layouts) {
    if (m_layouts == layouts) {
        return;
    }
    m_layouts = layouts;
    emit layoutsChanged();
    forget();
}

QString KeyboardLayouts::variants() const {
    return m_variants;
}

void KeyboardLayouts::setVariants(const QString& variants) {
    if (m_variants == variants) {
        return;
    }
    m_variants = variants;
    emit variantsChanged();
    forget();
}

void KeyboardLayouts::forget() {
    m_known = false;
    m_keys.clear();
    emit keysChanged();
}

QVariantList KeyboardLayouts::keys() {
    if (m_known) {
        return m_keys;
    }
    m_known = true;

    const auto layouts = m_layouts.split(u',', Qt::SkipEmptyParts);
    // With one layout there is no wrong one
    if (layouts.size() < 2) {
        return m_keys;
    }
    const std::unique_ptr<xkb_context, decltype(&xkb_context_unref)> context(
        xkb_context_new(XKB_CONTEXT_NO_FLAGS), &xkb_context_unref);
    if (!context) {
        return m_keys;
    }
    const auto variants = m_variants.split(u',');
    for (qsizetype i = 0; i < layouts.size(); ++i) {
        const auto texts = textsOf(context.get(), layouts.at(i).trimmed().toUtf8(), variants.value(i).trimmed().toUtf8());
        if (!texts.isEmpty()) {
            m_keys << QVariant(texts);
        }
    }
    return m_keys;
}

} // namespace caelestia::internal
