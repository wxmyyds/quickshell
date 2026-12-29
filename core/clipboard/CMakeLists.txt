include(GNUInstallDirs)
find_package(Qt6 REQUIRED COMPONENTS Core Network)

add_executable(clavis-clipboard
    main.cpp clipboard.h config.cpp process.cpp capture.cpp payload.cpp)
target_compile_features(clavis-clipboard PRIVATE cxx_std_20)
target_link_libraries(clavis-clipboard PRIVATE ClavisNiriCore Qt6::Core Qt6::Network)
set_target_properties(clavis-clipboard PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
install(TARGETS clavis-clipboard RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")

if(BUILD_TESTING)
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    add_test(NAME clipboard_contract
        COMMAND "${Python3_EXECUTABLE}" -I -B "${CMAKE_CURRENT_SOURCE_DIR}/contract.py"
                "$<TARGET_FILE:clavis-clipboard>")
    set_tests_properties(clipboard_contract PROPERTIES LABELS slow TIMEOUT 60)
endif()
