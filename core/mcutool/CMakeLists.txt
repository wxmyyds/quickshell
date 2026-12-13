set(CLAVIS_MCU_SOURCE_ROOT "${CLAVIS_SOURCE_ROOT}/third-party/material-color-utilities")
add_subdirectory("${CLAVIS_MCU_SOURCE_ROOT}" "${CMAKE_CURRENT_BINARY_DIR}/mcu")

add_executable(clavis-mcu
    src/main.cpp
    src/mcutool.cpp
)

target_link_libraries(clavis-mcu PRIVATE
    cirrus_mcu
    Qt6::Core
    Qt6::Gui
)

set_target_properties(clavis-mcu PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
)

install(TARGETS clavis-mcu
    RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
)
