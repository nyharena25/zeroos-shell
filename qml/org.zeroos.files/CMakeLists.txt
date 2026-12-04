# org.zeroos.files: the shell's access to the agenda and tasks files (ZeroOS zeroos-files.md v1,
# OS-235 to OS-237). One shared library holds the two singletons and is the QML plugin; the unit
# tests link it directly.
cmake_minimum_required(VERSION 3.24)
project(zeroos_files VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Qml Test)
find_package(KF6CalendarCore 6.0 REQUIRED)

# Where `cmake --install` puts the module; the image passes its system QML folder.
set(ZEROOS_QML_DIR "lib64/qt6/qml" CACHE STRING "QML import folder, relative to the install prefix")

qt_standard_project_setup(REQUIRES 6.6)

# One shared library is both the backing library and the plugin Plasma loads; the unit tests
# link the same library.
qt_add_library(zeroosfiles SHARED)
qt_add_qml_module(zeroosfiles
    URI org.zeroos.files
    VERSION 1.0
    PLUGIN_TARGET zeroosfiles
    OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/org/zeroos/files"
    SOURCES
        src/paths.h src/paths.cpp
        src/agenda.h src/agenda.cpp
        src/tasks.h src/tasks.cpp
        src/health.h src/health.cpp
)
target_include_directories(zeroosfiles PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_link_libraries(zeroosfiles PUBLIC Qt6::Core Qt6::Qml PRIVATE KF6::CalendarCore)
target_compile_options(zeroosfiles PRIVATE -Wall -Wextra -Werror)

install(TARGETS zeroosfiles LIBRARY DESTINATION "${ZEROOS_QML_DIR}/org/zeroos/files")
install(FILES "${CMAKE_BINARY_DIR}/qml/org/zeroos/files/qmldir"
        DESTINATION "${ZEROOS_QML_DIR}/org/zeroos/files")

enable_testing()
foreach(name tst_agenda tst_tasks)
    qt_add_executable(${name} tests/${name}.cpp)
    target_include_directories(${name} PRIVATE src)
    target_link_libraries(${name} PRIVATE zeroosfiles Qt6::Test KF6::CalendarCore)
    add_test(NAME ${name} COMMAND ${name})
endforeach()

# The health test builds its own copy of the Health part with the fixed path pointing into the
# build folder (zeroos-files.md section 17); the shipped module keeps /run/zeroos/health.json.
qt_add_executable(tst_health tests/tst_health.cpp src/health.cpp src/paths.cpp)
target_include_directories(tst_health PRIVATE src)
target_compile_definitions(tst_health PRIVATE ZEROOS_HEALTH_PATH="${CMAKE_CURRENT_BINARY_DIR}/health-test.json")
target_link_libraries(tst_health PRIVATE Qt6::Core Qt6::Qml Qt6::Test)
add_test(NAME tst_health COMMAND tst_health)
