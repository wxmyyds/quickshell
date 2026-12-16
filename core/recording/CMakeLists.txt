include(GNUInstallDirs)

add_executable(clavis-recording
    main.cpp
    session.cpp
    process.cpp
    media.cpp
    watch.cpp
)
target_compile_features(clavis-recording PRIVATE cxx_std_20)
target_link_libraries(clavis-recording PRIVATE Qt6::Core)
set_target_properties(clavis-recording PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
install(TARGETS clavis-recording RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")

if(BUILD_TESTING)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    add_executable(clavis_recording_contract_test tests/contract_test.cpp)
    target_compile_features(clavis_recording_contract_test PRIVATE cxx_std_20)
    target_link_libraries(clavis_recording_contract_test PRIVATE Qt6::Core Qt6::Test)
    add_dependencies(clavis_recording_contract_test clavis-recording)
    add_test(NAME clavis_recording_contract COMMAND clavis_recording_contract_test)
    set_tests_properties(clavis_recording_contract PROPERTIES
        ENVIRONMENT "CLAVIS_TEST_RECORDER=$<TARGET_FILE:clavis-recording>" LABELS slow TIMEOUT 90)
endif()
