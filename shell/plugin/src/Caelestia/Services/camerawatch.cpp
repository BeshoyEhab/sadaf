#include "camerawatch.hpp"

#include <qdir.h>
#include <qfile.h>
#include <qsocketnotifier.h>

#include <algorithm>
#include <array>
#include <sys/inotify.h>
#include <unistd.h>

namespace caelestia::services {

CameraWatch::CameraWatch(QObject* parent)
    : QObject(parent) {
    // Browsers open every camera for a moment to see what there is: that is not using it
    m_soon.setInterval(400);
    m_soon.setSingleShot(true);
    connect(&m_soon, &QTimer::timeout, this, &CameraWatch::look);
    start();
}

CameraWatch::~CameraWatch() {
    stop();
}

QStringList CameraWatch::programs() const {
    return m_programs;
}

QString CameraWatch::folder() const {
    return m_folder;
}

void CameraWatch::setFolder(const QString& folder) {
    if (folder == m_folder)
        return;
    stop();
    m_folder = folder;
    emit folderChanged();
    start();
}

void CameraWatch::start() {
    m_fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    if (m_fd < 0)
        return;
    // For cameras that are plugged in later
    inotify_add_watch(m_fd, QFile::encodeName(m_folder).constData(), IN_CREATE | IN_ATTRIB | IN_ONLYDIR);
    m_notifier = new QSocketNotifier(m_fd, QSocketNotifier::Read, this);
    connect(m_notifier, &QSocketNotifier::activated, this, &CameraWatch::readEvents);
    watchCameras();
    m_soon.start();
}

void CameraWatch::stop() {
    m_soon.stop();
    delete m_notifier;
    m_notifier = nullptr;
    if (m_fd >= 0)
        close(m_fd);
    m_fd = -1;
    m_cameras.clear();
}

void CameraWatch::watchCameras() {
    const auto names = QDir(m_folder).entryList({ QStringLiteral("video*") }, QDir::System | QDir::Files);
    for (const auto& name : names) {
        const auto path = m_folder + u'/' + name;
        if (inotify_add_watch(m_fd, QFile::encodeName(path).constData(), IN_OPEN | IN_CLOSE) >= 0)
            m_cameras.insert(path);
    }
}

void CameraWatch::readEvents() {
    alignas(inotify_event) std::array<char, 4096> buffer;
    bool camera = false;
    ssize_t size = 0;
    while ((size = read(m_fd, buffer.data(), buffer.size())) > 0) {
        for (ssize_t at = 0; at < size;) {
            const auto* event = reinterpret_cast<const inotify_event*>(buffer.data() + at);
            // The folder itself reports every device; only its new cameras matter
            const auto name = event->len > 0 ? QByteArrayView(event->name) : QByteArrayView();
            if (event->len == 0 || name.startsWith("video"))
                camera = true;
            if (event->len > 0 && name.startsWith("video"))
                watchCameras();
            at += static_cast<ssize_t>(sizeof(inotify_event) + event->len);
        }
    }
    if (camera)
        m_soon.start();
}

void CameraWatch::look() {
    QStringList found;
    if (!m_cameras.isEmpty()) {
        const auto processes = QDir(QStringLiteral("/proc")).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
        for (const auto& pid : processes) {
            if (!pid.at(0).isDigit())
                continue;
            // Those of other users cannot be read, and are left out
            const QDir open(QStringLiteral("/proc/%1/fd").arg(pid));
            const auto files = open.entryList(QDir::Files | QDir::System | QDir::NoDotAndDotDot);
            const bool uses = std::ranges::any_of(files, [&](const QString& file) {
                return m_cameras.contains(QFile::symLinkTarget(open.filePath(file)));
            });
            if (!uses)
                continue;
            QFile comm(QStringLiteral("/proc/%1/comm").arg(pid));
            if (comm.open(QIODevice::ReadOnly))
                found.append(QString::fromUtf8(comm.readAll()).trimmed());
        }
        found.sort();
        found.removeDuplicates();
    }
    if (found == m_programs)
        return;
    m_programs = found;
    emit programsChanged();
}

} // namespace caelestia::services
