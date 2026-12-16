qt_add_executable(clavis-niri-config
    main.cpp
    config.h
    graph.cpp
    transaction.cpp
    status.cpp
    kdl.cpp
    fragments.cpp
    outputs.cpp
    preview.cpp
)
target_compile_features(clavis-niri-config PRIVATE cxx_std_20)
target_link_libraries(clavis-niri-config PRIVATE Qt6::Core Qt6::Network PkgConfig::XkbCommon)
qt_add_resources(clavis-niri-config "niri_actions"
    PREFIX "/"
    BASE "${CLAVIS_SOURCE_ROOT}/scripts/system"
    FILES "${CLAVIS_SOURCE_ROOT}/scripts/system/niri-actions.json"
)
set_target_properties(clavis-niri-config PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
)
install(TARGETS clavis-niri-config RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
