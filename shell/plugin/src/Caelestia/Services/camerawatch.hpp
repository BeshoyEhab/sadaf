#pragma once

#include <qobject.h>
#include <qqmlintegration.h>
#include <qset.h>
#include <qstringlist.h>
#include <qtimer.h>

class QSocketNotifier;

namespace caelestia::services {

// Which programs have a camera open. The kernel wakes it when a camera is opened or closed;
// in between it does nothing.
class CameraWatch : public QObject {
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QStringList programs READ programs NOTIFY programsChanged)
    // Another folder is only for the tests
    Q_PROPERTY(QString folder READ folder WRITE setFolder NOTIFY folderChanged)

public:
    explicit CameraWatch(QObject* parent = nullptr);
    ~CameraWatch() override;

    [[nodiscard]] QStringList programs() const;
    [[nodiscard]] QString folder() const;
    void setFolder(const QString& folder);

signals:
    void programsChanged();
    void folderChanged();

private:
    void start();
    void stop();
    void watchCameras();
    void readEvents();
    void look();

    QString m_folder = QStringLiteral("/dev");
    QStringList m_programs;
    QSet<QString> m_cameras; // Paths that are watched
    QTimer m_soon;
    QSocketNotifier* m_notifier = nullptr;
    int m_fd = -1;
};

} // namespace caelestia::services
