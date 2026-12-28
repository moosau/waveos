# Common contract for independently configured WaveOS application projects.
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# Each application's own QML module registers WindowShadow. Keep the implementation
# and the include path together so adding it does not require copying source files.
set(WAVEOS_WINDOW_SOURCES
    ${CMAKE_CURRENT_LIST_DIR}/window/WindowShadow.cpp
    ${CMAKE_CURRENT_LIST_DIR}/window/WindowShadow.h)
function(waveos_window target)
    target_include_directories(${target} PRIVATE ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/window)
endfunction()
