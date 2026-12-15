import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    property var parentModal: null
    readonly property string pageTitle: qsTr("Wallpaper")
    property string selectedDesktopOutput: ""
    property string selectedOverviewOutput: ""
    readonly property var outputOptions: [
        {
            value: "",
            label: qsTr("Global")
        }
    ].concat(Quickshell.screens.map(screen => ({
        value: screen.name,
        label: screen.name
    })))
    readonly property string desktopOutput: PersonalizationConfig.perMonitorWallpaper ? selectedDesktopOutput :
                                                                                        ""
    readonly property string overviewOutput: PersonalizationConfig.overviewPerMonitorWallpaper
                                             ? selectedOverviewOutput : ""
    readonly property bool panoramaSelected: desktopFill.value === "panorama"
    readonly property bool sharedTransitionParametersEnabled: PersonalizationConfig.wallpaperTransitionType
                                                              !== "none"

    onOutputOptionsChanged: {
        if (!outputOptions.some(option => option.value === selectedDesktopOutput))
            selectedDesktopOutput = "";
        if (!outputOptions.some(option => option.value === selectedOverviewOutput))
            selectedOverviewOutput = "";
    }

    Component.onCompleted: WallpaperService.refreshOverviewBackdropRule()

    function closeChildWindows() {
        desktopSource.dismiss();
        overviewSource.dismiss();
        easingEditor.dismiss();
    }

    SettingsSearchAnchor {
        id: searchAnchor1
        target: desktopGroup
        declaration:
            '{"id":"wallpaper.section.current-wallpaper","route":"wallpaper","title":"Current wallpaper","context":"WallpaperPage","icon":"wallpaper","aliases":[]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor2
        target: transitionGroup
        declaration:
            '{"id":"wallpaper.section.transition","route":"wallpaper","title":"Transition","context":"WallpaperPage","icon":"wallpaper","aliases":[]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor3
        target: parallaxGroup
        declaration:
            '{"id":"wallpaper.section.parallax-effects","route":"wallpaper","title":"Parallax effects","context":"WallpaperPage","icon":"wallpaper","aliases":[]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor4
        target: overviewGroup
        declaration:
            '{"id":"wallpaper.section.overview-background","route":"wallpaper","title":"Overview background","context":"WallpaperPage","icon":"wallpaper","aliases":[]}'
    }

    SettingsListGroup {
        id: desktopGroup

        WallpaperSourceRow {
            id: desktopSource
            parentModal: root.parentModal
            output: root.desktopOutput
        }

        SettingsRow {
            Layout.fillWidth: true
            title: qsTr("Wallpaper folder")
            supportingText: PersonalizationConfig.wallpaperFolder
            interactive: true
            onClicked: desktopSource.chooseFolder()

            trailing: RowLayout {
                spacing: Metrics.spacingXS
                IconButton {
                    iconName: "skip_previous"
                    tooltipText: qsTr("Previous")
                    onClicked: WallpaperService.cyclePrevious()
                }
                IconButton {
                    iconName: "shuffle"
                    tooltipText: qsTr("Random")
                    onClicked: WallpaperService.cycleRandom()
                }
                IconButton {
                    iconName: "skip_next"
                    tooltipText: qsTr("Next")
                    onClicked: WallpaperService.cycleNext()
                }
            }
        }

        SettingsToggle {
            title: qsTr("Per-monitor wallpapers")
            checked: PersonalizationConfig.perMonitorWallpaper
            onToggled: value => PersonalizationConfig.setPerMonitorWallpaper(value)
        }

        CollapseArea {
            expanded: PersonalizationConfig.perMonitorWallpaper
            SettingsChoice {
                title: qsTr("Desktop wallpaper output")
                options: root.outputOptions
                value: root.desktopOutput
                placeholder: qsTr("Select output")
                onAccepted: value => root.selectedDesktopOutput = value
            }
        }

        SettingsChoice {
            id: desktopFill
            title: qsTr("Fill mode")
            options: PersonalizationConfig.desktopFillModes
            value: root.desktopOutput ? PersonalizationConfig.monitorFillMode(root.desktopOutput) :
                                        PersonalizationConfig.wallpaperFillMode
            onAccepted: value => WallpaperService.setWallpaperFillModeForScreen(root.desktopOutput, value)
        }
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: message.length > 0
        tone: "error"
        message: WallpaperService.lastDesktopError
    }

    SettingsListGroup {
        id: transitionGroup
        title: searchAnchor2.title

        SettingsChoice {
            title: qsTr("Transition type")
            options: PersonalizationConfig.transitionTypes
            value: PersonalizationConfig.wallpaperTransitionType
            onAccepted: value => WallpaperService.setWallpaperTransitionType(value)
        }

        SettingsSlider {
            title: qsTr("Transition duration (ms)")
            enabled: root.sharedTransitionParametersEnabled
            from: 0
            to: 5000
            stepSize: 50
            value: PersonalizationConfig.transitionDurationMs
            onMoved: value => WallpaperService.setTransitionDurationMs(Math.round(value))
        }
    }

    SettingsListGroup {
        title: qsTr("Easing curve")

        WallpaperEasingEditor {
            id: easingEditor
            parentModal: root.parentModal
            enabled: root.sharedTransitionParametersEnabled
        }
    }

    SettingsListGroup {
        id: parallaxGroup
        title: qsTr("Parallax")

        SettingsToggle {
            title: qsTr("Vertical parallax")
            checked: PersonalizationConfig.parallaxVerticalEnabled
            onToggled: value => PersonalizationConfig.setParallaxVerticalEnabled(value)
        }

        SettingsToggle {
            title: qsTr("Follow workspaces")
            supportingText: PersonalizationConfig.parallaxVerticalEnabled ? "" : qsTr(
                                                                                "Enable vertical parallax first.")
            enabled: PersonalizationConfig.parallaxVerticalEnabled
            checked: PersonalizationConfig.parallaxFollowWorkspaces
            onToggled: value => PersonalizationConfig.setParallaxFollowWorkspaces(value)
        }

        SettingsToggle {
            title: qsTr("Follow sidebars")
            checked: PersonalizationConfig.parallaxFollowSidebars
            onToggled: value => PersonalizationConfig.setParallaxFollowSidebars(value)
        }

        SettingsToggle {
            title: qsTr("Follow tiled-window focus")
            checked: PersonalizationConfig.parallaxFollowTiledColumns
            onToggled: value => PersonalizationConfig.setParallaxFollowTiledColumns(value)
        }

        SettingsToggle {
            title: qsTr("Floating window parallax")
            checked: PersonalizationConfig.parallaxFloatingWindowsEnabled
            onToggled: value => PersonalizationConfig.setParallaxFloatingWindowsEnabled(value)
        }

        SettingsSlider {
            title: qsTr("Wallpaper scale")
            enabled: !root.panoramaSelected
            from: 1
            to: 1.35
            stepSize: 0.01
            precision: 2
            value: root.panoramaSelected ? 1 : PersonalizationConfig.parallaxPreferredScale
            onMoved: value => PersonalizationConfig.setParallaxPreferredScale(value)
        }

        SettingsSlider {
            title: qsTr("Horizontal travel columns")
            from: 2
            to: 12
            stepSize: 1
            value: PersonalizationConfig.parallaxTiledColumnSpan
            onMoved: value => PersonalizationConfig.setParallaxTiledColumnSpan(Math.round(value))
        }
    }

    SettingsListGroup {
        id: overviewGroup
        title: qsTr("Overview")

        NiriSetupPrompt {
            Layout.fillWidth: true
            title: qsTr("Overview integration")
            description: qsTr(
                             "Create or connect backdrop rules and make the global workspace background transparent.")
            integrationState: NiriConfigService.state("layer-rules")
            busy: NiriConfigService.busy && NiriConfigService.activeFeature === "layer-rules"
            blocked: NiriConfigService.busy
            error: NiriConfigService.error
            onSetupRequested: NiriConfigService.setup("layer-rules")
        }

        InlineStatusBanner {
            Layout.fillWidth: true
            visible: NiriConfigService.snapshot.overviewSatisfied === true && !NiriConfigService.ready(
                         "layer-rules")
            message: qsTr("Overview is already configured outside Clavis")
        }

        SettingsToggle {
            title: qsTr("Enable background")
            checked: PersonalizationConfig.overviewEnabled
            onToggled: value => PersonalizationConfig.setOverviewEnabled(value)
        }

        SettingsToggle {
            title: qsTr("Use desktop wallpaper")
            checked: PersonalizationConfig.overviewUseDesktopWallpaper
            onToggled: value => PersonalizationConfig.setOverviewUseDesktopWallpaper(value)
        }

        WallpaperSourceRow {
            id: overviewSource
            overview: true
            parentModal: root.parentModal
            output: root.overviewOutput
        }

        SettingsToggle {
            title: qsTr("Per-monitor wallpapers")
            checked: PersonalizationConfig.overviewPerMonitorWallpaper
            onToggled: value => PersonalizationConfig.setOverviewPerMonitorWallpaper(value)
        }

        CollapseArea {
            expanded: PersonalizationConfig.overviewPerMonitorWallpaper
            SettingsChoice {
                title: qsTr("Overview wallpaper output")
                options: root.outputOptions
                value: root.overviewOutput
                placeholder: qsTr("Select output")
                onAccepted: value => root.selectedOverviewOutput = value
            }
        }

        SettingsChoice {
            title: qsTr("Fill mode")
            options: PersonalizationConfig.fillModes
            value: root.overviewOutput ? PersonalizationConfig.overviewMonitorFillMode(root.overviewOutput) :
                                         PersonalizationConfig.overviewWallpaperFillMode
            onAccepted: value => WallpaperService.setOverviewFillModeForScreen(root.overviewOutput, value)
        }

        SettingsChoice {
            title: qsTr("Transition type")
            options: PersonalizationConfig.transitionTypes
            value: PersonalizationConfig.overviewTransitionType
            onAccepted: value => PersonalizationConfig.setOverviewTransitionType(value)
        }

        SettingsSlider {
            title: qsTr("Blur")
            enabled: PersonalizationConfig.overviewEnabled
            from: 0
            to: 100
            stepSize: 1
            value: PersonalizationConfig.overviewBlurRadius
            onMoved: value => PersonalizationConfig.setOverviewBlurRadius(value)
        }

        SettingsSlider {
            title: qsTr("Dim")
            enabled: PersonalizationConfig.overviewEnabled
            from: 0
            to: 1
            stepSize: 0.01
            precision: 2
            value: PersonalizationConfig.overviewDim
            onMoved: value => PersonalizationConfig.setOverviewDim(value)
        }

        SettingsSlider {
            title: qsTr("Saturation")
            enabled: PersonalizationConfig.overviewEnabled
            from: 0
            to: 2
            stepSize: 0.05
            precision: 2
            value: PersonalizationConfig.overviewSaturation
            onMoved: value => PersonalizationConfig.setOverviewSaturation(value)
        }

        SettingsSlider {
            title: qsTr("Contrast")
            enabled: PersonalizationConfig.overviewEnabled
            from: 0.5
            to: 2
            stepSize: 0.05
            precision: 2
            value: PersonalizationConfig.overviewContrast
            onMoved: value => PersonalizationConfig.setOverviewContrast(value)
        }
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: message.length > 0
        tone: "error"
        message: WallpaperService.lastOverviewError
    }
}
