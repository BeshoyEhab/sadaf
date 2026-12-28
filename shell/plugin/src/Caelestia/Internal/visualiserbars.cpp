#include "visualiserbars.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <numbers>
#include <qquickwindow.h>
#include <qsggeometry.h>
#include <qsgnode.h>
#include <qsgvertexcolormaterial.h>

namespace caelestia::internal {

namespace {

constexpr int kCornerSegments = 6;
constexpr int kOutlinePoints = 2 * (kCornerSegments + 1) + 2;
constexpr int kBarVertices = kOutlinePoints * 2; // inner and outer copy
constexpr int kBarIndices = (kOutlinePoints - 2) * 3 + (kOutlinePoints - 1) * 6;

// Only the vertices move between frames, so the indices are written once.
QSGGeometry* createGeometry(int bars) {
    auto* geometry = new QSGGeometry(QSGGeometry::defaultAttributes_ColoredPoint2D(), bars * kBarVertices,
        bars * kBarIndices, QSGGeometry::UnsignedIntType);
    geometry->setDrawingMode(QSGGeometry::DrawTriangles);
    geometry->setVertexDataPattern(QSGGeometry::StreamPattern);

    auto* index = geometry->indexDataAsUInt();
    for (int bar = 0; bar < bars; ++bar) {
        const auto inner = [bar](int point) { return static_cast<quint32>(bar * kBarVertices + point * 2); };
        const auto outer = [&inner](int point) { return inner(point) + 1; };

        for (int p = 1; p < kOutlinePoints - 1; ++p)
            for (const quint32 i : { inner(0), inner(p), inner(p + 1) })
                *index++ = i;
        for (int p = 0; p < kOutlinePoints - 1; ++p)
            for (const quint32 i : { inner(p), outer(p), inner(p + 1), inner(p + 1), outer(p), outer(p + 1) })
                *index++ = i;
    }
    return geometry;
}

} // namespace

VisualiserBars::VisualiserBars(QQuickItem* parent)
    : QQuickItem(parent) {
    setFlag(ItemHasContents);
}

void VisualiserBars::advance(qreal dt) {
    if (m_displayValues.isEmpty() || m_settled)
        return;

    // dt is in seconds (from FrameAnimation.frameTime), convert to ms
    const qreal dtMs = dt * 1000.0;
    const qreal tau = m_animationDuration / 3.0;
    const qreal alpha = 1.0 - std::exp(-dtMs / tau);

    bool allSettled = true;

    for (qsizetype i = 0; i < m_displayValues.size(); ++i) {
        const double diff = m_targetValues[i] - m_displayValues[i];

        if (std::abs(diff) > 0.001) {
            m_displayValues[i] += diff * alpha;
            allSettled = false;
        } else {
            m_displayValues[i] = m_targetValues[i];
        }
    }

    update();

    if (allSettled && !m_settled) {
        m_settled = true;
        emit settledChanged();
    }
}

void VisualiserBars::geometryChange(const QRectF& newGeometry, const QRectF& oldGeometry) {
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size())
        update();
}

// The bars are one triangle mesh drawn by the GPU. Each bar is an outline
// (up the left side, two rounded corners, down the right side) stored twice:
// just inside at full colour and just outside fully transparent, which gives
// smooth edges without multisampling. The bottom edge sits on the item edge.
QSGNode* VisualiserBars::updatePaintNode(QSGNode* oldNode, UpdatePaintNodeData*) {
    auto* node = static_cast<QSGGeometryNode*>(oldNode);

    const auto count = static_cast<int>(m_displayValues.size());
    const qreal w = width();
    const qreal h = height();
    const qreal sideWidth = w * (1.0 - m_centerGap) / 2.0;
    const qreal slotWidth = count > 0 ? sideWidth / count : 0.0;
    const qreal barWidth = slotWidth - m_spacing;

    if (count == 0 || h <= 0 || barWidth <= 0) {
        delete node;
        return nullptr;
    }

    const int vertexCount = count * 2 * kBarVertices;
    if (!node) {
        node = new QSGGeometryNode;
        node->setMaterial(new QSGVertexColorMaterial);
        node->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnsMaterial);
    }
    if (!node->geometry() || node->geometry()->vertexCount() != vertexCount)
        node->setGeometry(createGeometry(count * 2));

    // Same interpolation as a QLinearGradient: premultiplied, linear in y.
    const auto premultiplied = [](const QColor& c) {
        const float a = c.alphaF();
        return std::array<float, 4>{ c.redF() * a, c.greenF() * a, c.blueF() * a, a };
    };
    const auto top = premultiplied(m_primaryColor);
    const auto bottom = premultiplied(m_secondaryColor);

    auto* v = node->geometry()->vertexDataAsColoredPoint2D();
    const qreal halfPixel = 0.5 / (window() ? window()->effectiveDevicePixelRatio() : 1.0);

    const auto addPoint = [&](qreal ix, qreal iy, qreal ox, qreal oy) {
        const auto t = static_cast<float>(std::clamp(iy / h, 0.0, 1.0));
        std::array<uchar, 4> c{};
        for (size_t k = 0; k < c.size(); ++k)
            c[k] = static_cast<uchar>(std::lround(std::lerp(top[k], bottom[k], t) * 255.0f));
        (v++)->set(static_cast<float>(ix), static_cast<float>(iy), c[0], c[1], c[2], c[3]);
        (v++)->set(static_cast<float>(ox), static_cast<float>(oy), 0, 0, 0, 0);
    };

    for (const bool rightSide : { false, true }) {
        const qreal sideOffset = rightSide ? w - sideWidth : 0;

        for (int i = 0; i < count; ++i) {
            const qreal value = std::clamp(m_displayValues[rightSide ? i : (count - i - 1)], 0.0, 1.0);
            const qreal barHeight = value * h;
            const qreal x = i * slotWidth + sideOffset;
            const qreal y = h - barHeight;
            const qreal r = std::min({ m_rounding, barWidth / 2.0, barHeight });
            const qreal feather = std::min({ halfPixel, barWidth / 2.0, barHeight / 2.0 });

            // With corners tighter than the soft edge the inner arc shrinks to
            // a point; letting it turn inside out would draw pixels twice.
            const qreal innerInset = std::max(r, feather);
            const qreal innerRadius = std::max(r - feather, 0.0);

            addPoint(x + feather, h, x - feather, h);
            for (const bool rightCorner : { false, true }) {
                const qreal cx = rightCorner ? x + barWidth - r : x + r;
                const qreal innerCx = rightCorner ? x + barWidth - innerInset : x + innerInset;
                for (int s = 0; s <= kCornerSegments; ++s) {
                    const qreal step = static_cast<qreal>(s) / kCornerSegments;
                    const qreal angle = (rightCorner ? 0.5 - step * 0.5 : 1.0 - step * 0.5) * std::numbers::pi;
                    const qreal nx = std::cos(angle);
                    const qreal ny = -std::sin(angle);
                    addPoint(innerCx + nx * innerRadius, y + innerInset + ny * innerRadius, cx + nx * (r + feather),
                        y + r + ny * (r + feather));
                }
            }
            addPoint(x + barWidth - feather, h, x + barWidth + feather, h);
        }
    }

    node->markDirty(QSGNode::DirtyGeometry);
    return node;
}

QVector<double> VisualiserBars::values() const {
    return m_targetValues;
}

void VisualiserBars::setValues(const QVector<double>& values) {
    m_targetValues = values;

    if (m_displayValues.size() != values.size()) {
        m_displayValues.resize(values.size(), 0.0);
    }

    if (m_settled) {
        m_settled = false;
        emit settledChanged();
    }

    emit valuesChanged();
}

bool VisualiserBars::settled() const {
    return m_settled;
}

QColor VisualiserBars::primaryColor() const {
    return m_primaryColor;
}

void VisualiserBars::setPrimaryColor(const QColor& color) {
    if (m_primaryColor == color)
        return;
    m_primaryColor = color;
    emit primaryColorChanged();
    update();
}

QColor VisualiserBars::secondaryColor() const {
    return m_secondaryColor;
}

void VisualiserBars::setSecondaryColor(const QColor& color) {
    if (m_secondaryColor == color)
        return;
    m_secondaryColor = color;
    emit secondaryColorChanged();
    update();
}

qreal VisualiserBars::rounding() const {
    return m_rounding;
}

void VisualiserBars::setRounding(qreal rounding) {
    if (qFuzzyCompare(m_rounding + 1.0, rounding + 1.0))
        return;
    m_rounding = rounding;
    emit roundingChanged();
    update();
}

qreal VisualiserBars::spacing() const {
    return m_spacing;
}

void VisualiserBars::setSpacing(qreal spacing) {
    if (qFuzzyCompare(m_spacing + 1.0, spacing + 1.0))
        return;
    m_spacing = spacing;
    emit spacingChanged();
    update();
}

qreal VisualiserBars::centerGap() const {
    return m_centerGap;
}

void VisualiserBars::setCenterGap(qreal centerGap) {
    if (qFuzzyCompare(m_centerGap + 1.0, centerGap + 1.0))
        return;
    m_centerGap = centerGap;
    emit centerGapChanged();
    update();
}

int VisualiserBars::animationDuration() const {
    return m_animationDuration;
}

void VisualiserBars::setAnimationDuration(int duration) {
    if (m_animationDuration == duration)
        return;
    m_animationDuration = duration;
    emit animationDurationChanged();
}

} // namespace caelestia::internal
