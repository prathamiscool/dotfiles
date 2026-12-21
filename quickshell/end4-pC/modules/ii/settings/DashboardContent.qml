import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Widgets
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root

    signal pageExitRequested()

    property int currentPage: GlobalStates.dashboardPage
    property int pendingPage: GlobalStates.dashboardPage
    property int staggerMs: 45 / Math.max(0.5, Config.options.settings.animationSpeed ?? 1)
    property var pageBoxes: buildPage(GlobalStates.dashboardPage)
    property int selectedIndex: 0
    property bool searchOpen: false
    property var thumbsRequested: ({})
    property string searchQuery: ""
    readonly property int wallpapersPage: 1
    readonly property bool wallpaperMode: currentPage === wallpapersPage
    readonly property int homePage: 0
    readonly property int settingsPage: 4
    readonly property int presetsPage: 2
    readonly property int mediaPage: 3
    readonly property int displaysPage: 5

    Connections {
        target: Displays
        function onHasExternalMonitorChanged() {
            if (!Displays.hasExternalMonitor && (root.currentPage === root.displaysPage || root.pendingPage === root.displaysPage)) {
                root.goToPage(root.homePage);
            }
        }
    }

    Connections {
        target: GlobalStates
        function onDashboardPageChanged() {
            if (GlobalStates.settingsOpen && GlobalStates.dashboardPage !== root.pendingPage) {
                if (GlobalStates.dashboardPage === root.displaysPage && !Displays.hasExternalMonitor) return;
                root.goToPage(GlobalStates.dashboardPage);
            }
        }
    }
    readonly property bool mediaVisible: currentPage === mediaPage && mediaState.displayedArtFilePath !== ""
    readonly property var mediaColors: mediaVisible ? mediaState.blendedColors : Appearance.colors

    QtObject {
        id: ui

        readonly property var blended: mediaState.blendedColors
        readonly property bool media: root.mediaVisible && root.pendingPage === root.mediaPage

        readonly property color surface: media ? blended.colLayer1 : Appearance.colors.colLayer1
        readonly property color fgSurface: media ? blended.colOnLayer1 : Appearance.colors.colOnLayer1
        readonly property color subtext: media ? blended.colSubtext : Appearance.colors.colSubtext
        readonly property color hover: media ? blended.colSecondaryContainerHover : Appearance.colors.colLayer1Hover
        readonly property color accent: media ? blended.colPrimary : Appearance.colors.colPrimary
        readonly property color accentHover: media ? blended.colPrimaryHover : Appearance.colors.colPrimaryHover
        readonly property color accentActive: media ? blended.colPrimaryActive : Appearance.colors.colPrimaryActive
        readonly property color fgAccent: media ? blended.colOnPrimary : Appearance.colors.colOnPrimary
        readonly property color container: media ? blended.colSecondaryContainer : Appearance.colors.colPrimaryContainer
        readonly property color fgContainer: media ? blended.colOnSecondaryContainer : Appearance.colors.colOnPrimaryContainer
    }
    focus: true

    DashboardMediaState {
        id: mediaState
    }

    Component.onCompleted: {
        Wallpapers.load();
        forceActiveFocus();
    }

    Connections {
        target: Wallpapers
        function onWallpapersChanged() {
            if (root.wallpaperMode && root.pageBoxes.length > 0 && root.pageBoxes[0].wallpaper === "" && Wallpapers.wallpapers.length > 0)
                root.pageBoxes = root.buildPage(root.currentPage);
        }
    }

    function moveSelection(dx, dy) {
        const cur = boxRepeater.itemAt(selectedIndex);
        if (!cur) return;
        const cx = cur.x + cur.width / 2;
        const cy = cur.y + cur.height / 2;
        let best = -1;
        let bestScore = Infinity;
        for (let i = 0; i < boxRepeater.count; i++) {
            if (i === selectedIndex) continue;
            const it = boxRepeater.itemAt(i);
            if (!it) continue;
            const ox = it.x + it.width / 2 - cx;
            const oy = it.y + it.height / 2 - cy;
            const along = dx !== 0 ? ox * dx : oy * dy;
            const across = dx !== 0 ? Math.abs(oy) : Math.abs(ox);
            if (along <= 1) continue;
            const score = along + across * 2;
            if (score < bestScore) {
                bestScore = score;
                best = i;
            }
        }
        if (best >= 0) selectedIndex = best;
    }

    function activateSelected() {
        const box = pageBoxes[selectedIndex];
        if (wallpaperMode && box && box.wallpaper !== "")
            Wallpapers.apply(box.wallpaper);
    }

    property bool editingText: false

    Keys.onPressed: event => {
        if (editingText) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape) {
            if (currentPage === presetsPage && presetsLoader.item?.selected) presetsLoader.item.back();
            else GlobalStates.settingsOpen = false;
        } else if (currentPage === mediaPage && event.key === Qt.Key_Left) {
            mediaState.player?.previous();
        } else if (currentPage === mediaPage && event.key === Qt.Key_Right) {
            mediaState.player?.next();
        } else if (currentPage === mediaPage && (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            mediaState.player?.togglePlaying();
        } else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            if (searchOpen) closeSearch();
            else openSearch();
        } else if (currentPage === settingsPage && event.key === Qt.Key_Slash) {
            openSearch();
        } else if (currentPage === wallpapersPage && (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
            const dx = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0;
            const dy = event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0;
            wallpapersLoader.item?.moveSelection(dx, dy);
        } else if (currentPage === wallpapersPage && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            wallpapersLoader.item?.activate();
        } else if (currentPage === wallpapersPage && event.key === Qt.Key_L && wallpapersLoader.item && !wallpapersLoader.item.synced) {
            wallpapersLoader.item.activateLock();
        } else if (currentPage === settingsPage && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
            settingsLoader.item?.scrollBy(event.key === Qt.Key_Down ? 120 : -120);
        } else if (currentPage === settingsPage && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
            settingsLoader.item?.scrollBy(event.key === Qt.Key_PageDown ? 420 : -420);
        } else if (event.key === Qt.Key_Left) {
            moveSelection(-1, 0);
        } else if (event.key === Qt.Key_Right) {
            moveSelection(1, 0);
        } else if (event.key === Qt.Key_Up) {
            moveSelection(0, -1);
        } else if (event.key === Qt.Key_Down) {
            moveSelection(0, 1);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            activateSelected();
        } else if (event.key === Qt.Key_Tab) {
            const pages = root.visiblePages;
            const cur = Math.max(0, pages.findIndex(p => p.id === pendingPage));
            goToPage(pages[(cur + 1) % pages.length].id);
        } else if (event.key === Qt.Key_Backtab) {
            const pages = root.visiblePages;
            const cur = Math.max(0, pages.findIndex(p => p.id === pendingPage));
            goToPage(pages[(cur - 1 + pages.length) % pages.length].id);
        } else if (currentPage === homePage && homeLoader.item?.typing) {
            return;
        } else if ((isSearchablePage || currentPage === homePage) && typedCharacter(event)) {
            typeIntoSearch(event.text);
            if (currentPage === homePage) goToPage(settingsPage);
        } else {
            return;
        }
        event.accepted = true;
    }

    readonly property var pageNames: [
        { id: homePage,       name: Translation.tr("Home"),       icon: "home",        available: true },
        { id: wallpapersPage, name: Translation.tr("Wallpapers"), icon: "wallpaper",   available: true },
        { id: presetsPage,    name: Translation.tr("Presets"),    icon: "hallway",     available: true },
        { id: mediaPage,      name: Translation.tr("Media"),      icon: "play_circle", available: true },
        { id: settingsPage,   name: Translation.tr("Settings"),   icon: "settings",    available: true },
        { id: displaysPage,   name: Translation.tr("Displays"),   icon: "monitor",     available: Displays.hasExternalMonitor }
    ]
    readonly property var visiblePages: pageNames.filter(p => p.available)

    readonly property var layouts: [
        [[2, 2], [1, 1], [1, 1], [1, 1], [1, 1], [2, 1], [1, 1], [1, 1]],
        [[1, 1], [1, 1], [2, 1], [1, 2], [2, 1], [1, 2], [1, 1], [1, 1]],
        [[4, 1], [2, 1], [2, 1], [1, 1], [1, 1], [1, 1], [1, 1]],
        [[2, 2], [2, 1], [2, 1], [2, 1], [1, 1], [1, 1]],
        [[1, 1], [1, 1], [1, 1], [1, 1], [2, 2], [2, 1], [2, 1]]
    ]

    readonly property var palette: [
        { bg: Appearance.colors.colPrimaryContainer, fg: Appearance.colors.colOnPrimaryContainer },
        { bg: Appearance.colors.colSecondaryContainer, fg: Appearance.colors.colOnSecondaryContainer },
        { bg: Appearance.colors.colTertiaryContainer, fg: Appearance.colors.colOnTertiaryContainer },
        { bg: Appearance.colors.colLayer1, fg: Appearance.colors.colOnLayer1 },
        { bg: Appearance.colors.colSurfaceContainerHigh, fg: Appearance.colors.colOnLayer1 }
    ]

    readonly property var icons: ["wallpaper", "palette", "style", "download", "upload", "favorite", "tune", "widgets", "auto_awesome", "dark_mode"]

    function shuffled(list) {
        const copy = list.slice();
        for (let i = copy.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            const t = copy[i];
            copy[i] = copy[j];
            copy[j] = t;
        }
        return copy;
    }

    function buildPage(page) {
        if (page === mediaPage || page === homePage || page === settingsPage || page === wallpapersPage || page === presetsPage || page === displaysPage) return [];
        const spans = layouts[page % layouts.length];
        const pool = page === wallpapersPage ? shuffled(Wallpapers.wallpapers) : [];
        return spans.map((s, i) => {
            const c = palette[Math.floor(Math.random() * palette.length)];
            return {
                colSpan: s[0],
                rowSpan: s[1],
                bg: c.bg,
                fg: c.fg,
                icon: icons[Math.floor(Math.random() * icons.length)],
                wallpaper: pool.length > 0 ? pool[i % pool.length] : "",
                travelX: (Math.random() - 0.5) * 500,
                travelY: (Math.random() - 0.5) * 400
            };
        });
    }

    function scrollSettingsBy(delta) {
        settingsLoader.item?.scrollBy(delta);
    }

    readonly property bool isSearchablePage: currentPage === settingsPage || currentPage === wallpapersPage || currentPage === presetsPage

    function typedCharacter(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return false;
        return event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127;
    }

    function typeIntoSearch(character) {
        const previous = searchOpen ? searchInput.text : "";
        searchOpen = true;
        searchInput.text = previous + character;
        searchInput.cursorPosition = searchInput.text.length;
        Qt.callLater(() => searchInput.forceActiveFocus());
    }

    function openSearch() {
        searchOpen = true;
        if (pendingPage !== settingsPage && pendingPage !== wallpapersPage && pendingPage !== presetsPage) goToPage(settingsPage);
        Qt.callLater(() => searchInput.forceActiveFocus());
    }

    function closeSearch() {
        searchInput.text = "";
        searchOpen = false;
        forceActiveFocus();
    }

    function goToPage(index) {
        if (index === currentPage || switchTimer.running) return;
        if (currentPage !== homePage && searchInput.text !== "") searchInput.text = "";
        pendingPage = index;
        pageExitRequested();
        forceActiveFocus();
        switchTimer.restart();
    }

    Timer {
        id: switchTimer
        interval: (320 / Math.max(0.5, Config.options.settings.animationSpeed ?? 1)) + Math.max(root.pageBoxes.length, 6) * (root.staggerMs - 4)
        onTriggered: {
            root.currentPage = root.pendingPage;
            GlobalStates.dashboardPage = root.currentPage;
            root.selectedIndex = 0;
            root.pageBoxes = root.buildPage(root.currentPage);
        }
    }

    Image {
        id: dashboardArtSource
        anchors.fill: parent
        source: mediaState.displayedArtFilePath
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(800, 800)
        visible: false
    }

    FastBlur {
        id: dashboardArt
        anchors.fill: parent
        source: dashboardArtSource
        radius: 64
        opacity: root.mediaVisible ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    }

    Rectangle {
        anchors.fill: parent
        color: mediaState.blendedColors.colLayer0
        opacity: root.mediaVisible ? 0.6 : 0
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        Item {
            id: headerBar
            Layout.fillWidth: true
            implicitHeight: 56

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                radius: height / 2
                color: ui.surface
                border.width: 2
                border.color: ui.accent
                implicitHeight: 44
                implicitWidth: distroPillRow.implicitWidth + 28

                RowLayout {
                    id: distroPillRow
                    anchors.centerIn: parent
                    spacing: 8

                    IconImage {
                        implicitSize: 22
                        source: Quickshell.iconPath(SystemInfo.logo)
                    }

                    StyledText {
                        text: SystemInfo.distroName
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.Medium
                        color: ui.fgSurface
                    }
                }
            }

            Toolbar {
                id: navToolbar
                anchors.centerIn: parent
                colBackground: ui.surface
                outerShadow: true
                glass: !ui.media

                Repeater {
                    model: root.visiblePages

                    delegate: RippleButton {
                        id: navBtn
                        required property int index
                        required property var modelData

                        implicitHeight: 38
                        implicitWidth: navContentRow.implicitWidth + 28
                        buttonRadius: height / 2
                        toggled: root.pendingPage === modelData.id
                        onClicked: root.goToPage(modelData.id)
                        colBackgroundToggled: ui.accent
                        colBackgroundToggledHover: ui.accentHover
                        colRippleToggled: ui.accentActive
                        colBackgroundHover: ui.hover

                        contentItem: RowLayout {
                            id: navContentRow
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialSymbol {
                                text: navBtn.modelData.icon
                                iconSize: Appearance.font.pixelSize.larger
                                color: navBtn.toggled ? ui.fgAccent : ui.fgSurface
                                fill: navBtn.toggled ? 1 : 0
                            }

                            StyledText {
                                text: navBtn.modelData.name
                                color: navBtn.toggled ? ui.fgAccent : ui.fgSurface
                                visible: navBtn.toggled
                            }
                        }
                    }
                }
            }

            RowLayout {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Rectangle {
                    id: searchPill
                    implicitHeight: 44
                    implicitWidth: root.searchOpen ? Math.max(120, Math.min(220, (headerBar.width - navToolbar.width) / 2 - 12 - 108)) : 44
                    radius: height / 2
                    color: Config.options.background.widgets.glass.enable && !ui.media ? "transparent" : ui.surface
                    border.width: searchInput.activeFocus ? 2 : 0
                    border.color: Config.options.background.widgets.glass.enable && !ui.media ? "transparent" : ui.accent
                    clip: true

                    WindowGlass {
                        anchors.fill: parent
                        glassEnabled: Config.options.background.widgets.glass.enable && !ui.media
                        cardRadius: searchPill.radius
                        tintStrength: 0.80
                    }

                    Behavior on implicitWidth {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    RippleButton {
                        id: searchButton
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 44
                        implicitHeight: 44
                        buttonRadius: 22
                        colBackground: "transparent"
                        onClicked: root.searchOpen ? root.closeSearch() : root.openSearch()
                        contentItem: Item {
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "search"
                                iconSize: Appearance.font.pixelSize.larger
                                color: ui.fgSurface
                            }
                        }
                    }

                    TextInput {
                        id: searchInput
                        anchors.left: searchButton.right
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.searchOpen
                        clip: true
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.family: Appearance.font.family.main
                        color: ui.fgSurface
                        selectionColor: ui.accent
                        onTextChanged: root.searchQuery = text
                        Keys.onEscapePressed: {
                            if (text !== "") text = "";
                            else root.closeSearch();
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
                                root.closeSearch();
                                event.accepted = true;
                            }
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text === ""
                            text: root.pendingPage === root.presetsPage ? Translation.tr("Search presets") : root.pendingPage === root.wallpapersPage ? Translation.tr("Search wallpapers") : Translation.tr("Search settings")
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: ui.subtext
                        }
                    }
                }

                Repeater {
                    model: ["notifications"]

                    delegate: RippleButton {
                        required property string modelData

                        implicitWidth: 44
                        implicitHeight: 44
                        buttonRadius: height / 2
                        glass: !ui.media
                        colBackground: ui.surface
                        colBackgroundHover: ui.hover
                        onClicked: {
                            if (modelData === "notifications")
                                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                        }
                        contentItem: Item {
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: modelData
                                iconSize: Appearance.font.pixelSize.larger
                                color: ui.fgSurface
                            }

                            Rectangle {
                                visible: modelData === "notifications" && Notifications.list.length > 0
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -2
                                anchors.rightMargin: -4
                                radius: height / 2
                                color: Appearance.colors.colError
                                implicitHeight: 16
                                implicitWidth: Math.max(16, badgeText.implicitWidth + 8)

                                StyledText {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: Notifications.list.length > 9 ? "9+" : Notifications.list.length
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnError
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: avatarRect
                    width: 44
                    height: 44
                    radius: width / 2
                    color: ui.container

                    Image {
                        id: avatarImage
                        anchors.fill: parent
                        source: Config.options.profile.avatarPath !== ""
                            ? "file://" + Config.options.profile.avatarPicture
                            : "file:///home/" + (Quickshell.env("USER") ?? "user") + "/.face"
                        sourceSize.width: avatarImage.width * 2
                        sourceSize.height: avatarImage.height * 2
                        fillMode: Image.PreserveAspectCrop
                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: avatarRect.width
                                height: avatarRect.height
                                radius: avatarRect.radius
                            }
                        }
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "account_circle"
                        iconSize: 30
                        color: ui.fgContainer
                        visible: avatarImage.status !== Image.Ready
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: avatarRect.radius
                        color: Qt.rgba(0, 0, 0, 0.55)
                        opacity: avatarArea.containsMouse ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 24
                            color: "white"
                        }
                    }

                    MouseArea {
                        id: avatarArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: GlobalStates.settingsOpen = false
                    }
                }
            }
        }

        GridLayout {
            id: boxGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.currentPage !== root.mediaPage && root.currentPage !== root.homePage && root.currentPage !== root.settingsPage && root.currentPage !== root.wallpapersPage && root.currentPage !== root.presetsPage && root.currentPage !== root.displaysPage
            columns: 4
            rowSpacing: 12
            columnSpacing: 12

            Repeater {
                id: boxRepeater
                model: root.pageBoxes

                delegate: DashboardCard {
                    id: boxDelegate
                    required property int index
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    Layout.rowSpan: modelData.rowSpan
                    Layout.columnSpan: modelData.colSpan

                    tint: modelData.bg

                    pager: root
                    animIndex: index
                    staggerMs: root.staggerMs
                    travelX: modelData.travelX
                    travelY: modelData.travelY

                    readonly property bool selected: root.selectedIndex === index
                    readonly property bool hasWallpaper: root.wallpaperMode && modelData.wallpaper !== ""

                    Image {
                        id: wallpaperImage
                        anchors.fill: parent
                        visible: boxDelegate.hasWallpaper
                        source: boxDelegate.hasWallpaper ? "file://" + boxDelegate.modelData.wallpaper : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        sourceSize: Qt.size(640, 640)
                        layer.enabled: visible
                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: boxDelegate.width
                                height: boxDelegate.height
                                radius: boxDelegate.cardRadius
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4
                        visible: !boxDelegate.hasWallpaper

                        MaterialSymbol {
                            Layout.alignment: Qt.AlignHCenter
                            text: boxDelegate.modelData.icon
                            iconSize: 32
                            color: boxDelegate.modelData.fg
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: Translation.tr("Card") + " " + (boxDelegate.index + 1)
                            color: boxDelegate.modelData.fg
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: boxDelegate.cardRadius
                        color: "transparent"
                        border.width: boxDelegate.selected ? 3 : 0
                        border.color: Appearance.colors.colPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectedIndex = boxDelegate.index;
                            root.forceActiveFocus();
                            root.activateSelected();
                        }
                    }
                }
            }
        }

        Loader {
            id: presetsLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: active
            active: root.currentPage === root.presetsPage

            sourceComponent: DashboardPresetsPage {
                pager: root
                staggerMs: root.staggerMs
            }
        }

        Loader {
            id: wallpapersLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: active
            active: root.currentPage === root.wallpapersPage

            sourceComponent: DashboardWallpapersPage {
                pager: root
                staggerMs: root.staggerMs
            }
        }

        Loader {
            id: settingsLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: active
            active: root.currentPage === root.settingsPage

            sourceComponent: DashboardSettingsPage {
                pager: root
                staggerMs: root.staggerMs
            }
        }

        Loader {
            id: homeLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: active
            active: root.currentPage === root.homePage

            sourceComponent: DashboardHomePage {
                pager: root
                staggerMs: root.staggerMs
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: active
            active: root.currentPage === root.mediaPage

            sourceComponent: DashboardMediaPage {
                media: mediaState
                colors: root.mediaColors
                pager: root
                blurSource: dashboardArt
                staggerMs: root.staggerMs
            }
        }

        Loader {
            id: displaysLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: active
            active: root.currentPage === root.displaysPage

            sourceComponent: DashboardDisplaysPage {
                pager: root
                staggerMs: root.staggerMs
            }
        }

        Item {
            id: wpFooter
            Layout.fillWidth: true
            implicitHeight: 40

            readonly property int intervalMs: Config.options.wallpaperSelector.changeInterval ?? 0
            property bool editorOpen: false
            property string unit: (intervalMs > 0 && intervalMs % 60000 !== 0) ? "sec" : "min"

            function formatLabel() {
                if (intervalMs <= 0) return Translation.tr("Wallpaper timer: Off");
                if (intervalMs % 60000 === 0) return Translation.tr("Wallpaper timer: %1 min").arg(Math.round(intervalMs / 60000));
                return Translation.tr("Wallpaper timer: %1 sec").arg(Math.round(intervalMs / 1000));
            }

            function valueForUnit() {
                if (intervalMs <= 0) return "0";
                return unit === "sec"
                    ? String(Math.max(5, Math.round(intervalMs / 1000)))
                    : String(Math.max(1, Math.round(intervalMs / 60000)));
            }

            function applyInput() {
                const raw = parseInt(wpInput.text, 10);
                if (isNaN(raw) || raw <= 0) {
                    Config.options.wallpaperSelector.changeInterval = 0;
                    wpInput.text = "0";
                    return;
                }
                if (unit === "sec") {
                    const clamped = Math.max(5, raw);
                    Config.options.wallpaperSelector.changeInterval = clamped * 1000;
                    wpInput.text = String(clamped);
                } else {
                    const clamped = Math.max(1, raw);
                    Config.options.wallpaperSelector.changeInterval = clamped * 60000;
                    wpInput.text = String(clamped);
                }
            }

            onIntervalMsChanged: {
                if (intervalMs > 0) unit = (intervalMs % 60000 !== 0) ? "sec" : "min";
                if (!wpInput.activeFocus) wpInput.text = valueForUnit();
            }

            RowLayout {
                anchors.centerIn: parent
                spacing: 8

                RippleButton {
                    implicitHeight: 38
                    implicitWidth: paletteBtnRow.implicitWidth + 24
                    buttonRadius: 19
                    toggled: Config.options.appearance.useComplementaryColors
                    glass: !ui.media
                    colBackground: ui.surface
                    colBackgroundHover: ui.hover
                    colBackgroundToggled: ui.container
                    colBackgroundToggledHover: ui.hover
                    onClicked: {
                        Config.options.appearance.useComplementaryColors = !Config.options.appearance.useComplementaryColors;
                        root.forceActiveFocus();
                    }

                    contentItem: RowLayout {
                        id: paletteBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        MaterialSymbol {
                            text: Config.options.appearance.useComplementaryColors ? "invert_colors" : "palette"
                            iconSize: 18
                            color: Config.options.appearance.useComplementaryColors ? ui.fgContainer : ui.fgSurface
                        }

                        StyledText {
                            text: Config.options.appearance.useComplementaryColors
                                ? Translation.tr("Colors: Complementary")
                                : Translation.tr("Colors: Original")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Config.options.appearance.useComplementaryColors ? ui.fgContainer : ui.fgSurface
                        }
                    }
                }

                Rectangle {
                    id: musicShaderPill
                    readonly property var modes: ["none", "aurora", "trippy", "extraTrippy"]
                    readonly property var labels: [Translation.tr("None"), Translation.tr("Aurora"), Translation.tr("Trippy"), Translation.tr("Extra")]
                    readonly property int modeIdx: {
                        const idx = modes.indexOf(Config.options.appearance.musicShaderMode ?? "trippy");
                        return Math.max(0, idx);
                    }

                    implicitHeight: 38
                    implicitWidth: shaderPillRow.implicitWidth + 20
                    radius: 19
                    color: ui.surface
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    function setIdx(idx) {
                        const clamped = Math.max(0, Math.min(3, idx));
                        Config.options.appearance.musicShaderMode = modes[clamped];
                        root.forceActiveFocus();
                    }

                    RowLayout {
                        id: shaderPillRow
                        anchors.centerIn: parent
                        spacing: 8

                        MaterialSymbol {
                            text: musicShaderPill.modeIdx === 0 ? "blur_off" : (musicShaderPill.modeIdx === 1 ? "waves" : (musicShaderPill.modeIdx === 2 ? "auto_awesome" : "flare"))
                            iconSize: 18
                            color: musicShaderPill.modeIdx >= 2 ? ui.accent : ui.fgSurface
                        }

                        Item {
                            id: shaderSliderWrap
                            implicitWidth: 192
                            implicitHeight: 30

                            Rectangle {
                                id: shaderTrack
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.topMargin: 5
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.14)

                                Rectangle {
                                    height: parent.height
                                    radius: 3
                                    width: parent.width * (musicShaderPill.modeIdx / 3.0)
                                    color: ui.accent
                                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }

                                Repeater {
                                    model: 4
                                    delegate: Rectangle {
                                        required property int index
                                        width: 6
                                        height: 6
                                        radius: 3
                                        x: (shaderTrack.width - width) * (index / 3.0)
                                        color: index <= musicShaderPill.modeIdx ? ui.fgContainer : Qt.rgba(1, 1, 1, 0.35)
                                    }
                                }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: (shaderTrack.width - width) * (musicShaderPill.modeIdx / 3.0)
                                    color: ui.accent
                                    border.width: 2
                                    border.color: ui.fgContainer
                                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1

                                Repeater {
                                    model: 4
                                    delegate: StyledText {
                                        required property int index
                                        width: shaderSliderWrap.width / 4
                                        horizontalAlignment: index === 0 ? Text.AlignLeft : (index === 3 ? Text.AlignRight : Text.AlignHCenter)
                                        text: musicShaderPill.labels[index]
                                        font.pixelSize: Math.max(9, Appearance.font.pixelSize.smaller - 1)
                                        font.weight: musicShaderPill.modeIdx === index ? Font.Bold : Font.Normal
                                        color: musicShaderPill.modeIdx === index ? ui.accent : ui.fgSurface
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function pickAt(mx) {
                                    const ratio = Math.max(0, Math.min(1, mx / width));
                                    musicShaderPill.setIdx(Math.round(ratio * 3));
                                }
                                onPressed: mouse => pickAt(mouse.x)
                                onPositionChanged: mouse => { if (pressed) pickAt(mouse.x); }
                            }
                        }
                    }
                }

                RippleButton {
                    implicitHeight: 38
                    implicitWidth: wpBtnRow.implicitWidth + 24
                    buttonRadius: 19
                    toggled: wpFooter.editorOpen
                    glass: !ui.media
                    colBackground: ui.surface
                    colBackgroundHover: ui.hover
                    colBackgroundToggled: ui.container
                    colBackgroundToggledHover: ui.hover
                    onClicked: {
                        wpFooter.editorOpen = !wpFooter.editorOpen;
                        if (wpFooter.editorOpen) {
                            wpInput.text = wpFooter.valueForUnit();
                            Qt.callLater(() => {
                                wpInput.forceActiveFocus();
                                wpInput.selectAll();
                            });
                        } else {
                            wpInput.focus = false;
                            root.forceActiveFocus();
                        }
                    }

                    contentItem: RowLayout {
                        id: wpBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        MaterialSymbol {
                            text: wpFooter.intervalMs > 0 ? "timer" : "timer_off"
                            iconSize: 18
                            color: wpFooter.editorOpen ? ui.fgContainer : ui.fgSurface
                        }

                        StyledText {
                            text: wpFooter.formatLabel()
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: wpFooter.editorOpen ? ui.fgContainer : ui.fgSurface
                        }
                    }
                }

                RowLayout {
                    visible: wpFooter.editorOpen
                    spacing: 6

                    Rectangle {
                        implicitWidth: 74
                        implicitHeight: 38
                        radius: 19
                        color: ui.surface
                        border.width: wpInput.activeFocus ? 2 : 1
                        border.color: wpInput.activeFocus ? ui.accent : Qt.rgba(1, 1, 1, 0.14)

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onClicked: {
                                wpInput.forceActiveFocus();
                                wpInput.selectAll();
                            }
                        }

                        TextInput {
                            id: wpInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            horizontalAlignment: TextInput.AlignHCenter
                            validator: IntValidator { bottom: 0; top: 99999 }
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.DemiBold
                            font.family: Appearance.font.family.main
                            color: ui.fgSurface
                            selectionColor: ui.accent
                            Component.onCompleted: text = wpFooter.valueForUnit()
                            onActiveFocusChanged: root.editingText = activeFocus
                            onAccepted: {
                                wpFooter.applyInput();
                                wpFooter.editorOpen = false;
                                focus = false;
                                root.forceActiveFocus();
                            }
                            Keys.onEscapePressed: {
                                text = wpFooter.valueForUnit();
                                wpFooter.editorOpen = false;
                                focus = false;
                                root.forceActiveFocus();
                            }
                        }
                    }

                    RippleButton {
                        implicitWidth: 48
                        implicitHeight: 38
                        buttonRadius: 19
                        colBackground: ui.surface
                        colBackgroundHover: ui.hover
                        onClicked: {
                            wpFooter.unit = (wpFooter.unit === "sec") ? "min" : "sec";
                            wpInput.text = wpFooter.valueForUnit();
                            wpInput.forceActiveFocus();
                            wpInput.selectAll();
                        }
                        contentItem: StyledText {
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: wpFooter.unit
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Bold
                            color: ui.accent
                        }
                    }

                    RippleButton {
                        implicitWidth: 38
                        implicitHeight: 38
                        buttonRadius: 19
                        colBackground: ui.accent
                        colBackgroundHover: ui.accentHover
                        onClicked: {
                            wpFooter.applyInput();
                            wpFooter.editorOpen = false;
                            wpInput.focus = false;
                            root.forceActiveFocus();
                        }
                        contentItem: Item {
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "check"
                                iconSize: 18
                                color: ui.fgAccent
                            }
                        }
                    }

                    RippleButton {
                        implicitWidth: 38
                        implicitHeight: 38
                        buttonRadius: 19
                        colBackground: ui.surface
                        colBackgroundHover: ui.hover
                        onClicked: {
                            Config.options.wallpaperSelector.changeInterval = 0;
                            wpInput.text = "0";
                            wpFooter.editorOpen = false;
                            wpInput.focus = false;
                            root.forceActiveFocus();
                        }
                        contentItem: Item {
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "timer_off"
                                iconSize: 18
                                color: ui.fgSurface
                            }
                        }
                    }
                }
            }
        }
    }
}
