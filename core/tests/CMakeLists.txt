find_package(Qt6 REQUIRED COMPONENTS Test DBus)
find_program(BASH_EXECUTABLE bash REQUIRED)

# Native color engine parity with the official material-color-utilities build.
qt_add_executable(mcu_color_tests
    mcu_color_test.cpp
    ../mcutool/src/mcutool.cpp
)
target_include_directories(mcu_color_tests PRIVATE
    ${CLAVIS_SOURCE_ROOT}/core/mcutool/src
)
target_link_libraries(mcu_color_tests PRIVATE
    cirrus_mcu Qt6::Core Qt6::Gui Qt6::Test
)
target_compile_definitions(mcu_color_tests PRIVATE
    CLAVIS_MCU_REFERENCE="${CLAVIS_SOURCE_ROOT}/tests/data/mcu_reference.json"
)
add_test(NAME mcu_color_tests COMMAND mcu_color_tests)

qt_add_executable(icon_theme_controller_tests
    icon_theme_controller_test.cpp
)
target_include_directories(icon_theme_controller_tests PRIVATE
    ${CLAVIS_SOURCE_ROOT}/core/plugin/runtime/src
)
target_link_libraries(icon_theme_controller_tests PRIVATE
    ClavisRuntime Qt6::Gui Qt6::Qml Qt6::Test
)
add_test(NAME icon_theme_controller_tests COMMAND icon_theme_controller_tests)
set_tests_properties(icon_theme_controller_tests PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QPA_PLATFORMTHEME="
)

# The cursor and effects wrapper scenarios are already in niri_config_contracts.
add_test(
    NAME theme_registry_tests
    COMMAND ${BASH_EXECUTABLE}
        ${CLAVIS_SOURCE_ROOT}/tests/test_theme_registry.sh
)
set_tests_properties(theme_registry_tests PROPERTIES
    SKIP_RETURN_CODE 77
    ENVIRONMENT "CLAVIS_MCU_BIN=$<TARGET_FILE:clavis-mcu>"
)

add_test(
    NAME qml_unit_tests
    COMMAND Qt6::qmltestrunner -input ${CLAVIS_SOURCE_ROOT}/tests/qml
)
set_tests_properties(qml_unit_tests PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QPA_PLATFORMTHEME=;QML_IMPORT_PATH=${CLAVIS_QML_BUILD_DIR}"
)

qt_add_executable(niri_workspace_deriver_tests
    niri_workspace_deriver_test.cpp
)

target_link_libraries(niri_workspace_deriver_tests PRIVATE
    ClavisNiriCore
    Qt6::Core
    Qt6::Test
)

add_test(NAME niri_workspace_deriver_tests COMMAND niri_workspace_deriver_tests)

qt_add_executable(audio_visual_analyzer_tests
    audio_visual_analyzer_test.cpp
)

target_link_libraries(audio_visual_analyzer_tests PRIVATE
    ClavisCavaCore
    Qt6::Core
    Qt6::Test
)

add_test(NAME audio_visual_analyzer_tests COMMAND audio_visual_analyzer_tests)

qt_add_executable(cava_spectrum_tests cava_spectrum_test.cpp)
target_include_directories(cava_spectrum_tests PRIVATE ../src)
target_link_libraries(cava_spectrum_tests PRIVATE ClavisCava clavis_cavacore Qt6::Core Qt6::Qml Qt6::Test)
set_target_properties(cava_spectrum_tests PROPERTIES ENABLE_EXPORTS ON)
add_test(NAME cava_spectrum_tests COMMAND cava_spectrum_tests)
set_tests_properties(cava_spectrum_tests PROPERTIES LABELS slow TIMEOUT 30)

qt_add_executable(media_palette_tests media_palette_test.cpp)
target_link_libraries(media_palette_tests PRIVATE ClavisMedia ClavisMediaCore Qt6::Gui Qt6::Qml Qt6::Test)
add_test(NAME media_palette_tests COMMAND media_palette_tests)

qt_add_executable(lyrics_tests
    lyrics_test.cpp
)

target_link_libraries(lyrics_tests PRIVATE
    ClavisLyrics
    Qt6::Core
    Qt6::DBus
    Qt6::Network
    Qt6::Qml
    Qt6::Test
)

target_include_directories(lyrics_tests PRIVATE
    ${CLAVIS_SOURCE_ROOT}/core/plugin/lyrics/src
)

add_test(NAME lyrics_tests COMMAND lyrics_tests)

qt_add_executable(clavis_paths_tests
    clavis_paths_test.cpp
)

target_link_libraries(clavis_paths_tests PRIVATE
    ClavisRuntimeCore
    Qt6::Core
    Qt6::Test
)

add_test(NAME clavis_paths_tests COMMAND clavis_paths_tests)

qt_add_executable(wallpaper_analyzer_tests
    wallpaper_analyzer_test.cpp
)

target_link_libraries(wallpaper_analyzer_tests PRIVATE
    ClavisDesktopCardsCore
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Test
)

target_include_directories(wallpaper_analyzer_tests PRIVATE
    ${CLAVIS_SOURCE_ROOT}/core/plugin/desktopcards/src
)

add_test(NAME wallpaper_analyzer_tests COMMAND wallpaper_analyzer_tests)

qt_add_executable(weather_climate_normals_tests
    weather_climate_normals_test.cpp
)

target_link_libraries(weather_climate_normals_tests PRIVATE
    ClavisWeatherCore
    Qt6::Core
    Qt6::Network
    Qt6::Test
)

target_include_directories(weather_climate_normals_tests PRIVATE
    ${CLAVIS_SOURCE_ROOT}/core/src
)

add_test(NAME weather_climate_normals_tests COMMAND weather_climate_normals_tests)

qt_add_executable(i18n_manager_tests
    i18n_manager_test.cpp
)
target_link_libraries(i18n_manager_tests PRIVATE
    ClavisI18n
    Qt6::Core
    Qt6::Test
)
add_test(NAME i18n_manager_tests COMMAND i18n_manager_tests)

find_package(Python3 REQUIRED COMPONENTS Interpreter)
add_test(NAME niri_config_contracts COMMAND ${Python3_EXECUTABLE} ${CLAVIS_SOURCE_ROOT}/tests/test_niri_config.py)
add_test(NAME display_preview_contracts COMMAND ${Python3_EXECUTABLE} ${CLAVIS_SOURCE_ROOT}/tests/test_display_preview.py)
set_tests_properties(niri_config_contracts display_preview_contracts PROPERTIES
    ENVIRONMENT "CLAVIS_NIRI_CONFIG=$<TARGET_FILE:clavis-niri-config>"
)

qt_add_executable(recording_state_tests recording_state_test.cpp)
target_link_libraries(recording_state_tests PRIVATE ClavisRuntimeCore Qt6::Core Qt6::Test)
add_test(NAME recording_state_tests COMMAND recording_state_tests)

qt_add_executable(device_state_tests device_state_test.cpp)
target_link_libraries(device_state_tests PRIVATE ClavisRuntimeCore Qt6::Core Qt6::Test)
add_test(NAME device_state_tests COMMAND device_state_tests)

qt_add_executable(gamma_curve_tests gamma_curve_test.cpp
    ../plugin/gamma/src/gamma_curve.cpp)
target_include_directories(gamma_curve_tests PRIVATE ../plugin/gamma/src)
target_link_libraries(gamma_curve_tests PRIVATE Qt6::Core Qt6::Test)
add_test(NAME gamma_curve_tests COMMAND gamma_curve_tests)
qt_add_executable(niri_ipc_async_tests niri_ipc_async_test.cpp)
target_link_libraries(niri_ipc_async_tests PRIVATE ClavisNiriCore Qt6::Core Qt6::Network Qt6::Test)
add_test(NAME niri_ipc_async_tests COMMAND niri_ipc_async_tests)

qt_add_executable(niri_minimize_tests niri_minimize_test.cpp)
target_link_libraries(niri_minimize_tests PRIVATE ClavisNiri ClavisNiriCore Qt6::Core Qt6::Qml Qt6::Network Qt6::Test)
add_test(NAME niri_minimize_tests COMMAND niri_minimize_tests)

qt_add_executable(window_preview_cache_tests window_preview_cache_test.cpp)
target_link_libraries(window_preview_cache_tests PRIVATE ClavisWindowPreview Qt6::Gui Qt6::Qml Qt6::Test)
add_test(NAME window_preview_cache_tests COMMAND window_preview_cache_tests)

# Exercise actual SHM buffers and capture session lifetimes on a private socket.
pkg_check_modules(WaylandServer REQUIRED IMPORTED_TARGET wayland-server)
pkg_get_variable(TEST_WAYLAND_PROTOCOLS_DIR wayland-protocols pkgdatadir)
find_program(TEST_WAYLAND_SCANNER wayland-scanner REQUIRED)
set(preview_test_protocols)
foreach(protocol ext-foreign-toplevel-list ext-image-capture-source ext-image-copy-capture)
    set(xml "${TEST_WAYLAND_PROTOCOLS_DIR}/staging/${protocol}/${protocol}-v1.xml")
    set(header "${CMAKE_CURRENT_BINARY_DIR}/${protocol}-v1-server-protocol.h")
    set(code "${CMAKE_CURRENT_BINARY_DIR}/${protocol}-v1-protocol.c")
    add_custom_command(OUTPUT "${header}" "${code}"
        COMMAND ${TEST_WAYLAND_SCANNER} server-header "${xml}" "${header}"
        COMMAND ${TEST_WAYLAND_SCANNER} private-code "${xml}" "${code}"
        DEPENDS "${xml}" VERBATIM)
    list(APPEND preview_test_protocols "${header}" "${code}")
endforeach()
qt_add_executable(window_preview_protocol_tests window_preview_protocol_test.cpp ${preview_test_protocols})
target_include_directories(window_preview_protocol_tests PRIVATE ${CMAKE_CURRENT_BINARY_DIR})
target_link_libraries(window_preview_protocol_tests PRIVATE ClavisWindowPreview Qt6::Gui Qt6::Qml Qt6::Test PkgConfig::WaylandServer)
add_test(NAME window_preview_protocol_tests COMMAND window_preview_protocol_tests)

add_test(NAME release_contracts COMMAND ${Python3_EXECUTABLE} ${CLAVIS_SOURCE_ROOT}/tests/test_release.py)
add_test(NAME installer_contracts COMMAND ${Python3_EXECUTABLE} ${CLAVIS_SOURCE_ROOT}/tests/test_installer.py)

qt_add_executable(weather_location_tests weather_location_test.cpp)
target_link_libraries(weather_location_tests PRIVATE ClavisWeatherCore Qt6::Core Qt6::Network Qt6::Test)
add_test(NAME weather_location_tests COMMAND weather_location_tests)

add_test(NAME search_catalog_contracts COMMAND ${Python3_EXECUTABLE} ${CLAVIS_SOURCE_ROOT}/tests/test_search_catalog.py)

qt_add_executable(desktop_files_tests desktop_files_test.cpp)
target_compile_definitions(desktop_files_tests PRIVATE
    CLAVIS_FD_FIXTURE_PATH="${CLAVIS_SOURCE_ROOT}/tests/fixtures/fake-fdfind"
)
target_include_directories(desktop_files_tests PRIVATE ${CLAVIS_SOURCE_ROOT}/core/plugin/files/src)
target_link_libraries(desktop_files_tests PRIVATE ClavisFiles Qt6::Core Qt6::Gui Qt6::Qml Qt6::Test)
add_test(NAME desktop_files_tests COMMAND desktop_files_tests)
set_tests_properties(desktop_files_tests PROPERTIES ENVIRONMENT "GIO_USE_VFS=local")

qt_add_executable(niri_icon_lookup_tests niri_icon_lookup_test.cpp)
target_link_libraries(niri_icon_lookup_tests PRIVATE ClavisNiriCore Qt6::Core Qt6::Test)
add_test(NAME niri_icon_lookup_tests COMMAND niri_icon_lookup_tests)

qt_add_executable(recording_client_tests recording_client_test.cpp)
target_include_directories(recording_client_tests PRIVATE ${CLAVIS_SOURCE_ROOT}/core/plugin/runtime/src)
target_link_libraries(recording_client_tests PRIVATE ClavisRuntime ClavisRuntimeCore Qt6::Core Qt6::Qml Qt6::Test)
add_dependencies(recording_client_tests clavis-recording clavis_recording_contract_test)
add_test(NAME recording_client_tests COMMAND recording_client_tests)
set_tests_properties(recording_client_tests PROPERTIES LABELS slow TIMEOUT 30
    ENVIRONMENT "CLAVIS_TEST_RECORDER=$<TARGET_FILE:clavis-recording>;CLAVIS_TEST_MEDIA=$<TARGET_FILE:clavis_recording_contract_test>")

qt_add_executable(process_quit_tests process_quit_test.cpp)
target_include_directories(process_quit_tests PRIVATE ${CLAVIS_SOURCE_ROOT}/core/plugin/runtime/src)
target_link_libraries(process_quit_tests PRIVATE ClavisRuntime Qt6::Core Qt6::Test)
add_test(NAME process_quit_tests COMMAND process_quit_tests)

foreach(feature IN ITEMS shell_logging wired_devices installed_packages)
    qt_add_executable(${feature}_tests ${feature}_test.cpp)
    target_include_directories(${feature}_tests PRIVATE ${CLAVIS_SOURCE_ROOT}/core/plugin/runtime/src)
    target_link_libraries(${feature}_tests PRIVATE ClavisRuntime Qt6::Qml Qt6::Test)
    add_test(NAME ${feature}_tests COMMAND ${feature}_tests)
    set_tests_properties(${feature}_tests PROPERTIES LABELS fast)
endforeach()

qt_add_executable(wifi_hotspot_tests wifi_hotspot_test.cpp)
target_include_directories(wifi_hotspot_tests PRIVATE ${CLAVIS_SOURCE_ROOT}/core/plugin/runtime/src)
target_link_libraries(wifi_hotspot_tests PRIVATE ClavisRuntime Qt6::Qml Qt6::DBus Qt6::Test)
find_program(DBUS_RUN_SESSION dbus-run-session REQUIRED)
# Set both bus addresses before Qt or libdbus can cache their default connections.
add_test(NAME wifi_hotspot_tests COMMAND ${DBUS_RUN_SESSION} -- ${BASH_EXECUTABLE} -c
    [=[export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"; exec "$1"]=]
    clavis-hotspot-test $<TARGET_FILE:wifi_hotspot_tests>)
set_tests_properties(wifi_hotspot_tests PROPERTIES LABELS slow TIMEOUT 90)

# Group by execution cost, not by framework or test pyramid level.
set_tests_properties(
    mcu_color_tests icon_theme_controller_tests qml_unit_tests
    niri_workspace_deriver_tests audio_visual_analyzer_tests media_palette_tests
    clavis_paths_tests wallpaper_analyzer_tests weather_climate_normals_tests
    i18n_manager_tests recording_state_tests device_state_tests gamma_curve_tests
    window_preview_cache_tests weather_location_tests search_catalog_contracts
    niri_icon_lookup_tests
    PROPERTIES LABELS fast
)
set_tests_properties(
    theme_registry_tests
    lyrics_tests niri_config_contracts display_preview_contracts niri_ipc_async_tests
    niri_minimize_tests window_preview_protocol_tests release_contracts
    installer_contracts desktop_files_tests process_quit_tests
    PROPERTIES LABELS slow
)
