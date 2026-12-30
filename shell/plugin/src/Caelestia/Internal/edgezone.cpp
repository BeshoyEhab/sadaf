#include "edgezone.hpp"

#include <array>
#include <cstring>
#include <qguiapplication.h>
#include <qhash.h>
#include <qloggingcategory.h>
#include <qscreen.h>
#include <sys/mman.h>
#include <unistd.h>
#include <utility>
#include <wayland-client.h>

// The generated header names an argument "namespace"
#define namespace name_space
#include "wlr-layer-shell-unstable-v1-client-protocol.h"
#undef namespace

Q_LOGGING_CATEGORY(lcEdgeZone, "caelestia.internal.edgezone", QtWarningMsg)

namespace caelestia::internal {

namespace {

wl_display* display() {
    // Null when the application is ending, or not on Wayland
    auto* const app = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>() : nullptr;
    return app ? app->display() : nullptr;
}

// What the surfaces need from the compositor. Shares Qt's connection and is
// made once, for as long as the shell runs. Qt handles the events, on the main thread.
class Globals : public QObject {
    Q_OBJECT

public:
    static Globals& instance() {
        // Never deleted: the connection may be gone before static objects are
        static auto* const globals = new Globals;
        return *globals;
    }

    [[nodiscard]] bool ready() const { return compositor && layerShell && buffer; }

    wl_compositor* compositor = nullptr;
    zwlr_layer_shell_v1* layerShell = nullptr;
    wl_buffer* buffer = nullptr;

signals:
    void changed();

private:
    Globals() {
        connect(qGuiApp, &QGuiApplication::screenAdded, this, &Globals::changed);

        auto* const connection = display();
        if (!connection) {
            qCWarning(lcEdgeZone) << "Not running on Wayland, no space is kept free at the screen edges";
            return;
        }

        static constexpr wl_registry_listener listener = {
            .global =
                [](void* data, wl_registry* registry, uint32_t name, const char* interface, uint32_t version) {
                    static_cast<Globals*>(data)->bind(registry, name, interface, version);
                },
            .global_remove = [](void*, wl_registry*, uint32_t) {},
        };
        wl_registry_add_listener(wl_display_get_registry(connection), &listener, this);
        wl_display_flush(connection);
    }

    void bind(wl_registry* registry, uint32_t name, const char* interface, uint32_t version) {
        const auto is = [interface](const wl_interface& wanted) {
            return std::strcmp(interface, wanted.name) == 0;
        };

        if (!compositor && is(wl_compositor_interface)) {
            compositor = static_cast<wl_compositor*>(wl_registry_bind(registry, name, &wl_compositor_interface, 1));
        } else if (!layerShell && is(zwlr_layer_shell_v1_interface)) {
            layerShell = static_cast<zwlr_layer_shell_v1*>(
                wl_registry_bind(registry, name, &zwlr_layer_shell_v1_interface, std::min(version, 4U)));
        } else if (!buffer && is(wl_shm_interface)) {
            auto* const shm = static_cast<wl_shm*>(wl_registry_bind(registry, name, &wl_shm_interface, 1));
            buffer = transparentPixel(shm);
            wl_shm_destroy(shm);
        } else {
            return;
        }

        if (ready())
            emit changed();
    }

    static wl_buffer* transparentPixel(wl_shm* shm) {
        constexpr int bytes = 4;
        const int fd = memfd_create("caelestia-edge", MFD_CLOEXEC);
        // A new file is filled with zeros, which is transparent
        if (fd < 0 || ftruncate(fd, bytes) != 0) {
            qCWarning(lcEdgeZone) << "No memory for the edge surfaces";
            if (fd >= 0)
                close(fd);
            return nullptr;
        }
        auto* const pool = wl_shm_create_pool(shm, fd, bytes);
        auto* const pixel = wl_shm_pool_create_buffer(pool, 0, 1, 1, bytes, WL_SHM_FORMAT_ARGB8888);
        wl_shm_pool_destroy(pool);
        close(fd);
        return pixel;
    }
};

} // namespace

// One per edge of a screen. While the shell reloads, the old and the new
// EdgeZone share it, so windows do not move.
class EdgeSurface : public QObject {
    Q_OBJECT

public:
    static std::shared_ptr<EdgeSurface> get(const QString& screen, EdgeZone::Edge edge) {
        static QHash<std::pair<QString, int>, std::weak_ptr<EdgeSurface>> surfaces;
        auto& known = surfaces[{ screen, edge }];
        auto surface = known.lock();
        if (!surface) {
            surface = std::make_shared<EdgeSurface>(screen, edge);
            known = surface;
        }
        return surface;
    }

    EdgeSurface(QString screen, EdgeZone::Edge edge)
        : m_screen(std::move(screen))
        , m_edge(edge) {
        connect(&Globals::instance(), &Globals::changed, this, &EdgeSurface::create);
        connect(qGuiApp, &QGuiApplication::screenRemoved, this, [this](const QScreen* removed) {
            if (removed == m_output)
                destroy();
        });
    }

    ~EdgeSurface() override { destroy(); }

    Q_DISABLE_COPY_MOVE(EdgeSurface)

    void setSize(int size) {
        if (size == m_size)
            return;
        m_size = size;
        if (m_layer) {
            zwlr_layer_surface_v1_set_exclusive_zone(m_layer, m_size);
            commit();
        } else {
            create();
        }
    }

private:
    void create() {
        const auto& globals = Globals::instance();
        if (m_layer || m_size < 0 || !globals.ready() || !display())
            return;

        const QScreen* found = nullptr;
        for (const auto* const screen : QGuiApplication::screens())
            if (screen->name() == m_screen)
                found = screen;
        const auto* const native = found ? found->nativeInterface<QNativeInterface::QWaylandScreen>() : nullptr;
        // Otherwise tried again when a screen is added
        if (!native || !native->output())
            return;

        static constexpr std::array<uint32_t, 4> anchors = {
            ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT,
            ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT,
            ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP,
            ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM,
        };
        static constexpr zwlr_layer_surface_v1_listener listener = {
            .configure =
                [](void* data, zwlr_layer_surface_v1* layer, uint32_t serial, uint32_t, uint32_t) {
                    zwlr_layer_surface_v1_ack_configure(layer, serial);
                    static_cast<EdgeSurface*>(data)->show();
                },
            .closed = [](void* data, zwlr_layer_surface_v1*) { static_cast<EdgeSurface*>(data)->destroy(); },
        };

        m_output = found;
        m_surface = wl_compositor_create_surface(globals.compositor);

        // Clicks go through
        auto* const nothing = wl_compositor_create_region(globals.compositor);
        wl_surface_set_input_region(m_surface, nothing);
        wl_region_destroy(nothing);

        m_layer = zwlr_layer_shell_v1_get_layer_surface(globals.layerShell, m_surface, native->output(),
            ZWLR_LAYER_SHELL_V1_LAYER_TOP, "caelestia-border-exclusion");
        zwlr_layer_surface_v1_add_listener(m_layer, &listener, this);
        zwlr_layer_surface_v1_set_size(m_layer, 1, 1);
        zwlr_layer_surface_v1_set_anchor(m_layer, anchors.at(static_cast<size_t>(m_edge)));
        zwlr_layer_surface_v1_set_exclusive_zone(m_layer, m_size);
        commit();
    }

    void show() {
        wl_surface_attach(m_surface, Globals::instance().buffer, 0, 0);
        wl_surface_damage(m_surface, 0, 0, 1, 1);
        commit();
    }

    void commit() {
        wl_surface_commit(m_surface);
        if (auto* const connection = display())
            wl_display_flush(connection);
    }

    void destroy() {
        auto* const layer = std::exchange(m_layer, nullptr);
        auto* const surface = std::exchange(m_surface, nullptr);
        m_output = nullptr;
        auto* const connection = display();
        // Without a connection they are gone already
        if (!layer || !connection)
            return;
        zwlr_layer_surface_v1_destroy(layer);
        wl_surface_destroy(surface);
        wl_display_flush(connection);
    }

    const QString m_screen;
    const EdgeZone::Edge m_edge;
    int m_size = -1;
    const QScreen* m_output = nullptr;
    wl_surface* m_surface = nullptr;
    zwlr_layer_surface_v1* m_layer = nullptr;
};

EdgeZone::EdgeZone(QObject* parent)
    : QObject(parent) {}

EdgeZone::~EdgeZone() = default;

QString EdgeZone::screen() const {
    return m_screen;
}

void EdgeZone::setScreen(const QString& screen) {
    if (m_screen == screen)
        return;
    m_screen = screen;
    emit screenChanged();
    m_surface.reset();
    update();
}

EdgeZone::Edge EdgeZone::edge() const {
    return m_edge;
}

void EdgeZone::setEdge(Edge edge) {
    if (m_edge == edge || edge < Left || edge > Bottom)
        return;
    m_edge = edge;
    emit edgeChanged();
    m_surface.reset();
    update();
}

int EdgeZone::size() const {
    return m_size;
}

void EdgeZone::setSize(int size) {
    size = std::max(0, size);
    if (m_size == size)
        return;
    m_size = size;
    emit sizeChanged();
    update();
}

void EdgeZone::classBegin() {}

void EdgeZone::componentComplete() {
    m_complete = true;
    update();
}

void EdgeZone::update() {
    if (!m_complete || m_screen.isEmpty())
        return;
    if (!m_surface)
        m_surface = EdgeSurface::get(m_screen, m_edge);
    m_surface->setSize(m_size);
}

} // namespace caelestia::internal

#include "edgezone.moc"
