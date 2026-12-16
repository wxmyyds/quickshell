add_executable(clavis-keyboard main.cpp keyboardleds.cpp)
target_compile_features(clavis-keyboard PRIVATE cxx_std_20)
target_link_libraries(clavis-keyboard PRIVATE Qt6::Core PkgConfig::Udev)
set_target_properties(clavis-keyboard PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
)
install(TARGETS clavis-keyboard RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")

if(BUILD_TESTING)
    add_executable(keyboard_leds_tests keyboardleds_test.cpp keyboardleds.cpp)
    target_compile_features(keyboard_leds_tests PRIVATE cxx_std_20)
    target_link_libraries(keyboard_leds_tests PRIVATE Qt6::Core)
    add_test(NAME keyboard_leds_tests COMMAND keyboard_leds_tests)
    set_tests_properties(keyboard_leds_tests PROPERTIES LABELS fast)
endif()
