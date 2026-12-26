qt_add_library(waveos-prefs STATIC
    src/waveosprefs.h
    src/waveosprefs.cpp
)
set_target_properties(waveos-prefs PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_include_directories(waveos-prefs PUBLIC src)
target_link_libraries(waveos-prefs PUBLIC Qt6::Core)
add_library(WaveOS::Prefs ALIAS waveos-prefs)
