cmake_minimum_required(VERSION 3.16)
project(bootc-image-switcher VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2)

qt_add_executable(bootc-image-switcher src/main.cpp)
qt_add_resources(bootc-image-switcher "qml"
    PREFIX "/"
    FILES qml/Main.qml qml/ImageCard.qml qml/Tag.qml qml/Btn.qml qml/Choice.qml qml/ProgressLine.qml qml/SlideLogo.qml)
# translations (tools/i18n.sh): the compiled .qm files, built in as :/i18n/slide_<lang>.qm
file(GLOB SLIDE_QM "${CMAKE_CURRENT_SOURCE_DIR}/i18n/*.qm")
if(SLIDE_QM)
    qt_add_resources(bootc-image-switcher "i18n" PREFIX "/i18n" BASE "${CMAKE_CURRENT_SOURCE_DIR}/i18n" FILES ${SLIDE_QM})
endif()
target_compile_definitions(bootc-image-switcher PRIVATE
    BIS_LIBEXEC="${CMAKE_INSTALL_PREFIX}/libexec/bootc-image-switcher")
target_link_libraries(bootc-image-switcher PRIVATE
    Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS bootc-image-switcher RUNTIME DESTINATION bin)
install(PROGRAMS libexec/backend libexec/helper DESTINATION libexec/bootc-image-switcher)
install(FILES libexec/bis_common.py DESTINATION libexec/bootc-image-switcher)
install(FILES data/io.github.markuspeter.bootcimageswitcher.policy DESTINATION share/polkit-1/actions)
install(FILES data/io.github.markuspeter.BootcImageSwitcher.desktop DESTINATION share/applications)
install(FILES data/io.github.markuspeter.BootcImageSwitcher.svg DESTINATION share/icons/hicolor/scalable/apps)
install(FILES data/bootc-image-switcher-expire.service data/bootc-image-switcher-expire.timer
        DESTINATION lib/systemd/system)
