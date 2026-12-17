find_package(Qt6 REQUIRED COMPONENTS DBus Concurrent)
pkg_check_modules(Alpm REQUIRED IMPORTED_TARGET libalpm)
pkg_check_modules(Glib REQUIRED IMPORTED_TARGET glib-2.0)
qt_add_library(ClavisRuntime SHARED)

set_target_properties(ClavisRuntime PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY ${CLAVIS_QML_BUILD_DIR}/Clavis/Runtime
)

qt_add_qml_module(ClavisRuntime
    URI Clavis.Runtime
    SOURCES
        src/installed_packages.h
        src/installed_packages.cpp
        src/shell_logging.h
        src/shell_logging.cpp
        src/wired_devices.h
        src/wired_devices.cpp
        src/wifi_hotspot.h
        src/wifi_hotspot.cpp
        src/process_quit.h
        src/process_quit.cpp
        src/recording_client.h
        src/recording_client.cpp
        src/horizontal_wheel_area.h
        src/horizontal_wheel_area.cpp
        src/backlight_state.h
        src/backlight_state.cpp
        src/config_file_watch.h
        src/config_file_watch.cpp
        src/clavis_build_info.h
        src/clavis_build_info.cpp
        src/clavis_file_system.h
        src/clavis_file_system.cpp
        src/icon_theme_controller.h
        src/icon_theme_controller.cpp
    OUTPUT_DIRECTORY ${CLAVIS_QML_BUILD_DIR}/Clavis/Runtime
)

target_include_directories(ClavisRuntime PRIVATE
    src
    ${CMAKE_BINARY_DIR}/generated
)

target_link_libraries(ClavisRuntime PRIVATE
    ClavisRuntimeCore
    PkgConfig::Udev
    PkgConfig::Alpm
    PkgConfig::Glib
    Qt6::Concurrent
    Qt6::DBus
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
)

qt_add_shaders(ClavisRuntime "clavis_palette_shaders"
    PREFIX "/clavis/shaders"
    BASE "${CLAVIS_SOURCE_ROOT}/assets/shaders"
    # Integer grain hashing requires GLSL integer/bitwise operations.
    GLSL "300es,150"
    FILES "${CLAVIS_SOURCE_ROOT}/assets/shaders/zen-palette.frag"
)
