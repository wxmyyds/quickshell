# M3Shapes is built into Clavis so the QML import is available without an
# external runtime package. The source snapshot is documented in README.md.
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick ShaderTools)

qt_add_library(ClavisM3Shapes SHARED)

set_target_properties(ClavisM3Shapes PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CLAVIS_QML_BUILD_DIR}/Clavis/M3Shapes"
)

qt_add_qml_module(ClavisM3Shapes
    URI Clavis.M3Shapes
    VERSION 1.0
    SOURCES
        include/m3shapes/core/point.hpp
        include/m3shapes/core/utils.hpp
        include/m3shapes/core/cornerrounding.hpp
        include/m3shapes/core/cubic.hpp
        src/core/cubic.cpp
        include/m3shapes/core/feature.hpp
        src/core/feature.cpp
        include/m3shapes/core/roundedpolygon.hpp
        src/core/roundedpolygon.cpp
        include/m3shapes/morph/floatmapping.hpp
        src/morph/floatmapping.cpp
        include/m3shapes/morph/polygonmeasure.hpp
        src/morph/polygonmeasure.cpp
        include/m3shapes/morph/featuremapping.hpp
        src/morph/featuremapping.cpp
        include/m3shapes/morph/morph.hpp
        src/morph/morph.cpp
        include/m3shapes/shapes/shapes.hpp
        src/shapes/shapes.cpp
        include/m3shapes/shapes/materialshapes.hpp
        src/shapes/materialshapes.cpp
        include/m3shapes/qml/materialshapeitem.hpp
        src/qml/materialshapeitem.cpp
        include/m3shapes/qml/smoothshapematerial.hpp
        src/qml/smoothshapematerial.cpp
    OUTPUT_DIRECTORY "${CLAVIS_QML_BUILD_DIR}/Clavis/M3Shapes"
)

qt_add_shaders(ClavisM3Shapes "m3shapes_shaders"
    PREFIX "/m3shapes"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    FILES
        src/shaders/smoothshape.vert
        src/shaders/smoothshape.frag
)

target_compile_features(ClavisM3Shapes PRIVATE cxx_std_20)
target_include_directories(ClavisM3Shapes SYSTEM PUBLIC
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
)
target_include_directories(ClavisM3Shapes PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/include/m3shapes/qml"
)
target_link_libraries(ClavisM3Shapes PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
)
