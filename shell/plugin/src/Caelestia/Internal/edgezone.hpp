#pragma once

#include <memory>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qqmlparserstatus.h>
#include <qstring.h>

namespace caelestia::internal {

class EdgeSurface;

// Keeps windows away from one edge of a screen.
//
// A layer surface of one transparent pixel, made without a Qt window: a Qt Quick
// window that only reserves space costs about 15 MB.
class EdgeZone : public QObject, public QQmlParserStatus {
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_ELEMENT

    // Name of the screen, empty for none
    Q_PROPERTY(QString screen READ screen WRITE setScreen NOTIFY screenChanged)
    Q_PROPERTY(Edge edge READ edge WRITE setEdge NOTIFY edgeChanged)
    // Space to keep free, in pixels
    Q_PROPERTY(int size READ size WRITE setSize NOTIFY sizeChanged)

public:
    // Same numbers as bar.positioningEdge
    enum Edge { Left = 0, Right = 1, Top = 2, Bottom = 3 };
    Q_ENUM(Edge)

    explicit EdgeZone(QObject* parent = nullptr);
    ~EdgeZone() override;

    [[nodiscard]] QString screen() const;
    void setScreen(const QString& screen);

    [[nodiscard]] Edge edge() const;
    void setEdge(Edge edge);

    [[nodiscard]] int size() const;
    void setSize(int size);

    void classBegin() override;
    void componentComplete() override;

signals:
    void screenChanged();
    void edgeChanged();
    void sizeChanged();

private:
    void update();

    QString m_screen;
    Edge m_edge = Left;
    int m_size = 0;
    bool m_complete = false;
    std::shared_ptr<EdgeSurface> m_surface;
};

} // namespace caelestia::internal
