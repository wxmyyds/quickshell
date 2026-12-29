pkg_check_modules(FFTW3 REQUIRED IMPORTED_TARGET fftw3)

add_library(clavis_cavacore STATIC cavacore.c cavacore.h)
set_target_properties(clavis_cavacore PROPERTIES
    AUTOMOC OFF
    C_VISIBILITY_PRESET hidden
    POSITION_INDEPENDENT_CODE ON
)
target_include_directories(clavis_cavacore PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(clavis_cavacore PUBLIC PkgConfig::FFTW3 PRIVATE m)
