cmake_minimum_required(VERSION 3.16)
project(app-plug VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
set(PLUG_QT 6.6 CACHE STRING "the logo (Shape.CurveRenderer) needs Qt 6.6 where the window runs; an older one can still build it")
find_package(Qt6 ${PLUG_QT} REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2)

# the engine (Rust; needs cargo, sqlite-devel and dbus-devel; the libraries are pinned with checksums in Cargo.lock)
set(PLUGD "${CMAKE_CURRENT_BINARY_DIR}/engine/release/plugd")
add_custom_target(plugd ALL
    COMMAND cargo build --release --locked --manifest-path "${CMAKE_CURRENT_SOURCE_DIR}/engine/Cargo.toml" --target-dir "${CMAKE_CURRENT_BINARY_DIR}/engine"
    BYPRODUCTS "${PLUGD}" USES_TERMINAL)

# the window
qt_add_executable(window src/main.cpp)
qt_add_resources(window "qml" PREFIX "/" FILES qml/Main.qml qml/PlugMark.qml qml/Btn.qml qml/Tag.qml)
file(GLOB PLUG_QM "${CMAKE_CURRENT_SOURCE_DIR}/i18n/*.qm")
if(PLUG_QM)
    qt_add_resources(window "i18n" PREFIX "/i18n" BASE "${CMAKE_CURRENT_SOURCE_DIR}/i18n" FILES ${PLUG_QM})
endif()
target_link_libraries(window PRIVATE Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS window RUNTIME DESTINATION libexec/app-plug)
install(PROGRAMS bin/app-plug DESTINATION bin)
install(PROGRAMS "${PLUGD}" DESTINATION libexec/app-plug)
install(FILES data/app-plug.service DESTINATION lib/systemd/system)
install(FILES data/io.github.markuspeter.Plug1.conf DESTINATION share/dbus-1/system.d)
install(FILES data/io.github.markuspeter.Plug.policy DESTINATION share/polkit-1/actions)
install(FILES data/config.toml DESTINATION share/app-plug)
install(FILES data/io.github.markuspeter.Plug.desktop DESTINATION share/applications)
install(FILES data/io.github.markuspeter.Plug.svg DESTINATION share/icons/hicolor/scalable/apps)
install(DIRECTORY plasmoid/org.avola.plug DESTINATION share/plasma/plasmoids)
