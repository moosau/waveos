# WaveOS's way to Evolution Data Server, shared by Calendar, Contacts and Reminders:
#   include(${CMAKE_CURRENT_SOURCE_DIR}/../shared/pim/pim.cmake)
#   waveos_pim(<target>)
# compiles the sources into the target (its QML types into the target's QML module, given
# as `PIM_QML_SOURCES` to qt_add_qml_module) and links GLib, whose headers are installed;
# EDS itself is loaded at run time (Eds.cpp).
find_package(PkgConfig REQUIRED)
pkg_check_modules(WAVEOS_GLIB REQUIRED IMPORTED_TARGET glib-2.0 gobject-2.0 gio-2.0)

set(PIM_DIR ${CMAKE_CURRENT_LIST_DIR})
set(PIM_SOURCES
    ${PIM_DIR}/Eds.cpp
    ${PIM_DIR}/Eds.h
    ${PIM_DIR}/ContentLines.cpp
    ${PIM_DIR}/ContentLines.h
)
set(PIM_QML_SOURCES
    ${PIM_DIR}/PimSources.cpp
    ${PIM_DIR}/PimSources.h
    ${PIM_DIR}/PimCalendar.cpp
    ${PIM_DIR}/PimCalendar.h
    ${PIM_DIR}/PimContacts.cpp
    ${PIM_DIR}/PimContacts.h
    ${PIM_DIR}/Holidays.cpp
    ${PIM_DIR}/Holidays.h
)

function(waveos_pim target)
    target_sources(${target} PRIVATE ${PIM_SOURCES})
    target_include_directories(${target} PRIVATE ${PIM_DIR})
    # GLib's signals call back into C++ through G_CALLBACK; Qt's `signals` keyword would
    # clash with GLib's headers.
    target_compile_definitions(${target} PRIVATE QT_NO_KEYWORDS)
    target_link_libraries(${target} PRIVATE PkgConfig::WAVEOS_GLIB ${CMAKE_DL_LIBS})
endfunction()
