#pragma once

#include "configobject.hpp"

#include <qstring.h>

namespace caelestia::config {

using Qt::StringLiterals::operator""_s;

class OsdConfig : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(bool, showOnHover, true)
    CONFIG_GLOBAL_PROPERTY(QString, hoverEdge, u"right"_s)
    CONFIG_GLOBAL_PROPERTY(int, hoverWidth, 10)
    CONFIG_GLOBAL_PROPERTY(int, hoverHeight, 50)
    CONFIG_GLOBAL_PROPERTY(bool, showHoverIndicator, false)
    // How large it is, 1 = usual. See PanelSizes.qml
    CONFIG_GLOBAL_PROPERTY(qreal, scale, 1)
    CONFIG_GLOBAL_PROPERTY(qreal, heightScale, 1)
    CONFIG_PROPERTY(int, hideDelay, 2000)
    CONFIG_PROPERTY(bool, enableBrightness, true)
    CONFIG_PROPERTY(bool, enableMicrophone, false)

public:
    explicit OsdConfig(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

} // namespace caelestia::config
