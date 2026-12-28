cmake_minimum_required(VERSION 3.21)
project(waveos-design VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# RectangularShadow, which draws a control's shadow, came with Qt 6.9.
find_package(Qt6 6.9 REQUIRED COMPONENTS Core Gui Qml Quick ShaderTools)
# The system's appearance and accent colour are read from KDE's settings.
find_package(KF6Config REQUIRED)
qt_standard_project_setup(REQUIRES 6.9)

# The module is laid out in the build tree as it is installed, a WaveOS/Design folder in a
# QML import path, so that the gallery built beside it finds it there too.
set(QT_QML_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml)

# WaveOS.Design: the tokens, generated from the design kit by tokens/build.py, and the controls
# drawn with them. One plugin, loaded by any program that imports the module; nothing
# links to it.
set_source_files_properties(Tokens.qml ShellSettings.qml WindowMetrics.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# Centralized WaveOS motion tokens (durations, OutCubic/OutQuart curves, reducedMotion).
set_source_files_properties(Motion.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# The pieces controls are made of, not for use on their own: each takes a look table of
# Tokens. (FocusRing, Glyph, SymbolIcon, KitShadow and WindowMover are public, for
# programs that draw controls or chrome of their own.)
set_source_files_properties(Bezel.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
qt_add_qml_module(waveosdesign
    URI WaveOS.Design
    VERSION 1.0
    PLUGIN_TARGET waveosdesign
    SOURCES
        src/Design.cpp
        src/Design.h
        ../appearance/Appearance.cpp
        ../appearance/Appearance.h
    QML_FILES
        Tokens.qml
        ShellSettings.qml
        WindowMetrics.qml
        Motion.qml
        Palette.qml
        Metrics.qml
        Bezel.qml
        FocusRing.qml
        ActionArea.qml
        PushButton.qml
        Switch.qml
        CheckBox.qml
        RadioButton.qml
)
# The GPU Liquid Glass fragment shader the GlassShaderFace draws with.
qt6_add_shaders(waveosdesign "waveosdesign_shaders"
    PREFIX "/qt/qml/WaveOS/Design"
    FILES
        shaders/liquid_glass.frag
)

target_include_directories(waveosdesign PRIVATE src ../appearance)
target_link_libraries(waveosdesign PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick KF6::ConfigCore)
# The programs that load the plugin have their own copy of Appearance; keeping every
# symbol of the plugin to itself means neither copy is taken for the other.
set_target_properties(waveosdesign PROPERTIES CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN ON)

# A window of every control in every state, size and appearance, to set beside the kit.
qt_add_executable(waveos-design-gallery gallery/main.cpp)
qt_add_qml_module(waveos-design-gallery
    URI WaveOSDesignGallery
    VERSION 1.0
    QML_FILES
        gallery/Gallery.qml
)
target_link_libraries(waveos-design-gallery PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick)
# It loads the module rather than linking to it, but its QML is compiled against the
# module's types, which have to be there first.
add_dependencies(waveos-design-gallery waveosdesign)

# ---- containers -------------------------------------------------------------------------
# Menus, popovers, tool tips, alerts, sheets, notifications, window chrome and toolbars,
# sidebars, lists, forms, and the Liquid Wave they are made of. The glass's blur is asked
# of KWin (KWindowEffects); its three C++ items came from the shell (src/Glass.*).
find_package(KF6WindowSystem REQUIRED)
target_sources(waveosdesign PRIVATE src/Glass.cpp src/Glass.h)
# WaveOS's continuous corners, which the glass and SquircleRect (Rectangle with them) share.
target_sources(waveosdesign PRIVATE src/Squircle.h src/SquircleRect.cpp src/SquircleRect.h)
# The program's own icon, which an alert shows when it is given none (AppIcon).
target_sources(waveosdesign PRIVATE src/AppIcon.cpp src/AppIcon.h)
target_link_libraries(waveosdesign PRIVATE KF6::WindowSystem)
set_source_files_properties(AlertButton.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
qt_target_qml_sources(waveosdesign
    QML_FILES
        KitShadow.qml
        SymbolIcon.qml
        LiquidWave.qml
        GlassShaderFace.qml
        MenuBackground.qml
        Menu.qml
        MenuItem.qml
        MenuHeader.qml
        MenuSeparator.qml
        Popover.qml
        ToolTip.qml
        AlertButton.qml
        Alert.qml
        Sheet.qml
        Notification.qml
        WindowControls.qml
        WindowMover.qml
        WindowTitle.qml
        TitleBar.qml
        Toolbar.qml
        ToolbarButton.qml
        ToolbarGroup.qml
        UtilityPanel.qml
        SidebarPanel.qml
        SidebarToggle.qml
        SidebarResizeHandle.qml
        WindowBackground.qml
        WindowFrame.qml
        SidebarItem.qml
        SidebarSectionHeader.qml
        SidebarDisclosure.qml
        GlassButton.qml
        ChoiceButton.qml
        DateField.qml
        ResizeEdges.qml
        ListItem.qml
        ColumnHeader.qml
        GroupTitle.qml
        AccessoryIcon.qml
        LeadingAccessory.qml
        TrailingAccessory.qml
        GroupBox.qml
        FormSection.qml
        FormRow.qml
)
qt_target_qml_sources(waveos-design-gallery
    QML_FILES
        gallery/ContainersPage.qml
        gallery/FormPage.qml
)
# ---- end of containers -------------------------------------------------------------------

# ---- controls (second set) ---------------------------------------------------------------
# Pop-up and pull-down buttons, combo box, text and search fields, steppers, segmented
# controls, sliders and the dial, progress bars and circles, scroll bars, disclosure
# controls, the help button and the colour well.
set_source_files_properties(FieldBezel.qml ControlGlass.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
qt_target_qml_sources(waveosdesign
    QML_FILES
        Glyph.qml
        FieldBezel.qml
        ControlGlass.qml
        PopUpButton.qml
        PullDownButton.qml
        ComboBox.qml
        TextField.qml
        SearchField.qml
        Stepper.qml
        SegmentedControl.qml
        Slider.qml
        CenterBiasedSlider.qml
        Dial.qml
        ProgressBar.qml
        ProgressCircle.qml
        ScrollBar.qml
        DisclosureButton.qml
        DisclosureTriangle.qml
        HelpButton.qml
        ColorWell.qml
)
qt_target_qml_sources(waveos-design-gallery
    QML_FILES
        gallery/ControlsPage.qml
)
# ---- end of controls (second set) --------------------------------------------------------

# Where Qt looks for QML modules (lib/<arch>/qt6/qml under /usr on Ubuntu).
if(NOT QT6_INSTALL_QML)
    message(FATAL_ERROR "Qt does not say where its QML modules are installed (QT6_INSTALL_QML)")
endif()
set(module_dir ${QT6_INSTALL_QML}/WaveOS/Design)
install(TARGETS waveosdesign LIBRARY DESTINATION ${module_dir})
# The QML files are inside the plugin; the qmldir says so.
install(FILES
    ${QT_QML_OUTPUT_DIRECTORY}/WaveOS/Design/qmldir
    ${QT_QML_OUTPUT_DIRECTORY}/WaveOS/Design/waveosdesign.qmltypes
    DESTINATION ${module_dir})
# For C++ that wants the same values: the Qt widget style, say.
install(FILES tokens.h DESTINATION include/waveos/design)
install(TARGETS waveos-design-gallery RUNTIME DESTINATION bin)
