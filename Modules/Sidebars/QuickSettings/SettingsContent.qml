import qs.Common
import qs.Modules.QuickSettings

QuickSettingsSurface {
    panelWidth: root.panelWidth
    closeAction: () => WidgetState.quickSettingsOpen = false
}
