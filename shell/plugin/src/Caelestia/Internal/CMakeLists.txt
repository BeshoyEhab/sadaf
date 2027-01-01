# Protocol code for edgezone.cpp. The layer shell refers to xdg_popup, so it needs both.
enable_language(C)
pkg_check_modules(WaylandClient IMPORTED_TARGET wayland-client REQUIRED)
pkg_check_modules(XkbCommon IMPORTED_TARGET xkbcommon REQUIRED)
pkg_get_variable(WAYLAND_PROTOCOLS_DIR wayland-protocols pkgdatadir)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)
if(NOT WAYLAND_PROTOCOLS_DIR)
    message(FATAL_ERROR "wayland-protocols is missing")
endif()

set(layer_shell_xml "${CMAKE_CURRENT_SOURCE_DIR}/protocols/wlr-layer-shell-unstable-v1.xml")
set(xdg_shell_xml "${WAYLAND_PROTOCOLS_DIR}/stable/xdg-shell/xdg-shell.xml")
set(protocol_dir "${CMAKE_CURRENT_BINARY_DIR}/protocols")
file(MAKE_DIRECTORY "${protocol_dir}")
add_custom_command(
    OUTPUT "${protocol_dir}/wlr-layer-shell-unstable-v1-client-protocol.h" "${protocol_dir}/wlr-layer-shell.c" "${protocol_dir}/xdg-shell.c"
    COMMAND "${WAYLAND_SCANNER}" client-header "${layer_shell_xml}" "${protocol_dir}/wlr-layer-shell-unstable-v1-client-protocol.h"
    COMMAND "${WAYLAND_SCANNER}" private-code "${layer_shell_xml}" "${protocol_dir}/wlr-layer-shell.c"
    COMMAND "${WAYLAND_SCANNER}" private-code "${xdg_shell_xml}" "${protocol_dir}/xdg-shell.c"
    DEPENDS "${layer_shell_xml}" "${xdg_shell_xml}"
    VERBATIM
)
add_library(caelestia-layer-shell STATIC
    "${protocol_dir}/wlr-layer-shell-unstable-v1-client-protocol.h"
    "${protocol_dir}/wlr-layer-shell.c"
    "${protocol_dir}/xdg-shell.c"
)
set_target_properties(caelestia-layer-shell PROPERTIES POSITION_INDEPENDENT_CODE ON AUTOMOC OFF)
# Generated C code: without the warnings meant for our C++
set_target_properties(caelestia-layer-shell PROPERTIES COMPILE_OPTIONS "-w")
target_include_directories(caelestia-layer-shell SYSTEM PUBLIC "${protocol_dir}")
target_link_libraries(caelestia-layer-shell PUBLIC PkgConfig::WaylandClient)

qml_module(caelestia-internal
    URI Caelestia.Internal
    SOURCES
        circularbuffer.cpp
        circularindicatormanager.cpp
        linearindicatormanager.cpp
        hyprdevices.cpp
        hyprextras.cpp
        logindmanager.cpp
        sparklineitem.cpp
        visualiserbars.cpp
        edgezone.cpp
        keyboardlayouts.cpp
    LIBRARIES
        Qt::Gui
        Qt::Quick
        Qt::Network
        Qt::DBus
        caelestia-layer-shell
        PkgConfig::XkbCommon
)
