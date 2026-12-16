set(CMAKE_CXX_EXTENSIONS OFF)

add_library(clavis_sysmon_core STATIC
    src/sysmon/parsers.cpp
    src/sysmon/cache_helpers.cpp
    src/sysmon/collector_system.cpp
    src/sysmon/collector_devices.cpp
    src/sysmon/collector_processes.cpp
    src/sysmon/gpu/gpu_manager.cpp
    src/sysmon/gpu/drm_helpers.cpp
    src/sysmon/gpu/nvidia_nvml_provider.cpp
    src/sysmon/sampler.cpp
    src/sysmon/serialization.cpp
)
target_include_directories(clavis_sysmon_core PUBLIC src)
target_link_libraries(clavis_sysmon_core PUBLIC Qt6::Core PRIVATE ${CMAKE_DL_LIBS})
target_compile_definitions(clavis_sysmon_core PRIVATE
    CLAVIS_CPU_POWER_HELPER="${CMAKE_INSTALL_FULL_LIBDIR}/clavis/clavis-cpu-power"
)

qt_add_executable(clavis-sysmon src/main.cpp src/commands/sysmon_command.cpp)
target_link_libraries(clavis-sysmon PRIVATE clavis_sysmon_core)
set_target_properties(clavis-sysmon PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
install(TARGETS clavis-sysmon RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")

# Keep the optional RAPL reader independent of Qt and off PATH. Installation
# grants no privileges; inaccessible counters remain a partial sensor error.
add_executable(clavis-cpu-power src/cpu_power.cpp)
set_target_properties(clavis-cpu-power PROPERTIES
    AUTOMOC OFF AUTOUIC OFF AUTORCC OFF
    INSTALL_RPATH ""
)
install(TARGETS clavis-cpu-power RUNTIME DESTINATION "${CMAKE_INSTALL_LIBDIR}/clavis")

if(BUILD_TESTING)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    qt_add_executable(sysmon_core_tests tests/sysmon_core_test.cpp)
    target_link_libraries(sysmon_core_tests PRIVATE clavis_sysmon_core Qt6::Test)
    add_test(NAME sysmon_core_tests COMMAND sysmon_core_tests)

    qt_add_executable(sysmon_integration_tests tests/sysmon_integration_test.cpp)
    target_link_libraries(sysmon_integration_tests PRIVATE Qt6::Core Qt6::Test)
    target_compile_definitions(sysmon_integration_tests PRIVATE
        CLAVIS_SYSMON_EXECUTABLE="$<TARGET_FILE:clavis-sysmon>"
    )
    add_dependencies(sysmon_integration_tests clavis-sysmon)
    add_test(NAME sysmon_integration_tests COMMAND sysmon_integration_tests)
    set_tests_properties(sysmon_core_tests PROPERTIES LABELS fast)
    set_tests_properties(sysmon_integration_tests PROPERTIES LABELS slow TIMEOUT 60)
endif()
