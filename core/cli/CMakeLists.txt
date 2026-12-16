qt_add_executable(clavis-ctl main.cpp)
target_include_directories(clavis-ctl PRIVATE "${CMAKE_BINARY_DIR}/generated" ../plugin/files/src)
target_link_libraries(clavis-ctl PRIVATE ClavisFiles Qt6::Core Qt6::Qml)
get_filename_component(clavis_module_root "${CLAVIS_QML_INSTALL_DIR}" ABSOLUTE BASE_DIR "${CMAKE_INSTALL_PREFIX}")
file(RELATIVE_PATH clavis_files_path "${CMAKE_INSTALL_FULL_BINDIR}" "${clavis_module_root}/Clavis/Files")
set_target_properties(clavis-ctl PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
    INSTALL_RPATH "$ORIGIN/${clavis_files_path}")
install(TARGETS clavis-ctl RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
# Preserve installed user bindings without a second implementation or a Python launcher.
file(CREATE_LINK clavis-ctl "${CMAKE_CURRENT_BINARY_DIR}/key" SYMBOLIC)
install(PROGRAMS "${CMAKE_CURRENT_BINARY_DIR}/key" DESTINATION "${CMAKE_INSTALL_BINDIR}")
if(BUILD_TESTING)
    add_test(NAME clavis_cli_contracts COMMAND bash "${CLAVIS_SOURCE_ROOT}/tests/clavis_cli.sh" "$<TARGET_FILE:clavis-ctl>")
    set_tests_properties(clavis_cli_contracts PROPERTIES LABELS fast TIMEOUT 20)
endif()
