cmake_minimum_required(VERSION 3.24)
project(servicecore VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Qml DBus Network)
find_package(PkgConfig REQUIRED)
pkg_check_modules(UDEV REQUIRED IMPORTED_TARGET libudev)

qt_policy(SET QTP0001 NEW)

qt_add_qml_module(servicecore
    URI servicecore
    VERSION 1.0
    OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/servicecore"
    SOURCES
        src/sysfs_utils.h
        src/sysfs_utils.cpp
        src/system_monitor_backend.h
        src/system_monitor_backend.cpp
        src/power_backend.h
        src/power_backend.cpp
        src/network_backend.h
        src/network_backend.cpp
        src/emoji_table.h
        src/launcher_search_backend.h
        src/launcher_search_backend.cpp
        src/paths_backend.h
        src/paths_backend.cpp
        src/status_icons_backend.h
        src/status_icons_backend.cpp
        src/calculator_backend.h
        src/calculator_backend.cpp
        src/system_actions_backend.h
        src/system_actions_backend.cpp
        src/app_search_backend.h
        src/app_search_backend.cpp
        src/launcher_router_backend.h
        src/launcher_router_backend.cpp
        src/hypr_ipc_backend.h
        src/hypr_ipc_backend.cpp
        src/theme_token_backend.h
        src/theme_token_backend.cpp
)

target_include_directories(servicecore PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_compile_options(servicecore PRIVATE -O2 -Wall -Wextra -Wpedantic)

target_link_libraries(servicecore PRIVATE
    Qt6::Core
    Qt6::Qml
    Qt6::DBus
    Qt6::Network
    PkgConfig::UDEV
)

set_target_properties(servicecoreplugin PROPERTIES
    BUILD_RPATH "$ORIGIN"
    INSTALL_RPATH "$ORIGIN"
    BUILD_WITH_INSTALL_RPATH ON
)

install(TARGETS servicecore
    LIBRARY DESTINATION "servicecore"
)
install(DIRECTORY "${CMAKE_BINARY_DIR}/qml/servicecore/"
    DESTINATION "servicecore"
)
