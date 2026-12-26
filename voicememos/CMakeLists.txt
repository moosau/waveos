cmake_minimum_required(VERSION 3.21)
project(waveos-voicememos VERSION 1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# The interface is QML on WaveOS.Design, loaded from Qt's QML import path. Recording,
# decoding and playing are Qt Multimedia's (qt6-multimedia-dev; its FFmpeg backend encodes
# the AAC). Noise cancellation is RNNoise, vendored in third_party (see its README), run in
# a worker as the recording is saved.
find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui DBus Multimedia Qml Quick QuickControls2 Widgets Concurrent)
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.8)

add_library(waveos_rnnoise STATIC
    third_party/rnnoise/src/denoise.c
    third_party/rnnoise/src/kiss_fft.c
    third_party/rnnoise/src/celt_lpc.c
    third_party/rnnoise/src/pitch.c
    third_party/rnnoise/src/rnn.c
    third_party/rnnoise/src/rnn_data.c
)
target_include_directories(waveos_rnnoise PUBLIC third_party/rnnoise/include PRIVATE third_party/rnnoise/src)
if(UNIX)
    target_link_libraries(waveos_rnnoise PRIVATE m)
endif()

qt_add_executable(waveos-voicememos
    src/main.cpp
)
target_include_directories(waveos-voicememos PRIVATE src)

set_source_files_properties(qml/Look.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(waveos-voicememos
    URI WaveOSVoiceMemos
    VERSION 1.0
    DEPENDENCIES
        WaveOS.Design
    SOURCES
        src/VoiceMemos.cpp
        src/VoiceMemos.h
        src/NoiseSuppressor.cpp
        src/NoiseSuppressor.h
        src/WindowShadow.cpp
        src/WindowShadow.h
    QML_FILES
        qml/Main.qml
        qml/Look.qml
        qml/AppMenuBar.qml
        qml/Waveform.qml
        qml/Overview.qml
        qml/RecordingView.qml
    RESOURCES
        icons/play.svg
        icons/pause.svg
        icons/back15.svg
        icons/forward15.svg
        icons/trim.svg
        icons/trash.svg
        icons/star.svg
        icons/star-fill.svg
        icons/waveform.svg
        icons/recents.svg
        icons/sidebar.svg
        icons/share.svg
)

target_link_libraries(waveos-voicememos PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Multimedia Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets
    Qt6::Concurrent KF6::WindowSystem waveos_rnnoise)

install(TARGETS waveos-voicememos RUNTIME DESTINATION bin)
install(FILES org.waveos.VoiceMemos.desktop DESTINATION share/applications)
