# The sadaf command: wallpapers, colour schemes, recording. shell/scripts/sadaf starts it.
set(material_dir "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/material-color-utilities")
file(GLOB material_sources CONFIGURE_DEPENDS "${material_dir}/cpp/*/*.cc")
add_library(sadaf-material STATIC ${material_sources})
target_include_directories(sadaf-material SYSTEM PUBLIC "${material_dir}")
target_compile_options(sadaf-material PRIVATE -w)

add_executable(sadaf
    main.cpp arguments.cpp io.cpp
    material.cpp generator.cpp scheme.cpp theme.cpp
    wallpaper.cpp schemecommands.cpp record.cpp shell.cpp extras.cpp resizer.cpp
    look.cpp settings.cpp
)
target_link_libraries(sadaf PRIVATE sadaf-material Qt::Gui)
set_target_properties(sadaf PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${QT_QML_OUTPUT_DIRECTORY}/Caelestia/bin")

# With the plugin, so that updating and rolling back treat both as one
install(TARGETS sadaf RUNTIME DESTINATION "${INSTALL_QMLDIR}/Caelestia/bin")
