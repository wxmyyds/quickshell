pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

InlineStatusBanner {
    Layout.fillWidth: true
    visible: message.length > 0
    tone: DefaultApplicationsService.lastError ? "error" : "info"
    message: DefaultApplicationsService.lastError || (DefaultApplicationsService.loading ? qsTranslate(
                                                                                               "DefaultAppsPage",
                                                                                               "Reading system default applications…") :
                                                                                           DefaultApplicationsService.lastMessage)
}
