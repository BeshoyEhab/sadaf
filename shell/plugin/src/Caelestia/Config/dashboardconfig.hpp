#pragma once

#include "configobject.hpp"

using Qt::StringLiterals::operator""_s;

namespace caelestia::config {

class DashboardPerformance : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, showBattery, true)
    CONFIG_PROPERTY(bool, showGpu, true)
    CONFIG_PROPERTY(bool, showCpu, true)
    CONFIG_PROPERTY(bool, showMemory, true)
    CONFIG_PROPERTY(bool, showStorage, true)
    CONFIG_PROPERTY(bool, showNetwork, true)

public:
    explicit DashboardPerformance(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

class DashboardConfig : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(bool, showOnHover, true)
    CONFIG_PROPERTY(bool, showDashboard, true)
    CONFIG_PROPERTY(bool, showMedia, true)
    CONFIG_PROPERTY(bool, showPerformance, true)
    CONFIG_PROPERTY(bool, showWeather, true)
    CONFIG_PROPERTY(bool, showClockSeconds, false)
    CONFIG_GLOBAL_PROPERTY(int, mediaUpdateInterval, 500)
    CONFIG_GLOBAL_PROPERTY(int, resourceUpdateInterval, 1000)
    CONFIG_PROPERTY(int, dragThreshold, 50)
    CONFIG_GLOBAL_PROPERTY(QString, hoverEdge, u"top"_s)
    CONFIG_GLOBAL_PROPERTY(int, hoverWidth, 850)
    CONFIG_GLOBAL_PROPERTY(int, hoverHeight, 10)
    CONFIG_GLOBAL_PROPERTY(bool, showHoverIndicator, false)
    // How large it is, 1 = usual. See PanelSizes.qml
    CONFIG_GLOBAL_PROPERTY(qreal, scale, 1)
    CONFIG_GLOBAL_PROPERTY(qreal, widthScale, 1)
    CONFIG_GLOBAL_PROPERTY(qreal, heightScale, 1)
    CONFIG_SUBOBJECT(DashboardPerformance, performance)
    CONFIG_PROPERTY(QVariantList, cards,
        {
            vmap({ { u"id"_s, u"weather"_s }, { u"enabled"_s, true } }),
            vmap({ { u"id"_s, u"user"_s }, { u"enabled"_s, true } }),
            vmap({ { u"id"_s, u"dateTime"_s }, { u"enabled"_s, true } }),
            vmap({ { u"id"_s, u"calendar"_s }, { u"enabled"_s, true } }),
            vmap({ { u"id"_s, u"resources"_s }, { u"enabled"_s, true } }),
        })
    CONFIG_PROPERTY(QString, mediaSide, u"right"_s) // right, left or hidden
    CONFIG_PROPERTY(QString, wideRow, u"top"_s) // top or bottom

public:
    explicit DashboardConfig(QObject* parent = nullptr)
        : ConfigObject(parent)
        , m_performance(new DashboardPerformance(this)) {}
};

} // namespace caelestia::config
