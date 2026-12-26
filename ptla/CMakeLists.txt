cmake_minimum_required(VERSION 3.16)
project(ptla VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2)

qt_add_executable(ptla src/main.cpp src/icontint.cpp src/icontint.h)
qt_add_resources(ptla "qml"
    PREFIX "/"
    FILES qml/Main.qml qml/AppCard.qml qml/Btn.qml qml/Tag.qml qml/IconsPage.qml)
# translations (tools/i18n.sh): the compiled .qm files, built in as :/i18n/ptla_<lang>.qm
file(GLOB PTLA_QM "${CMAKE_CURRENT_SOURCE_DIR}/i18n/*.qm")
if(PTLA_QM)
    qt_add_resources(ptla "i18n" PREFIX "/i18n" BASE "${CMAKE_CURRENT_SOURCE_DIR}/i18n" FILES ${PTLA_QM})
endif()
target_compile_definitions(ptla PRIVATE
    PTLA_LIBEXEC="${CMAKE_INSTALL_PREFIX}/libexec/ptla")
target_link_libraries(ptla PRIVATE
    Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS ptla RUNTIME DESTINATION bin)
install(PROGRAMS libexec/backend DESTINATION libexec/ptla)
install(FILES libexec/ways.py DESTINATION libexec/ptla)
install(FILES catalogue/pages.json DESTINATION share/ptla/catalogue)
file(GLOB PTLA_CATALOGUE_I18N "${CMAKE_CURRENT_SOURCE_DIR}/catalogue/i18n/*.json")   # the catalogue in other languages
install(FILES ${PTLA_CATALOGUE_I18N} DESTINATION share/ptla/catalogue/i18n)
# the apps' real icons (monthly, ptla/tools/fetch-icons.py) + where each comes from and its licence
install(DIRECTORY icons/ DESTINATION share/ptla/icons FILES_MATCHING PATTERN "*.svg" PATTERN "*.png"
        PATTERN "SOURCES.json" PATTERN "README.md")
install(FILES data/logo/ptla-logo-template.svg DESTINATION share/ptla/data/logo)
install(FILES data/io.github.markuspeter.PTLA.desktop DESTINATION share/applications)
install(FILES data/io.github.markuspeter.PTLA.svg DESTINATION share/icons/hicolor/scalable/apps)
# opens by itself once, at the first login (ptla --first-login exits when the welcome was seen)
install(FILES data/ptla-first-login.desktop DESTINATION /etc/xdg/autostart)
install(FILES data/ptla-retint.desktop DESTINATION /etc/xdg/autostart)
