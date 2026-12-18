import Quickshell

PersistentProperties {
    required property ShellScreen modelData

    // Drawer visibilities
    property bool bar
    property bool osd
    property bool session
    property bool launcher
    property bool dashboard
    property bool utilities
    property bool sidebar
    property bool dock // LOCAL PATCH: native dock (modules/dock)
    property bool controlCenter // LOCAL PATCH: pull-down control center (modules/controlcenter)
    property bool commandBar // LOCAL PATCH: command bar (modules/commandbar)
    property bool appLibrary // LOCAL PATCH: App Library (modules/applibrary)
    property string commandPreset // LOCAL PATCH: text to prefill the command bar with

    // Dashboard state
    property int dashboardTab
    property date dashboardDate: new Date()
}
