// skylineOS 2 — SuspendScreen.qml (Nintendo Switchboard Lock Screen)
import QtQuick 2.12
import QtGraphicalEffects 1.0
import "qrc:/qmlutils" as PegasusUtils
import "../utils.js" as Utils
import "../layer_home"

Item {
    id: suspendRoot
    width: parent.width
    height: parent.height

    property int pressCount: 0
    property int requiredPresses: 3
    property bool unlocking: false
    property string timeString: Qt.formatTime(new Date(), settings.timeFormat === "12hr" ? "h:mm AP" : "hh:mm")
    property bool isDarkLock: (settings.appearanceMode === "Dark") || (settings.appearanceMode === "Auto" && settings.darkMode === "Yes")
    property color lockBg: isDarkLock ? "#07080B" : "#EBEBEB"
    property color lockInk: isDarkLock ? "#FFFFFF" : "#1E1E1E"
    property color lockDotColor: isDarkLock ? "#FFFFFF" : "#111111"
    property color lockABadgeBg: isDarkLock ? "#FFFFFF" : "#1E1E1E"
    property color lockABadgeInk: isDarkLock ? "#07080B" : "#FFFFFF"

    focus: true

    property bool liveNewsLoaded: false
    property bool isFetchingNews: false
    property int fetchGeneration: 0
    property real lastNewsFetchMs: 0

    function toSafeNewsImg(url) {
        if (!url) return "";
        var s = String(url).trim();
        if (s.indexOf("//") === 0) s = "https:" + s;
        if (s.indexOf("http://") === 0) s = "https://" + s.slice(7);
        if (s.indexOf("https://") !== 0) return s;
        if (s.indexOf("wsrv.nl") >= 0) return s;
        return "https://wsrv.nl/?url=" + encodeURIComponent(s) + "&output=jpg&w=800&q=85&n=-1";
    }

    property var fallbackTopNews: [
        {
            title: "Global Markets, Economy & World Headlines",
            image: "../assets/images/news_fallback.jpg",
            rawImage: "../assets/images/news_fallback.jpg",
            accent: "#E60012"
        },
        {
            title: "Technology, Science & Consumer Hardware News",
            image: "../assets/images/news_fallback.jpg",
            rawImage: "../assets/images/news_fallback.jpg",
            accent: "#7C3AED"
        },
        {
            title: "Entertainment, Culture & Daily Briefings",
            image: "../assets/images/news_fallback.jpg",
            rawImage: "../assets/images/news_fallback.jpg",
            accent: "#2563EB"
        }
    ]

    ListModel { id: topNewsModel }

    Timer {
        id: newsRetryTimer
        interval: 10000
        repeat: true
        running: suspendRoot.visible && !suspendRoot.liveNewsLoaded
        onTriggered: {
            if (!suspendRoot.isFetchingNews) suspendRoot.loadTopNews();
        }
    }

    function applyParsedNews(itemsArr, markLive) {
        if (!itemsArr || itemsArr.length === 0) return false;
        topNewsModel.clear();
        for (var j = 0; j < 3; j++) {
            var srcItem = itemsArr[j] || fallbackTopNews[j];
            var img = srcItem.image ? toSafeNewsImg(srcItem.image) : fallbackTopNews[j].image;
            var rawImg = srcItem.rawImage || srcItem.image || fallbackTopNews[j].image;
            topNewsModel.append({
                title: String(srcItem.title || fallbackTopNews[j].title),
                image: img || fallbackTopNews[j].image,
                rawImage: rawImg || fallbackTopNews[j].image,
                accent: srcItem.accent || srcItem.catColor || fallbackTopNews[j].accent
            });
        }
        if (markLive) {
            liveNewsLoaded = true;
            lastNewsFetchMs = Date.now();
        }
        return true;
    }

    function tryLoadCachedSharedNews() {
        if (typeof api === "undefined" || !api.memory) return false;
        var keys = ["SLEEP_TOP_NEWS_CACHE", "FEED_CACHE::news::latest::global"];
        for (var k = 0; k < keys.length; k++) {
            if (!api.memory.has(keys[k])) continue;
            try {
                var parsed = JSON.parse(String(api.memory.get(keys[k])));
                if (parsed && Array.isArray(parsed.items) && parsed.items.length >= 2) {
                    applyParsedNews(parsed.items.slice(0, 3), false);
                    var freshEnough = parsed.ts && (Date.now() - parsed.ts) < 300000;
                    if (freshEnough) {
                        liveNewsLoaded = true;
                        lastNewsFetchMs = parsed.ts;
                    }
                    return true;
                }
            } catch (e) {}
        }
        return false;
    }

    function resetLock() {
        pressCount = 0;
        unlocking = false;
        timeString = Qt.formatTime(new Date(), settings.timeFormat === "12hr" ? "h:mm AP" : "hh:mm");
        tryLoadCachedSharedNews();
        var nowMs = Date.now();
        if (!liveNewsLoaded || topNewsModel.count === 0 || (nowMs - lastNewsFetchMs > 300000)) {
            loadTopNews();
        }
    }

    function decodeEntities(str) {
        if (!str) return "";
        return String(str)
            .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
            .replace(/&amp;/g, "&")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"")
            .replace(/&#39;|&apos;/g, "\x27")
            .replace(/&nbsp;/g, " ");
    }

    function applyFallbackNews() {
        topNewsModel.clear();
        for (var i = 0; i < fallbackTopNews.length; i++) {
            topNewsModel.append(fallbackTopNews[i]);
        }
    }

    function xhrGetNewsWithTimeout(url, timeoutMs, onDone) {
        var xhr = new XMLHttpRequest();
        var settled = false;
        var tObj = Qt.createQmlObject('import QtQuick 2.12; Timer { interval: ' + (timeoutMs || 4500) + '; repeat: false; running: true }', suspendRoot, "sbNewsTimeout_" + Math.floor(Math.random() * 100000));
        function finish(ok, txt) {
            if (settled) return;
            settled = true;
            if (tObj) { try { tObj.stop(); tObj.destroy(); } catch (e) {} }
            onDone(ok, txt);
        }
        if (tObj) {
            tObj.triggered.connect(function() {
                if (!settled) {
                    try { xhr.abort(); } catch (e) {}
                    finish(false, "");
                }
            });
        }
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || settled) return;
            finish(xhr.status >= 200 && xhr.status < 400 && !!xhr.responseText, xhr.responseText || "");
        };
        xhr.onerror = function() { finish(false, ""); };
        xhr.open("GET", url);
        try { xhr.setRequestHeader("Accept", "application/rss+xml, application/atom+xml, application/xml, text/xml, */*"); } catch (eH) {}
        xhr.send();
    }

    function fetchTopNewsUrls(urls, idx, genId) {
        if (genId !== fetchGeneration) return;
        if (idx >= urls.length) {
            isFetchingNews = false;
            if (topNewsModel.count === 0) applyFallbackNews();
            return;
        }
        xhrGetNewsWithTimeout(urls[idx], 4500, function(ok, xml) {
            if (genId !== fetchGeneration) return;
            if (ok && xml) {
                var itemRe = /<(item|entry)\b[\s\S]*?<\/\1>/gi;
                var match;
                var parsed = [];
                while ((match = itemRe.exec(xml)) !== null && parsed.length < 3) {
                    var blk = match[0];
                    var tm = blk.match(/<title(?:\s[^>]*)?>([\s\S]*?)<\/title>/i);
                    var title = tm ? decodeEntities(tm[1]).replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim() : "";
                    if (!title) continue;
                    var im = blk.match(/<News:Image>([^<]+)<\/News:Image>/i)
                          || blk.match(/<media:(?:content|thumbnail)[^>]+url=["']([^"']+)["']/i)
                          || blk.match(/<enclosure[^>]+url=["']([^"']+)["']/i)
                          || blk.match(/<img[^>]+src=["']([^"']+)["']/i);
                    var rawImg = (im && im[1]) ? decodeEntities(im[1]).trim() : "";
                    if (/spacer|1x1|pixel|blank\.png|favicon|logo/i.test(rawImg)) rawImg = "";
                    var safeImg = rawImg ? toSafeNewsImg(rawImg) : fallbackTopNews[parsed.length].image;
                    parsed.push({
                        title: title,
                        image: safeImg,
                        rawImage: rawImg || fallbackTopNews[parsed.length].image,
                        accent: fallbackTopNews[parsed.length].accent
                    });
                }
                if (parsed.length >= 2) {
                    while (parsed.length < 3) parsed.push(fallbackTopNews[parsed.length]);
                    applyParsedNews(parsed, true);
                    isFetchingNews = false;
                    if (typeof api !== "undefined" && api.memory) {
                        try {
                            api.memory.set("SLEEP_TOP_NEWS_CACHE", JSON.stringify({ ts: Date.now(), items: parsed.slice(0, 3) }));
                        } catch (eSave) {}
                    }
                    return;
                }
            }
            fetchTopNewsUrls(urls, idx + 1, genId);
        });
    }

    function loadTopNews() {
        if (isFetchingNews) return;
        var hadCached = tryLoadCachedSharedNews();
        if (!hadCached && topNewsModel.count === 0) applyFallbackNews();
        isFetchingNews = true;
        fetchGeneration += 1;
        fetchTopNewsUrls([
            "https://feeds.bbci.co.uk/news/world/rss.xml",
            "https://www.elnuevodia.com/arc/outboundfeeds/rss/?outputType=xml",
            "https://www.theverge.com/rss/index.xml",
            "https://www.bing.com/news/search?q=world+news&format=rss",
            "https://www.nintendolife.com/feeds/latest"
        ], 0, fetchGeneration);
    }

    function triggerAdvancePress() {
        if (unlocking) return;
        pressCount = Math.min(requiredPresses, pressCount + 1);
        pressFeedback.restart();
        if (pressCount >= requiredPresses) {
            unlocking = true;
            selectSfx.play();
            unlockTimer.restart();
        } else {
            navSound.play();
        }
    }

    Component.onCompleted: {
        loadTopNews();
    }

    onVisibleChanged: {
        if (visible) {
            resetLock();
        }
    }

    Timer {
        interval: 30000
        running: suspendRoot.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: suspendRoot.timeString = Qt.formatTime(new Date(), settings.timeFormat === "12hr" ? "h:mm AP" : "hh:mm")
    }

    Timer {
        id: unlockTimer
        interval: 170
        repeat: false
        onTriggered: {
            suspendRoot.pressCount = 0;
            suspendRoot.unlocking = false;
            showHomeScreen();
        }
    }

    // LEFT DARK SIDEBAR: "- / +" + "Nintendo Switchboard" + 3 Top News Cards
    Rectangle {
        id: switchboardSidebar
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        width: Math.round(parent.width * 0.275)
        color: suspendRoot.isDarkLock ? "#111216" : "#191A1E"
        Rectangle {
            visible: suspendRoot.isDarkLock
            anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
            width: 1
            color: "#22242C"
        }

        // Top "- / +" + "Nintendo Switchboard" Header
        Item {
            id: sbHeader
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: Math.round(parent.height * 0.22)

            Column {
                anchors.centerIn: parent
                spacing: vpx(6)

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: vpx(10)

                    Rectangle {
                        width: vpx(26); height: vpx(7); radius: vpx(1)
                        color: "#FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: "/"
                        color: "#52525B"
                        font.family: titleFont.name
                        font.pixelSize: Math.round(screenheight * 0.056)
                        font.weight: Font.Light
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Item {
                        width: vpx(26); height: vpx(26)
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.centerIn: parent; width: vpx(26); height: vpx(7); color: "#FFFFFF" }
                        Rectangle { anchors.centerIn: parent; width: vpx(7); height: vpx(26); color: "#FFFFFF" }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Nintendo Switchboard"
                    color: "#F3F4F6"
                    font.family: titleFont.name
                    font.pixelSize: Math.round(screenheight * 0.025)
                    font.weight: Font.Normal
                }
            }
        }

        // 3 Top News Cards
        Column {
            anchors {
                top: sbHeader.bottom
                bottom: parent.bottom
                left: parent.left
                right: parent.right
                leftMargin: Math.round(switchboardSidebar.width * 0.13)
                rightMargin: Math.round(switchboardSidebar.width * 0.13)
                bottomMargin: Math.round(parent.height * 0.05)
            }
            spacing: Math.round(parent.height * 0.022)

            Repeater {
                model: topNewsModel
                delegate: Item {
                    width: parent.width
                    height: Math.floor((parent.height - Math.round(suspendRoot.height * 0.044)) / 3)

                    Rectangle {
                        anchors.fill: parent
                        radius: vpx(4)
                        color: "#2C2E36"
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: model.accent || "#E60012" }
                                GradientStop { position: 1.0; color: "#111827" }
                            }
                        }

                        Image {
                            id: sbNewsImg
                            anchors.fill: parent
                            property int retryStage: 0
                            property string baseSource: model.image || "../assets/images/news_fallback.jpg"
                            onBaseSourceChanged: {
                                retryStage = 0;
                                source = baseSource;
                            }
                            source: baseSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            visible: status === Image.Ready
                            onStatusChanged: {
                                if (status === Image.Error) {
                                    if (retryStage === 0 && model.rawImage && model.rawImage !== source) {
                                        retryStage = 1;
                                        source = model.rawImage;
                                    } else if (retryStage <= 1 && source !== "../assets/images/news_fallback.jpg") {
                                        retryStage = 2;
                                        source = "../assets/images/news_fallback.jpg";
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#10000000" }
                                GradientStop { position: 0.45; color: "#45000000" }
                                GradientStop { position: 1.0; color: "#DD000000" }
                            }
                        }

                        Text {
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                                leftMargin: vpx(10)
                                rightMargin: vpx(10)
                                bottomMargin: vpx(8)
                            }
                            text: model.title
                            color: "#FFFFFF"
                            font.family: titleFont.name
                            font.pixelSize: Math.round(screenheight * 0.020)
                            font.bold: true
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            lineHeight: 1.15
                        }
                    }
                }
            }
        }
    }

    // RIGHT LOCK PANEL (Inverted Black in Dark Mode / #EBEBEB in Light Mode)
    Rectangle {
        id: lockPanel
        anchors { top: parent.top; bottom: parent.bottom; left: switchboardSidebar.right; right: parent.right }
        color: suspendRoot.lockBg

        // Top-Right Flat Status Bar (matching Home Screen flat style, no bubble)
        Row {
            anchors {
                top: parent.top
                right: parent.right
                topMargin: Math.round(screenheight * 0.0472)
                rightMargin: vpx(44)
            }
            spacing: vpx(12)

            Text {
                text: suspendRoot.timeString
                color: suspendRoot.lockInk
                font.family: titleFont.name
                font.weight: Font.Normal
                font.pixelSize: Math.round(screenheight * 0.036 * fontScale)
                anchors.verticalCenter: parent.verticalCenter
            }

            Image {
                width: Math.round(screenheight * 0.036)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                fillMode: Image.PreserveAspectFit
                source: "../assets/images/navigation/wifi.svg"
                sourceSize.width: 64
                sourceSize.height: 64
                visible: settings.showWifi === "Yes"
                layer.enabled: true
                layer.effect: ColorOverlay {
                    color: suspendRoot.lockInk
                    antialiasing: true
                }
            }

            Row {
                spacing: vpx(6)
                anchors.verticalCenter: parent.verticalCenter
                visible: !isNaN(api.device.batteryPercent)

                Text {
                    text: (isNaN(api.device.batteryPercent) ? 100 : Math.round(api.device.batteryPercent > 1 ? api.device.batteryPercent : api.device.batteryPercent * 100)) + "%"
                    color: suspendRoot.lockInk
                    font.family: titleFont.name
                    font.weight: Font.Normal
                    font.pixelSize: Math.round(screenheight * 0.036 * fontScale)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: settings.batteryPercentSetting === "Yes"
                }

                BatteryIcon {
                    width: Math.round(screenheight * 0.0433)
                    height: width / 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    level: isNaN(api.device.batteryPercent) ? 100 : Math.round(api.device.batteryPercent > 1 ? api.device.batteryPercent : api.device.batteryPercent * 100)
                    layer.enabled: true
                    layer.effect: ColorOverlay {
                        color: suspendRoot.lockInk
                        antialiasing: true
                    }
                }
            }
        }

        // Center HOME Menu Icon + "HOME Menu" + 3 Progressive Dots
        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -vpx(16)
            spacing: vpx(18)

            // Large Circular Outline HOME Button
            Rectangle {
                id: homeCircleBtn
                width: Math.round(screenheight * 0.195)
                height: width
                radius: width / 2
                color: "transparent"
                border.width: Math.max(3, Math.round(screenheight * 0.0085))
                border.color: suspendRoot.lockInk
                anchors.horizontalCenter: parent.horizontalCenter

                // Crisp Vector HOME House Icon (SVG Image + ColorOverlay for Dark/Light HUD)
                Image {
                    id: homeGlyphIcon
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.56)
                    height: width
                    source: "../assets/images/navigation/ns2_switchboard_home.svg"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    sourceSize: Qt.size(128, 128)
                    layer.enabled: true
                    layer.effect: ColorOverlay {
                        color: suspendRoot.lockInk
                        antialiasing: true
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "HOME Menu"
                color: suspendRoot.lockInk
                font.family: titleFont.name
                font.pixelSize: Math.round(screenheight * 0.029)
                font.weight: Font.Normal
            }

            // 3 Dots appearing progressively below HOME logo as user presses A (1..3)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: vpx(16)
                height: vpx(18)

                Repeater {
                    model: suspendRoot.requiredPresses
                    delegate: Rectangle {
                        property bool lit: index < suspendRoot.pressCount
                        width: vpx(14)
                        height: vpx(14)
                        radius: width / 2
                        color: suspendRoot.lockDotColor
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: lit ? 1.0 : 0.0
                        scale: lit ? 1.0 : 0.35

                        Behavior on opacity { NumberAnimation { duration: 130 } }
                        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }
                    }
                }
            }
        }

        // Bottom Center "(A) Start"
        Row {
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: Math.round(screenheight * 0.095)
            }
            spacing: vpx(12)

            Rectangle {
                width: Math.round(screenheight * 0.052)
                height: width
                radius: width / 2
                color: suspendRoot.lockABadgeBg
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    anchors.centerIn: parent
                    text: "A"
                    color: suspendRoot.lockABadgeInk
                    font.family: titleFont.name
                    font.pixelSize: Math.round(screenheight * 0.028)
                    font.bold: true
                }
            }

            Text {
                text: tr("Start")
                color: suspendRoot.lockInk
                font.family: titleFont.name
                font.pixelSize: Math.round(screenheight * 0.044)
                font.weight: Font.Normal
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: suspendRoot.triggerAdvancePress()
        }
    }

    SequentialAnimation {
        id: pressFeedback
        NumberAnimation {
            target: homeCircleBtn
            property: "scale"
            to: 0.91
            duration: 70
        }
        NumberAnimation {
            target: homeCircleBtn
            property: "scale"
            to: 1.0
            duration: 140
            easing.type: Easing.OutBack
        }
    }

    Keys.onBackPressed: {
        event.accepted = true;
        suspendRoot.pressCount = 0;
        suspendRoot.unlocking = false;
        showHomeScreen();
    }

    Keys.onPressed: {
        if (event.isAutoRepeat) {
            event.accepted = true;
            return;
        }
        if (api.keys.isAccept(event) || event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            event.accepted = true;
            suspendRoot.triggerAdvancePress();
        } else if (api.keys.isCancel(event) || event.key === Qt.Key_B || event.key === Qt.Key_Backspace) {
            event.accepted = true;
            suspendRoot.pressCount = 0;
        }
    }
}
