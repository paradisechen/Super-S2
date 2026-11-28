// skylineOS 2 — BrowserScreen.qml (Netflix Streaming Hub: LaMovie 630+ pages + Fanpelis.to merged, Separate YouTube/Dailymotion HLS, 2-Line Season/Episode, Grid Zoom 4x4/3x3/2x1, Flat Switch OSD Player)
import QtQuick 2.12
import QtQuick.Layouts 1.3
import QtMultimedia 5.9
import QtGraphicalEffects 1.0

FocusScope {
    id: browserRoot
    anchors.fill: parent

    property string homeUrl: "https://lamovie.org"
    property string currentUrl: homeUrl
    property string pageTitle: "Netflix"
    property string searchQuery: ""
    property string inputUrl: searchQuery !== "" ? searchQuery : currentUrl
    property bool isLoading: false
    property bool editingUrl: false
    property string activeTab: "forme" // "forme" | "favorites" | "downloads" | "movies" | "series" | "estrenos" | "tendencias" | "genre" | "search" | "external"
    property string selectedGenre: ""
    property bool categoriesExpanded: false
    property int tabFocusIdx: 0
    property int genreFocusIdx: 0
    property int gridIndex: 0
    property int gridCols: 4 // 4 = 4x4, 3 = 3x3, 2 = 2x1 carousel
    property string focusZone: "grid" // "search" | "tabs" | "genres" | "grid" | "detail" | "seasonPicker" | "episodePicker" | "fullscreenVideo"

    // A-Z Alphabet + Dynamic Pagination & Full LaMovie + Fanpelis + CineJoy Catalog
    property var alphabetLetters: ["All", "#", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    property string activeLetter: "All"
    property int itemsPerPage: gridCols === 4 ? 16 : (gridCols === 3 ? 9 : 2)
    property int currentPage: 0
    property int pendingGridIdx: -1
    property var tabMemory: ({})
    property int moviesApiPage: 1
    property int seriesApiPage: 1
    property int fanMoviesApiPage: 1
    property int fanSeriesApiPage: 1
    property int cinejoyMoviesPage: 1
    property int cinejoySeriesPage: 1
    property int cinejoyEstrenosPage: 1
    property int cinejoyTendenciasPage: 1
    property int lamovieMaxPages: 700
    property int fanpelisMaxPages: 500
    property int cinejoyMaxMoviePages: 500
    property int cinejoyMaxSeriesPages: 500
    property bool hasMoreMovies: true
    property bool hasMoreSeries: true
    property bool hasMoreFanMovies: true
    property bool hasMoreFanSeries: true
    property bool hasMoreCinejoyMovies: true
    property bool hasMoreCinejoySeries: true
    property bool hasMoreCinejoyEstrenos: true
    property bool hasMoreCinejoyTendencias: true
    property bool feedBusy: false

    // Detail + Preview Pause/Play + Audio + Downloads + Native Fullscreen Switch Player
    property bool detailOpen: false
    property var detailItem: ({})
    property string detailSynopsis: ""
    property string detailPreviewUrl: ""
    property string detailPreviewDirectUrl: ""
    property string detailPlayUrl: ""
    property string detailBackdrop: ""
    property bool previewPaused: false
    property bool previewMuted: false
    property bool streamsLoading: false
    property bool fullscreenPending: false
    property bool fullscreenVideo: false
    property bool fsVideoReady: false
    property bool fsTitleOverlayVisible: true
    property bool fsLogoOverlayVisible: true
    property string fullscreenStatusText: ""
    property string activeFullscreenStream: ""
    property int detailBtnIdx: 1 // 0=Preview, 1=Watch, 2=Favorite, 3=Download, 4=Back, 5=Servers, 6=Season, 7=Episode
    property int aspectMode: 0 // 0=Fit, 1=16:9, 2=1:1, 3=Fill
    property bool osdVisible: false
    property int fsControlIdx: 2 // 0=PrevEp, 1=Rewind, 2=PlayPause, 3=FastForward, 4=NextEp, 5=Aspect
    property int seasonPickerIdx: 0
    property int episodePickerIdx: 0
    property real gridAnimOffset: 0
    property int scrubDirection: 0 // -1=rewind, 0=idle, 1=fast-forward

    property var inlineWebView: null
    property var fullWebView: null
    property var nativeWebView: null

    property var savedFavorites: []
    property var savedDownloads: []
    property var continueWatching: []
    property var allStreamItems: []
    ListModel { id: filteredStreamModel }
    ListModel { id: pageStreamModel }
    ListModel { id: seasonsModel }
    ListModel { id: episodesModel }
    ListModel { id: playerSourcesModel }
    property int activeSeason: 1
    property int selectedEpisodeIdx: 0
    property int selectedPlayerIdx: 0
    property bool seasonDropdownOpen: false
    property bool episodeDropdownOpen: false

    // Live LaMovie genre ID mapping
    property var lamovieGenreMap: ({
        "32": "Acción",
        "705": "Action & Adventure",
        "520": "Animación",
        "130": "Aventura",
        "3056": "Bélica",
        "131": "Ciencia Ficción",
        "18": "Comedia",
        "180": "Crimen",
        "164": "Documental",
        "17": "Drama",
        "398": "Familia",
        "229": "Fantasía",
        "165": "Historia",
        "703": "Kids",
        "97": "Misterio",
        "8": "Música",
        "6787": "Película de TV",
        "12485": "Reality",
        "115": "Romance",
        "704": "Sci-Fi & Fantasy",
        "19824": "Soap",
        "33": "Suspense",
        "9532": "Talk",
        "96": "Terror",
        "786": "War & Politics",
        "674": "Western"
    })

    // Live Fanpelis.to genre ID mapping
    property var fanpelisGenreMap: ({
        "52": "Acción",
        "49": "Action & Adventure",
        "47": "Animación",
        "51": "Aventura",
        "224": "Bélica",
        "53": "Ciencia Ficción",
        "104": "Comedia",
        "607": "Crimen",
        "4899": "Documental",
        "50": "Drama",
        "80": "Familia",
        "203": "Fantasía",
        "489": "Historia",
        "46": "Kids",
        "127": "Misterio",
        "365": "Música",
        "105": "Romance",
        "48": "Sci-Fi & Fantasy",
        "318": "Suspense",
        "1263": "Terror",
        "376": "War & Politics",
        "249": "Western"
    })

    property var estrenosItems: []
    property var tendenciasItems: []

    property var topNavItems: [
        { id: "forme",      label: "For Me",      kind: "tab",        icon: "" },
        { id: "movies",     label: "Movies",      kind: "tab",        icon: "" },
        { id: "series",     label: "Series",      kind: "tab",        icon: "" },
        { id: "estrenos",   label: "Estrenos",    kind: "tab",        icon: "" },
        { id: "tendencias", label: "Tendencias",  kind: "tab",        icon: "../assets/images/navigation/flame.svg" },
        { id: "categories", label: "Categorías",  kind: "categories", icon: "" },
        { id: "favorites",  label: "★ Favorites", kind: "tab",        icon: "" },
        { id: "downloads",  label: "↓ Downloads", kind: "tab",        icon: "" }
    ]

    property var genreNavItems: [
        { id: "g_action",    label: "Acción",             genre: "acción|action",               lmIds: "32,705",   fpIds: "52,49" },
        { id: "g_actadv",    label: "Action & Adventure", genre: "action & adventure|aventura", lmIds: "705",      fpIds: "49" },
        { id: "g_anime",     label: "Animación",          genre: "animación|anime",             lmIds: "520",      fpIds: "47" },
        { id: "g_adventure", label: "Aventura",           genre: "aventura|adventure",          lmIds: "130",      fpIds: "51" },
        { id: "g_war",       label: "Bélica",             genre: "bélica|war|guerra",           lmIds: "3056,786", fpIds: "224,376" },
        { id: "g_scifi",     label: "Ciencia Ficción",    genre: "ciencia ficción|sci-fi",      lmIds: "131,704",  fpIds: "53,48" },
        { id: "g_comedy",    label: "Comedia",            genre: "comedia|comedy",              lmIds: "18",       fpIds: "104" },
        { id: "g_crime",     label: "Crimen",             genre: "crimen|crime",                lmIds: "180",      fpIds: "607" },
        { id: "g_doc",       label: "Documental",         genre: "documental|documentary",      lmIds: "164",      fpIds: "4899" },
        { id: "g_drama",     label: "Drama",              genre: "drama",                       lmIds: "17",       fpIds: "50" },
        { id: "g_family",    label: "Familia",            genre: "familia|family|kids",         lmIds: "398,703",  fpIds: "80,46" },
        { id: "g_fantasy",   label: "Fantasía",           genre: "fantasía|fantasy",            lmIds: "229,704",  fpIds: "203,48" },
        { id: "g_history",   label: "Historia",           genre: "historia|history",            lmIds: "165",      fpIds: "489" },
        { id: "g_mystery",   label: "Misterio",           genre: "misterio|mystery",            lmIds: "97",       fpIds: "127" },
        { id: "g_romance",   label: "Romance",            genre: "romance",                     lmIds: "115",      fpIds: "105" },
        { id: "g_suspense",  label: "Suspense",           genre: "suspense|suspenso|thriller",  lmIds: "33",       fpIds: "318" },
        { id: "g_horror",    label: "Terror",             genre: "terror|horror",               lmIds: "96",       fpIds: "1263" },
        { id: "g_western",   label: "Western",            genre: "western",                     lmIds: "674",      fpIds: "249" }
    ]

    property var fallbackCatalog: [
        { id: "102990", slug: "lm-movie-102990", apiSlug: "goldeneye-el-regreso-del-agente", mediaType: "movie", source: "LaMovie", sourceProvider: "lamovie", altId: "", altSlug: "", altProvider: "", feedTag: "", title: "007: GoldenEye", year: "1995", rating: "7.2", genre: "Acción / Aventura", thumb: "https://lamovie.org/wp-content/uploads/2026/11/t7529053159d5e2df0e0c6b3b34fd1e6f.jpg", backdrop: "https://lamovie.org/wp-content/uploads/2026/11/b7529053159d5e2df0e0c6b3b34fd1e6f.jpg", overview: "Bond intenta interceptar el arma espacial GoldenEye antes de que caiga en manos enemigas.", trailerId: "", dmId: "", pageUrl: "https://lamovie.org/peliculas/goldeneye-el-regreso-del-agente/" },
        { id: "14552", slug: "lm-series-14552", apiSlug: "csi-miami-2002", mediaType: "series", source: "LaMovie", sourceProvider: "lamovie", altId: "", altSlug: "", altProvider: "", feedTag: "", title: "CSI: Miami", year: "2002", rating: "7.5", genre: "Crimen / Drama", thumb: "https://lamovie.org/wp-content/uploads/thumbs/806beafe154032a5b818e97b4420ad98_hd.webp", backdrop: "https://lamovie.org/wp-content/uploads/backdrops/806beafe154032a5b818e97b4420ad98.webp", overview: "El equipo forense de Miami investiga casos complejos combinando ciencia avanzada y trabajo de campo.", trailerId: "", dmId: "", pageUrl: "https://lamovie.org/series/csi-miami-2002/" }
    ]

    function decodeEntities(str) {
        return String(str || "")
            .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
            .replace(/&#(\d+);/g, function(_, dec) { return String.fromCharCode(parseInt(dec, 10)); })
            .replace(/&#x([0-9a-fA-F]+);/g, function(_, hex) { return String.fromCharCode(parseInt(hex, 16)); })
            .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&#0?39;|&apos;/g, "'").replace(/&nbsp;/g, " ");
    }

    function normalizeMediaTitleKey(title) {
        return String(title || "")
            .toLowerCase()
            .replace(/[áàäâã]/g, "a")
            .replace(/[éèëê]/g, "e")
            .replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o")
            .replace(/[úùüû]/g, "u")
            .replace(/ñ/g, "n")
            .replace(/\(.*?\)/g, " ")
            .replace(/[^a-z0-9]/g, "");
    }

    function normalizeSearchCompact(text) {
        return String(text || "")
            .toLowerCase()
            .replace(/[áàäâã]/g, "a")
            .replace(/[éèëê]/g, "e")
            .replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o")
            .replace(/[úùüû]/g, "u")
            .replace(/ñ/g, "n")
            .replace(/[^a-z0-9]/g, "");
    }

    function normalizeSearchSpaced(text) {
        return String(text || "")
            .toLowerCase()
            .replace(/[áàäâã]/g, "a")
            .replace(/[éèëê]/g, "e")
            .replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o")
            .replace(/[úùüû]/g, "u")
            .replace(/ñ/g, "n")
            .replace(/[^a-z0-9]+/g, " ")
            .replace(/\s+/g, " ")
            .trim();
    }

    function scoreMediaSearchRelevance(item, rawQuery) {
        var qCompact = normalizeSearchCompact(rawQuery);
        var qSpaced = normalizeSearchSpaced(rawQuery);
        if (!qCompact && !qSpaced) return 1;

        var rawToks = qSpaced.split(" ");
        var qTokens = [];
        var i;
        for (i = 0; i < rawToks.length; i++) {
            if (rawToks[i] && rawToks[i].length >= 1) qTokens.push(rawToks[i]);
        }
        var tCompact = normalizeSearchCompact(item.title || "");
        var tSpaced = normalizeSearchSpaced(item.title || "");
        var tWords = tSpaced !== "" ? tSpaced.split(" ") : [];

        var score = 0;
        if (qCompact !== "" && tCompact === qCompact) {
            score = 1200;
        } else if ((qCompact !== "" && tCompact.indexOf(qCompact) === 0) || (qSpaced !== "" && tSpaced.indexOf(qSpaced) === 0)) {
            score = 850;
        } else if (qSpaced !== "" && (" " + tSpaced + " ").indexOf(" " + qSpaced + " ") >= 0) {
            score = 720;
        } else if (qSpaced !== "" && tSpaced.indexOf(qSpaced) >= 0) {
            score = 540;
        } else if (qCompact !== "" && tCompact.indexOf(qCompact) >= 0) {
            score = 460;
        } else if (qTokens.length > 0) {
            var allMatched = true;
            var partialCnt = 0;
            for (i = 0; i < qTokens.length; i++) {
                var tok = qTokens[i];
                var tokHit = (tCompact.indexOf(tok) >= 0);
                var startHit = false;
                for (var w = 0; w < tWords.length; w++) {
                    if (tWords[w].indexOf(tok) === 0) { startHit = true; break; }
                    if (tWords[w].indexOf(tok) >= 0) tokHit = true;
                }
                if (startHit || tCompact.indexOf(tok) >= 0) partialCnt++;
                else if (!tokHit) allMatched = false;
                if (!startHit && tCompact.indexOf(tok) < 0) allMatched = false;
            }
            if (allMatched) {
                score = 340;
            } else if (qTokens.length > 1 && partialCnt >= Math.ceil(qTokens.length * 0.6)) {
                score = 150 + partialCnt * 20;
            }
        }

        if (score === 0) {
            var oCompact = normalizeSearchCompact(item.overview || "");
            var oSpaced = normalizeSearchSpaced(item.overview || "");
            var gSpaced = normalizeSearchSpaced(item.genre || "");
            if (qCompact !== "" && oCompact.indexOf(qCompact) >= 0) {
                score = 45;
            } else if (qTokens.length > 0) {
                var ovOk = true;
                for (i = 0; i < qTokens.length; i++) {
                    if (oSpaced.indexOf(qTokens[i]) < 0 && gSpaced.indexOf(qTokens[i]) < 0) { ovOk = false; break; }
                }
                if (ovOk) score = 25;
            }
        }

        if (score > 0 && qCompact !== "" && tCompact.length > qCompact.length) {
            score += Math.max(0, 30 - Math.min(30, tCompact.length - qCompact.length));
        }
        return score;
    }

    function getTabMemoryKey() {
        return String(activeTab || "forme") + "::" + String(selectedGenre || "");
    }

    function saveTabMemory() {
        var k = getTabMemoryKey();
        var nextMem = {};
        for (var p in tabMemory) {
            if (Object.prototype.hasOwnProperty.call(tabMemory, p)) nextMem[p] = tabMemory[p];
        }
        nextMem[k] = {
            page: currentPage,
            letter: activeLetter,
            idx: gridIndex
        };
        tabMemory = nextMem;
    }

    function restoreTabMemory(targetTab, targetGenre) {
        var k = String(targetTab || "forme") + "::" + String(targetGenre || "");
        var m = tabMemory[k];
        if (m) {
            activeLetter = m.letter || "All";
            currentPage = Math.max(0, parseInt(m.page, 10) || 0);
            pendingGridIdx = Math.max(0, parseInt(m.idx, 10) || 0);
        } else {
            activeLetter = "All";
            currentPage = 0;
            pendingGridIdx = 0;
        }
    }

    function formatMsTime(ms) {
        var totalSec = Math.max(0, Math.floor((Number(ms) || 0) / 1000));
        var h = Math.floor(totalSec / 3600);
        var m = Math.floor((totalSec % 3600) / 60);
        var s = totalSec % 60;
        var msStr = (m < 10 && h > 0 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
        return h > 0 ? (h + ":" + msStr) : msStr;
    }

    function showFullscreenIntroOverlays() {
        fsTitleOverlayVisible = true;
        fsLogoOverlayVisible = true;
        if (fsVideoReady) {
            fsTitleTimer.restart();
            fsLogoTimer.restart();
        }
    }

    function markFsVideoReady() {
        if (!fullscreenVideo) return;
        if (!fsVideoReady) {
            fsVideoReady = true;
            fsTitleOverlayVisible = true;
            fsLogoOverlayVisible = true;
            fsTitleTimer.restart();
            fsLogoTimer.restart();
        }
    }

    Timer {
        id: fsTitleTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo && browserRoot.fsVideoReady && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState) {
                browserRoot.fsTitleOverlayVisible = false;
            }
        }
    }

    Timer {
        id: fsLogoTimer
        interval: 10000
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo && browserRoot.fsVideoReady && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState) {
                browserRoot.fsLogoOverlayVisible = false;
            }
        }
    }

    Timer {
        id: fsWebReadyFallbackTimer
        interval: 1400
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo) browserRoot.markFsVideoReady();
        }
    }

    Timer {
        id: fsLiveRepeatTimer
        interval: 900000
        repeat: true
        running: browserRoot.fullscreenVideo && browserRoot.fsVideoReady && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState
        onTriggered: {
            if (browserRoot.fullscreenVideo) {
                browserRoot.showFullscreenIntroOverlays();
            }
        }
    }

    function wakePlayerOsd() {
        osdVisible = true;
        osdHideTimer.restart();
        if (fullscreenVideo) {
            fsTitleOverlayVisible = true;
            fsLogoOverlayVisible = true;
            if (fsVideoReady) {
                fsTitleTimer.restart();
                fsLogoTimer.restart();
            }
        }
    }

    function getVisibleFsControls() {
        return episodesModel.count > 1 ? [0, 1, 2, 3, 4, 5] : [1, 2, 3, 5];
    }

    function moveFsControlFocus(dir) {
        var list = getVisibleFsControls();
        if (!osdVisible) {
            fsControlIdx = 2;
            wakePlayerOsd();
            return;
        }
        var pos = list.indexOf(fsControlIdx);
        if (pos < 0) pos = list.indexOf(2);
        var nextPos = (pos + dir + list.length) % list.length;
        fsControlIdx = list[nextPos];
        wakePlayerOsd();
    }

    function activateFsFocusedControl() {
        if (fsControlIdx === 0) playEpisodeOffset(-1);
        else if (fsControlIdx === 1) seekFullscreenRelative(-10000);
        else if (fsControlIdx === 2) toggleFullscreenPlayPause();
        else if (fsControlIdx === 3) seekFullscreenRelative(10000);
        else if (fsControlIdx === 4) playEpisodeOffset(1);
        else if (fsControlIdx === 5) cycleAspectMode();
    }

    Timer {
        id: osdHideTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState && browserRoot.scrubDirection === 0) {
                browserRoot.osdVisible = false;
            }
        }
    }

    function triggerGridSoftSlide(dirSign) {
        gridAnimOffset = dirSign * vpx(46);
        gridSlideBackAnim.restart();
    }

    NumberAnimation {
        id: gridSlideBackAnim
        target: browserRoot
        property: "gridAnimOffset"
        to: 0
        duration: 210
        easing.type: Easing.OutCubic
    }

    function cycleGridZoom() {
        if (gridCols === 4) gridCols = 3;
        else if (gridCols === 3) gridCols = 2;
        else gridCols = 4;
        currentPage = 0;
        gridIndex = 0;
        triggerGridSoftSlide(1);
        rebuildPageSlice();
    }

    function cycleAspectMode() {
        aspectMode = (aspectMode + 1) % 4;
        wakePlayerOsd();
    }

    function seekFullscreenRelative(deltaMs) {
        if (!fullscreenVideo) return;
        wakePlayerOsd();
        try {
            if (fullscreenVideoPlayer && fullscreenVideoPlayer.seekable && fullscreenVideoPlayer.duration > 0) {
                var nextPos = Math.max(0, Math.min(fullscreenVideoPlayer.duration - 500, fullscreenVideoPlayer.position + deltaMs));
                fullscreenVideoPlayer.seek(nextPos);
            }
        } catch (e) {}
    }

    function toggleFullscreenPlayPause() {
        if (!fullscreenVideo) return;
        wakePlayerOsd();
        try {
            if (fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState) {
                fullscreenVideoPlayer.pause();
            } else {
                fullscreenVideoPlayer.play();
            }
        } catch (e) {}
    }

    function startCassetteScrub(dir) {
        if (!fullscreenVideo) return;
        scrubDirection = dir;
        wakePlayerOsd();
        if (dir !== 0 && !cassetteScrubTimer.running) cassetteScrubTimer.start();
        else if (dir === 0) cassetteScrubTimer.stop();
    }

    function stopCassetteScrub() {
        scrubDirection = 0;
        cassetteScrubTimer.stop();
    }

    Timer {
        id: cassetteScrubTimer
        interval: 65
        repeat: true
        onTriggered: {
            if (!browserRoot.fullscreenVideo || browserRoot.scrubDirection === 0) {
                stop();
                return;
            }
            browserRoot.wakePlayerOsd();
            try {
                if (fullscreenVideoPlayer && fullscreenVideoPlayer.seekable && fullscreenVideoPlayer.duration > 0) {
                    var step = browserRoot.scrubDirection * 2400;
                    var nextP = Math.max(0, Math.min(fullscreenVideoPlayer.duration - 400, fullscreenVideoPlayer.position + step));
                    fullscreenVideoPlayer.seek(nextP);
                }
            } catch (e) {}
        }
    }

    function playEpisodeOffset(delta) {
        if (!episodesModel || episodesModel.count === 0) return;
        var nextIdx = selectedEpisodeIdx + delta;
        if (nextIdx < 0 || nextIdx >= episodesModel.count) return;
        var ep = episodesModel.get(nextIdx);
        if (!ep || !ep.eid) return;
        selectedEpisodeIdx = nextIdx;
        detailPlayUrl = "";
        streamsLoading = true;
        fullscreenPending = true;
        fullscreenStatusText = tr("Loading episode ") + (nextIdx + 1) + "...";
        stopCassetteScrub();
        wakePlayerOsd();
        loadPlayerSourcesByPostId(ep.eid, detailItem.title, true, detailItem.sourceProvider || "lamovie");
    }

    function loadSavedFavorites() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("BROWSER_FAVORITES")) ? String(api.memory.get("BROWSER_FAVORITES")) : "[]";
        var arr = [];
        try {
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) arr = parsed;
        } catch (e) { arr = []; }
        savedFavorites = arr;
    }

    function loadSavedDownloads() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("NETFLIX_DOWNLOADS")) ? String(api.memory.get("NETFLIX_DOWNLOADS")) : "[]";
        var arr = [];
        try {
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) arr = parsed;
        } catch (e) { arr = []; }
        savedDownloads = arr;
    }

    function isDownloadedItem(slugOrUrl) {
        for (var i = 0; i < savedDownloads.length; i++) {
            var it = savedDownloads[i];
            if (it && (it.slug === slugOrUrl || it.url === slugOrUrl)) return true;
        }
        return false;
    }

    function toggleDownloadItem() {
        var target = detailOpen ? detailItem : (pageStreamModel.count > 0 && gridIndex < pageStreamModel.count ? pageStreamModel.get(gridIndex) : null);
        if (!target) return;
        var key = String(target.slug || target.pageUrl || target.title || "");
        if (key === "") return;
        var dlDir = (typeof settings !== "undefined" && settings.downloadsLocation) ? String(settings.downloadsLocation) : "/storage/emulated/0/Download/ParadiseTV";
        var next = [];
        var found = false;
        for (var i = 0; i < savedDownloads.length; i++) {
            var d = savedDownloads[i];
            if (!d) continue;
            if (d.slug === key || d.url === key) { found = true; }
            else { next.push(d); }
        }
        if (!found) {
            next.unshift({
                id: String(target.id || ""),
                slug: String(target.slug || key),
                apiSlug: String(target.apiSlug || ""),
                url: String(target.pageUrl || key),
                label: String(target.title || key),
                title: String(target.title || key),
                mediaType: String(target.mediaType || "movie"),
                source: String(target.source || "LaMovie"),
                sourceProvider: String(target.sourceProvider || "lamovie"),
                altId: String(target.altId || ""),
                altSlug: String(target.altSlug || ""),
                altProvider: String(target.altProvider || ""),
                year: String(target.year || ""),
                rating: String(target.rating || ""),
                genre: String(target.genre || ""),
                thumb: String(target.thumb || ""),
                backdrop: String(target.backdrop || target.thumb || ""),
                overview: String(target.overview || ""),
                trailerId: String(target.trailerId || ""),
                dmId: String(target.dmId || ""),
                pageUrl: String(target.pageUrl || key),
                savedDir: dlDir,
                savedAt: Date.now()
            });
        }
        savedDownloads = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_DOWNLOADS", JSON.stringify(next)); } catch (eD) {}
        }
        if (activeTab === "downloads") rebuildFilteredStream();
    }

    function loadContinueWatching() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("NETFLIX_HISTORY")) ? String(api.memory.get("NETFLIX_HISTORY")) : "[]";
        var arr = [];
        try {
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) arr = parsed;
        } catch (e) { arr = []; }
        continueWatching = arr;
    }

    function recordContinueWatching(item) {
        if (!item || !item.title) return;
        var key = String(item.slug || item.pageUrl || item.title);
        var next = [{
            id: String(item.id || ""),
            slug: key,
            apiSlug: String(item.apiSlug || ""),
            mediaType: String(item.mediaType || "movie"),
            source: String(item.source || "LaMovie"),
            sourceProvider: String(item.sourceProvider || "lamovie"),
            altId: String(item.altId || ""),
            altSlug: String(item.altSlug || ""),
            altProvider: String(item.altProvider || ""),
            title: String(item.title || ""),
            year: String(item.year || ""),
            rating: String(item.rating || ""),
            genre: String(item.genre || ""),
            thumb: String(item.thumb || item.backdrop || ""),
            backdrop: String(item.backdrop || item.thumb || ""),
            overview: String(item.overview || ""),
            trailerId: String(item.trailerId || ""),
            dmId: String(item.dmId || ""),
            pageUrl: String(item.pageUrl || "https://lamovie.org")
        }];
        for (var i = 0; i < continueWatching.length && next.length < 24; i++) {
            var cur = continueWatching[i];
            if (cur && cur.slug !== key) next.push(cur);
        }
        continueWatching = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_HISTORY", JSON.stringify(next)); } catch (e) {}
        }
    }

    function isFavoriteItem(slugOrUrl) {
        for (var i = 0; i < savedFavorites.length; i++) {
            var it = savedFavorites[i];
            if (it && (it.slug === slugOrUrl || it.url === slugOrUrl)) return true;
        }
        return false;
    }

    function toggleFavorite() {
        var target = detailOpen ? detailItem : (pageStreamModel.count > 0 && gridIndex < pageStreamModel.count ? pageStreamModel.get(gridIndex) : null);
        if (!target) return;
        var key = String(target.slug || target.pageUrl || target.title || "");
        if (key === "") return;
        var next = [];
        var found = false;
        for (var i = 0; i < savedFavorites.length; i++) {
            var f = savedFavorites[i];
            if (!f) continue;
            if (f.slug === key || f.url === key) { found = true; }
            else { next.push(f); }
        }
        if (!found) {
            next.unshift({
                id: String(target.id || ""),
                slug: String(target.slug || key),
                apiSlug: String(target.apiSlug || ""),
                url: String(target.pageUrl || key),
                label: String(target.title || key),
                title: String(target.title || key),
                mediaType: String(target.mediaType || "movie"),
                source: String(target.source || "LaMovie"),
                sourceProvider: String(target.sourceProvider || "lamovie"),
                altId: String(target.altId || ""),
                altSlug: String(target.altSlug || ""),
                altProvider: String(target.altProvider || ""),
                year: String(target.year || ""),
                rating: String(target.rating || ""),
                genre: String(target.genre || ""),
                thumb: String(target.thumb || ""),
                backdrop: String(target.backdrop || target.thumb || ""),
                overview: String(target.overview || ""),
                trailerId: String(target.trailerId || ""),
                dmId: String(target.dmId || ""),
                pageUrl: String(target.pageUrl || key)
            });
        }
        savedFavorites = next;
        if (typeof api !== "undefined" && api.memory) {
            api.memory.set("BROWSER_FAVORITES", JSON.stringify(next));
        }
        if (activeTab === "favorites") rebuildFilteredStream();
    }

    function normalizeMediaImage(rawPath, siteOrigin) {
        var p = String(rawPath || "").trim();
        if (p === "") return "";
        if (p.indexOf("http://") === 0 || p.indexOf("https://") === 0) return p;
        if (p.indexOf("//") === 0) return "https:" + p;
        if (siteOrigin === "fanpelis") {
            return "https://fanpelis.to/wp-content/uploads" + (p.indexOf("/") === 0 ? p : "/" + p);
        }
        return "https://lamovie.org/wp-content/uploads" + (p.indexOf("/") === 0 ? p : "/" + p);
    }

    function parseProviderList(jsonText, mediaType, providerName) {
        var out = [];
        var isFp = (providerName === "fanpelis");
        var totalPagesOut = 0;
        try {
            var parsed = JSON.parse(jsonText);
            if (parsed && parsed.data && parsed.data.pagination) {
                var pg = parsed.data.pagination;
                totalPagesOut = parseInt(pg.last_page || pg.totalPages || pg.total_pages || 0, 10) || 0;
            }
            var posts = (parsed && parsed.data && Array.isArray(parsed.data.posts)) ? parsed.data.posts
                      : (parsed && Array.isArray(parsed.posts) ? parsed.posts
                      : (Array.isArray(parsed) ? parsed : []));
            for (var i = 0; i < posts.length; i++) {
                var p = posts[i];
                if (!p) continue;
                var pid = String(p._id || p.id || p.slug || i);
                var title = decodeEntities(p.title || p.name || "");
                if (title === "") continue;
                var rawType = String(p.type || p.post_type || "").toLowerCase();
                var resolvedType = (rawType === "tvshows" || rawType === "series" || mediaType === "series") ? "series" : "movie";
                var imgs = p.images || {};
                var poster = normalizeMediaImage(imgs.poster || p.poster || p.image || "", providerName);
                var back = normalizeMediaImage(imgs.backdrop || p.backdrop || imgs.poster || p.poster || "", providerName);
                var yr = p.release_date ? String(p.release_date).slice(0, 4) : (p.year ? String(p.year) : "");
                var rate = p.rating ? String(p.rating) : (p.vote_average ? Number(p.vote_average).toFixed(1) : "");
                var gmap = isFp ? fanpelisGenreMap : lamovieGenreMap;
                var genreStr = resolvedType === "series" ? "Series" : "Películas";
                if (Array.isArray(p.genres) && p.genres.length > 0) {
                    var gnames = [];
                    for (var g = 0; g < Math.min(3, p.genres.length); g++) {
                        var gv = p.genres[g];
                        var gName = "";
                        if (typeof gv === "number" || typeof gv === "string") {
                            gName = gmap[String(gv)] || lamovieGenreMap[String(gv)] || (typeof gv === "string" && isNaN(Number(gv)) ? gv : "");
                        } else if (gv && gv.name) {
                            gName = String(gv.name);
                        }
                        if (gName !== "") gnames.push(gName);
                    }
                    if (gnames.length > 0) genreStr = gnames.join(" / ");
                }
                var slugVal = String(p.slug || pid);
                var prefix = isFp ? "fp-" : "lm-";
                var originBase = isFp ? "https://fanpelis.to/" : "https://lamovie.org/";
                out.push({
                    id: pid,
                    slug: prefix + resolvedType + "-" + pid,
                    apiSlug: slugVal,
                    mediaType: resolvedType,
                    source: isFp ? "Fanpelis" : "LaMovie",
                    sourceProvider: isFp ? "fanpelis" : "lamovie",
                    altId: "",
                    altSlug: "",
                    altProvider: "",
                    feedTag: "",
                    title: title,
                    year: yr,
                    rating: rate,
                    genre: genreStr,
                    thumb: poster || back,
                    backdrop: back || poster,
                    overview: decodeEntities(p.overview || p.description || (title + " disponible en streaming HD.")),
                    trailerId: String(p.trailer || p.youtube_id || ""),
                    dmId: "",
                    pageUrl: originBase + (resolvedType === "series" ? "series/" : "peliculas/") + slugVal + "/"
                });
            }
        } catch (e) {}
        return { items: out, totalPages: totalPagesOut };
    }

    function buildCineJoyImage(rel, isBackdrop) {
        var clean = String(rel || "").trim();
        if (clean === "") return "";
        if (clean.indexOf("http://") === 0 || clean.indexOf("https://") === 0) return clean;
        if (clean.indexOf("//") === 0) return "https:" + clean;
        return (isBackdrop ? "https://image.tmdb.org/t/p/w780" : "https://image.tmdb.org/t/p/w500") + (clean.indexOf("/") === 0 ? clean : "/" + clean);
    }

    function parseCineJoyList(jsonText, fallbackType, feedTagName) {
        var out = [];
        var totalPagesOut = 0;
        var tmdbGenreNames = {
            "28": "Acción", "12": "Aventura", "16": "Animación", "35": "Comedia", "80": "Crimen",
            "99": "Documental", "18": "Drama", "10751": "Familia", "14": "Fantasía", "36": "Historia",
            "27": "Terror", "10402": "Música", "9648": "Misterio", "10749": "Romance", "878": "Ciencia Ficción",
            "53": "Suspense", "10752": "Bélica", "37": "Western", "10759": "Action & Adventure",
            "10762": "Kids", "10765": "Sci-Fi & Fantasy"
        };
        try {
            var parsed = JSON.parse(jsonText);
            var posts = (parsed && Array.isArray(parsed.results)) ? parsed.results : [];
            totalPagesOut = parseInt(parsed && parsed.total_pages ? parsed.total_pages : 0, 10) || 0;
            for (var i = 0; i < posts.length; i++) {
                var p = posts[i];
                if (!p || p.media_type === "person") continue;
                var pid = String(p.id || "");
                var title = decodeEntities(p.title || p.name || p.original_title || p.original_name || "");
                if (title === "" || pid === "") continue;
                var isSer = (p.media_type === "tv") || (!p.title && Boolean(p.name)) || (fallbackType === "series");
                var resolvedType = isSer ? "series" : "movie";
                var poster = buildCineJoyImage(p.poster_path || "", false);
                var back = buildCineJoyImage(p.backdrop_path || p.poster_path || "", true);
                var relStr = String(p.release_date || p.first_air_date || "");
                var ym = relStr.match(/(19|20)\d{2}/) || title.match(/(19|20)\d{2}/);
                var yr = ym ? ym[0] : "";
                var rate = (p.vote_average !== undefined && p.vote_average !== null && Number(p.vote_average) > 0) ? Number(p.vote_average).toFixed(1) : "";
                var genreStr = isSer ? "Series" : "Películas";
                if (Array.isArray(p.genre_ids) && p.genre_ids.length > 0) {
                    var gn = [];
                    for (var g = 0; g < Math.min(3, p.genre_ids.length); g++) {
                        var gLbl = tmdbGenreNames[String(p.genre_ids[g])];
                        if (gLbl) gn.push(gLbl);
                    }
                    if (gn.length > 0) genreStr = gn.join(" / ");
                }
                var absPage = "https://cinejoy.pk/" + (isSer ? "tv/" : "movie/") + pid;
                out.push({
                    id: pid,
                    slug: "cj-" + resolvedType + "-" + pid,
                    apiSlug: pid,
                    mediaType: resolvedType,
                    source: "CineJoy",
                    sourceProvider: "cinejoy",
                    altId: "",
                    altSlug: "",
                    altProvider: "",
                    feedTag: String(feedTagName || ""),
                    title: title,
                    year: yr,
                    rating: rate,
                    genre: genreStr,
                    thumb: poster || back,
                    backdrop: back || poster,
                    overview: decodeEntities(p.overview || (title + " disponible en CineJoy.")),
                    trailerId: "",
                    dmId: "",
                    pageUrl: absPage
                });
            }
        } catch (e) {}
        return { items: out, totalPages: totalPagesOut };
    }

    function appendCineJoySectionPool(added, targetPropName) {
        if (!added || added.length === 0) return;
        var cur = targetPropName === "estrenos" ? estrenosItems.slice(0) : tendenciasItems.slice(0);
        var seen = {};
        var i;
        for (i = 0; i < cur.length; i++) {
            if (cur[i] && cur[i].slug) seen[cur[i].slug] = true;
        }
        for (i = 0; i < added.length; i++) {
            if (added[i] && added[i].slug && !seen[added[i].slug]) {
                seen[added[i].slug] = true;
                cur.push(added[i]);
            }
        }
        if (targetPropName === "estrenos") estrenosItems = cur;
        else tendenciasItems = cur;
    }

    function mergeStreamItems(added) {
        if (!added || added.length === 0) return;
        var merged = [];
        var bySlug = {};
        var byTitleKey = {};
        var i;
        for (i = 0; i < allStreamItems.length; i++) {
            var existing = allStreamItems[i];
            if (!existing || existing.mediaType === "youtube") continue;
            merged.push(existing);
        }
        for (i = 0; i < merged.length; i++) {
            var cur = merged[i];
            bySlug[cur.slug] = i;
            var tk = cur.mediaType + "::" + normalizeMediaTitleKey(cur.title) + "::" + String(cur.year || "");
            byTitleKey[tk] = i;
            var tkNoYr = cur.mediaType + "::" + normalizeMediaTitleKey(cur.title);
            if (byTitleKey[tkNoYr] === undefined) byTitleKey[tkNoYr] = i;
        }
        for (var j = 0; j < added.length; j++) {
            var item = added[j];
            if (!item || !item.slug || item.mediaType === "youtube") continue;
            if (bySlug[item.slug] !== undefined) {
                var sIdx = bySlug[item.slug];
                if ((!merged[sIdx].thumb || merged[sIdx].thumb === "") && item.thumb) merged[sIdx].thumb = item.thumb;
                if ((!merged[sIdx].backdrop || merged[sIdx].backdrop === "") && item.backdrop) merged[sIdx].backdrop = item.backdrop;
                if (item.feedTag && String(merged[sIdx].feedTag || "").indexOf(item.feedTag) < 0) {
                    merged[sIdx].feedTag = String(merged[sIdx].feedTag || "") + " " + item.feedTag;
                }
                continue;
            }
            var exactKey = item.mediaType + "::" + normalizeMediaTitleKey(item.title) + "::" + String(item.year || "");
            var fallbackKey = item.mediaType + "::" + normalizeMediaTitleKey(item.title);
            var dedupIdx = byTitleKey[exactKey];
            if (dedupIdx === undefined && item.year === "") dedupIdx = byTitleKey[fallbackKey];
            if (dedupIdx !== undefined) {
                var target = merged[dedupIdx];
                if (target.sourceProvider !== item.sourceProvider && target.altId === "") {
                    target.altId = item.id;
                    target.altSlug = item.apiSlug || item.slug;
                    target.altProvider = item.sourceProvider;
                    if (String(target.source || "").indexOf(item.source || "") < 0) {
                        target.source = String(target.source || "LaMovie") + " · " + String(item.source || "");
                    }
                }
                if (item.feedTag && String(target.feedTag || "").indexOf(item.feedTag) < 0) {
                    target.feedTag = String(target.feedTag || "") + " " + item.feedTag;
                }
                if ((!target.thumb || target.thumb === "") && item.thumb) target.thumb = item.thumb;
                if ((!target.backdrop || target.backdrop === "") && item.backdrop) target.backdrop = item.backdrop;
                if ((!target.overview || target.overview.indexOf("disponible en streaming") >= 0) && item.overview) target.overview = item.overview;
                if (target.trailerId === "" && item.trailerId) target.trailerId = item.trailerId;
            } else {
                var newIdx = merged.length;
                bySlug[item.slug] = newIdx;
                var nk = item.mediaType + "::" + normalizeMediaTitleKey(item.title) + "::" + String(item.year || "");
                byTitleKey[nk] = newIdx;
                var nk2 = item.mediaType + "::" + normalizeMediaTitleKey(item.title);
                if (byTitleKey[nk2] === undefined) byTitleKey[nk2] = newIdx;
                merged.push(item);
            }
        }
        allStreamItems = merged;
        if (typeof api !== "undefined" && api.memory && merged.length > 4) {
            try {
                api.memory.set("STREAM_CACHE_V5", JSON.stringify({ ts: Date.now(), items: merged.slice(0, 320) }));
            } catch (eC) {}
        }
        rebuildFilteredStream();
    }

    function getActiveGenreIds(provider) {
        if (activeTab !== "genre") return "";
        for (var i = 0; i < genreNavItems.length; i++) {
            var it = genreNavItems[i];
            if (it && it.genre === selectedGenre) {
                return provider === "fanpelis" ? (it.fpIds || "") : (it.lmIds || "");
            }
        }
        return "";
    }

    function fetchLaMovieFeed(endpoint, mediaType, onDone) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhr.status >= 200 && xhr.status < 400 && xhr.responseText) {
                var parsed = parseProviderList(xhr.responseText, mediaType, "lamovie");
                if (parsed.totalPages > 0) lamovieMaxPages = parsed.totalPages;
                addedCount = parsed.items.length;
                if (addedCount > 0) mergeStreamItems(parsed.items);
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhr.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhr.open("GET", "https://lamovie.org/wp-api/v1/" + endpoint);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.send();
    }

    function fetchFanpelisFeed(endpoint, mediaType, onDone) {
        var xhrF = new XMLHttpRequest();
        xhrF.onreadystatechange = function() {
            if (xhrF.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhrF.status >= 200 && xhrF.status < 400 && xhrF.responseText) {
                var parsed = parseProviderList(xhrF.responseText, mediaType, "fanpelis");
                if (parsed.totalPages > 0) fanpelisMaxPages = parsed.totalPages;
                addedCount = parsed.items.length;
                if (addedCount > 0) mergeStreamItems(parsed.items);
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhrF.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrF.open("GET", "https://fanpelis.to/api/rest/" + endpoint);
        xhrF.setRequestHeader("Accept", "application/json");
        xhrF.send();
    }

    function fetchCineJoyFeed(endpoint, mediaType, feedTagName, onDone) {
        var xhrC = new XMLHttpRequest();
        xhrC.onreadystatechange = function() {
            if (xhrC.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhrC.status >= 200 && xhrC.status < 400 && xhrC.responseText) {
                var parsedC = parseCineJoyList(xhrC.responseText, mediaType, feedTagName);
                if (parsedC.totalPages > 0) {
                    if (endpoint.indexOf("discover/movie") === 0) cinejoyMaxMoviePages = Math.min(500, Math.max(cinejoyMaxMoviePages, parsedC.totalPages));
                    else if (endpoint.indexOf("discover/tv") === 0) cinejoyMaxSeriesPages = Math.min(500, Math.max(cinejoyMaxSeriesPages, parsedC.totalPages));
                }
                addedCount = parsedC.items.length;
                if (addedCount > 0) {
                    if (feedTagName === "estrenos" || feedTagName === "tendencias") {
                        appendCineJoySectionPool(parsedC.items, feedTagName);
                    }
                    mergeStreamItems(parsedC.items);
                }
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhrC.onerror = function() { if (typeof onDone === "function") onDone(0); };
        var sep = endpoint.indexOf("?") >= 0 ? "&" : "?";
        xhrC.open("GET", "https://api.themoviedb.org/3/" + endpoint + sep + "api_key=8476a7ab80ad76f0936744df0430e67c&language=es-MX");
        xhrC.setRequestHeader("Accept", "application/json");
        xhrC.send();
    }

    function loadMoreStreamingFeeds() {
        if (feedBusy) return;
        var wantLmMovies = (activeTab === "movies" || activeTab === "forme" || activeTab === "genre") && hasMoreMovies;
        var wantLmSeries = (activeTab === "series" || activeTab === "forme" || activeTab === "genre") && hasMoreSeries;
        var wantFpMovies = (activeTab === "movies" || activeTab === "forme" || activeTab === "genre") && hasMoreFanMovies;
        var wantFpSeries = (activeTab === "series" || activeTab === "forme" || activeTab === "genre") && hasMoreFanSeries;
        var wantCjMovies = (activeTab === "movies" || activeTab === "forme" || activeTab === "genre") && hasMoreCinejoyMovies;
        var wantCjSeries = (activeTab === "series" || activeTab === "forme" || activeTab === "genre") && hasMoreCinejoySeries;
        var wantCjEstrenos = (activeTab === "estrenos") && hasMoreCinejoyEstrenos;
        var wantCjTendencias = (activeTab === "tendencias") && hasMoreCinejoyTendencias;
        if (!wantLmMovies && !wantLmSeries && !wantFpMovies && !wantFpSeries && !wantCjMovies && !wantCjSeries && !wantCjEstrenos && !wantCjTendencias) return;

        feedBusy = true;
        var lmG = getActiveGenreIds("lamovie");
        var fpG = getActiveGenreIds("fanpelis");
        var lmGSuf = lmG !== "" ? ("&genres=" + encodeURIComponent(lmG)) : "";
        var fpGSuf = fpG !== "" ? ("&genres=" + encodeURIComponent(fpG)) : "";

        var pending = (wantLmMovies ? 1 : 0) + (wantLmSeries ? 1 : 0) + (wantFpMovies ? 1 : 0) + (wantFpSeries ? 1 : 0)
                    + (wantCjMovies ? 1 : 0) + (wantCjSeries ? 1 : 0) + (wantCjEstrenos ? 1 : 0) + (wantCjTendencias ? 1 : 0);
        var finishOne = function() {
            pending--;
            if (pending <= 0) { feedBusy = false; isLoading = false; }
        };
        if (wantLmMovies) {
            moviesApiPage += 1;
            fetchLaMovieFeed("listing/movies?page=" + moviesApiPage + "&postsPerPage=24&postType=movies&orderBy=latest&order=desc" + lmGSuf, "movie", function(cnt) {
                if (cnt === 0 || moviesApiPage >= lamovieMaxPages) hasMoreMovies = false;
                finishOne();
            });
        }
        if (wantLmSeries) {
            seriesApiPage += 1;
            fetchLaMovieFeed("listing/tvshows?page=" + seriesApiPage + "&postsPerPage=24&postType=tvshows&orderBy=latest&order=desc" + lmGSuf, "series", function(cnt) {
                if (cnt === 0 || seriesApiPage >= lamovieMaxPages) hasMoreSeries = false;
                finishOne();
            });
        }
        if (wantFpMovies) {
            fanMoviesApiPage += 1;
            fetchFanpelisFeed("listing?page=" + fanMoviesApiPage + "&posts_per_page=24&post_type=movies&order_by=latest&order=desc" + fpGSuf, "movie", function(cnt) {
                if (cnt === 0 || fanMoviesApiPage >= fanpelisMaxPages) hasMoreFanMovies = false;
                finishOne();
            });
        }
        if (wantFpSeries) {
            fanSeriesApiPage += 1;
            fetchFanpelisFeed("listing?page=" + fanSeriesApiPage + "&posts_per_page=24&post_type=tvshows&order_by=latest&order=desc" + fpGSuf, "series", function(cnt) {
                if (cnt === 0 || fanSeriesApiPage >= fanpelisMaxPages) hasMoreFanSeries = false;
                finishOne();
            });
        }
        if (wantCjMovies) {
            cinejoyMoviesPage += 1;
            fetchCineJoyFeed("discover/movie?sort_by=popularity.desc&page=" + cinejoyMoviesPage, "movie", "", function(cnt) {
                if (cnt === 0 || cinejoyMoviesPage >= cinejoyMaxMoviePages) hasMoreCinejoyMovies = false;
                finishOne();
            });
        }
        if (wantCjSeries) {
            cinejoySeriesPage += 1;
            fetchCineJoyFeed("discover/tv?sort_by=popularity.desc&page=" + cinejoySeriesPage, "series", "", function(cnt) {
                if (cnt === 0 || cinejoySeriesPage >= cinejoyMaxSeriesPages) hasMoreCinejoySeries = false;
                finishOne();
            });
        }
        if (wantCjEstrenos) {
            cinejoyEstrenosPage += 1;
            fetchCineJoyFeed("movie/now_playing?page=" + cinejoyEstrenosPage, "movie", "estrenos", function(cnt) {
                if (cnt === 0) hasMoreCinejoyEstrenos = false;
                finishOne();
            });
        }
        if (wantCjTendencias) {
            cinejoyTendenciasPage += 1;
            fetchCineJoyFeed("trending/all/week?page=" + cinejoyTendenciasPage, "movie", "tendencias", function(cnt) {
                if (cnt === 0) hasMoreCinejoyTendencias = false;
                finishOne();
            });
        }
    }

    function fetchMultiSourceSearch(q) {
        if (!q || q === "") return;
        isLoading = true;
        var spaced = normalizeSearchSpaced(q);
        var compact = normalizeSearchCompact(q);
        var variants = [q];
        if (spaced !== "" && spaced !== q.toLowerCase()) variants.push(spaced);
        if (compact !== "" && compact !== q.toLowerCase() && compact !== spaced) variants.push(compact);

        var searchPages = 3;
        var pending = (searchPages * 2) + (variants.length * 3);
        var markDone = function() {
            pending--;
            if (pending <= 0) isLoading = false;
        };
        var sendSearchRequest = function(url, providerName) {
            var xhrQ = new XMLHttpRequest();
            xhrQ.onreadystatechange = function() {
                if (xhrQ.readyState !== XMLHttpRequest.DONE) return;
                if (xhrQ.status >= 200 && xhrQ.status < 400 && xhrQ.responseText) {
                    if (providerName === "cinejoy") {
                        var parsedCj = parseCineJoyList(xhrQ.responseText, "movie", "");
                        if (parsedCj.items.length > 0) mergeStreamItems(parsedCj.items);
                    } else {
                        var parsedQ = parseProviderList(xhrQ.responseText, "movie", providerName);
                        if (parsedQ.items.length > 0) mergeStreamItems(parsedQ.items);
                    }
                }
                markDone();
            };
            xhrQ.onerror = function() { markDone(); };
            xhrQ.open("GET", url);
            xhrQ.setRequestHeader("Accept", "application/json");
            xhrQ.send();
        };
        for (var p = 1; p <= searchPages; p++) {
            sendSearchRequest("https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(q) + "&postType=any&postsPerPage=48&page=" + p, "lamovie");
            sendSearchRequest("https://fanpelis.to/api/rest/search?q=" + encodeURIComponent(q) + "&post_type=any&posts_per_page=48&page=" + p, "fanpelis");
        }
        for (var vi = 0; vi < variants.length; vi++) {
            var vq = variants[vi];
            sendSearchRequest("https://api.themoviedb.org/3/search/multi?api_key=8476a7ab80ad76f0936744df0430e67c&language=es-MX&query=" + encodeURIComponent(vq), "cinejoy");
            sendSearchRequest("https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(vq) + "&postType=any&postsPerPage=32&page=1", "lamovie");
            sendSearchRequest("https://fanpelis.to/api/rest/search?q=" + encodeURIComponent(vq) + "&post_type=any&posts_per_page=32&page=1", "fanpelis");
        }
    }

    function matchesLetter(title, letter) {
        if (!letter || letter === "All") return true;
        var clean = String(title || "").trim();
        if (clean === "") return letter === "#";
        var first = clean.charAt(0).toUpperCase();
        if (letter === "#") return !/^[A-Z]$/.test(first);
        return first === String(letter).toUpperCase();
    }

    function stepAlphabetLetter(dir) {
        var idx = alphabetLetters.indexOf(activeLetter);
        if (idx < 0) idx = 0;
        var nextIdx = (idx + dir + alphabetLetters.length) % alphabetLetters.length;
        activeLetter = alphabetLetters[nextIdx];
        currentPage = 0;
        pendingGridIdx = 0;
        rebuildFilteredStream();
        if (filteredStreamModel.count < 8 && hasAnyMoreFeeds()) loadMoreStreamingFeeds();
    }

    function selectAlphabetLetter(letter) {
        activeLetter = letter;
        currentPage = 0;
        pendingGridIdx = 0;
        rebuildFilteredStream();
        if (filteredStreamModel.count < 8 && hasAnyMoreFeeds()) loadMoreStreamingFeeds();
    }

    function hasAnyMoreFeeds() {
        if (activeTab === "favorites" || activeTab === "downloads" || activeTab === "search") return false;
        if (activeTab === "estrenos") return hasMoreCinejoyEstrenos;
        if (activeTab === "tendencias") return hasMoreCinejoyTendencias;
        return hasMoreMovies || hasMoreSeries || hasMoreFanMovies || hasMoreFanSeries || hasMoreCinejoyMovies || hasMoreCinejoySeries;
    }

    function totalPages() {
        return Math.max(1, Math.ceil(filteredStreamModel.count / itemsPerPage));
    }

    function rebuildPageSlice() {
        pageStreamModel.clear();
        var tp = totalPages();
        if (currentPage >= tp) currentPage = tp - 1;
        if (currentPage < 0) currentPage = 0;
        var start = currentPage * itemsPerPage;
        var end = Math.min(filteredStreamModel.count, start + itemsPerPage);
        for (var i = start; i < end; i++) {
            pageStreamModel.append(filteredStreamModel.get(i));
        }
        if (pendingGridIdx >= 0) {
            if (pageStreamModel.count > 0) {
                gridIndex = Math.min(pageStreamModel.count - 1, Math.max(0, pendingGridIdx));
            } else {
                gridIndex = 0;
            }
            pendingGridIdx = -1;
        } else if (gridIndex >= pageStreamModel.count) {
            gridIndex = Math.max(0, pageStreamModel.count - 1);
        }
    }

    function nextPage() {
        var tp = totalPages();
        if (currentPage + 1 < tp) {
            triggerGridSoftSlide(1);
            currentPage += 1;
            if (pendingGridIdx < 0) pendingGridIdx = 0;
            rebuildPageSlice();
            if (currentPage + 2 >= tp && hasAnyMoreFeeds()) {
                loadMoreStreamingFeeds();
            }
        } else if (hasAnyMoreFeeds()) {
            loadMoreStreamingFeeds();
        }
    }

    function prevPage() {
        if (currentPage > 0) {
            triggerGridSoftSlide(-1);
            currentPage -= 1;
            if (pendingGridIdx < 0) pendingGridIdx = 0;
            rebuildPageSlice();
        }
    }

    function rebuildFilteredStream() {
        filteredStreamModel.clear();
        var src = [];
        var i;
        if (activeTab === "favorites") {
            for (i = 0; i < savedFavorites.length; i++) {
                var fav = savedFavorites[i];
                if (!fav) continue;
                if (!matchesLetter(fav.title || fav.label || "", activeLetter)) continue;
                src.push({
                    id: fav.id || fav.slug || String(i),
                    slug: fav.slug || fav.url || String(i),
                    apiSlug: fav.apiSlug || fav.slug || "",
                    mediaType: fav.mediaType || "movie",
                    source: fav.source || "Favorite",
                    sourceProvider: fav.sourceProvider || "lamovie",
                    altId: fav.altId || "",
                    altSlug: fav.altSlug || "",
                    altProvider: fav.altProvider || "",
                    feedTag: String(fav.feedTag || ""),
                    title: fav.title || fav.label || "Favorite",
                    year: fav.year || "",
                    rating: fav.rating || "",
                    genre: fav.genre || "Favorite",
                    thumb: fav.thumb || fav.backdrop || "",
                    backdrop: fav.backdrop || fav.thumb || "",
                    overview: fav.overview || "",
                    trailerId: fav.trailerId || "",
                    dmId: fav.dmId || "",
                    pageUrl: fav.pageUrl || fav.url || "https://lamovie.org"
                });
            }
        } else if (activeTab === "downloads") {
            for (i = 0; i < savedDownloads.length; i++) {
                var dl = savedDownloads[i];
                if (!dl) continue;
                if (!matchesLetter(dl.title || dl.label || "", activeLetter)) continue;
                src.push(dl);
            }
        } else if (activeTab === "estrenos" || activeTab === "tendencias") {
            var pool = activeTab === "estrenos" ? estrenosItems : tendenciasItems;
            if (pool.length === 0) {
                var baseAll = allStreamItems.length > 0 ? allStreamItems : fallbackCatalog;
                for (i = 0; i < baseAll.length; i++) {
                    if (baseAll[i] && String(baseAll[i].feedTag || "").indexOf(activeTab) >= 0) {
                        pool.push(baseAll[i]);
                    }
                }
            }
            for (i = 0; i < pool.length; i++) {
                var pe = pool[i];
                if (!pe || pe.mediaType === "youtube") continue;
                if (!matchesLetter(pe.title, activeLetter)) continue;
                src.push(pe);
            }
        } else {
            var base = allStreamItems.length > 0 ? allStreamItems : fallbackCatalog;
            var qClean = String(searchQuery || "").trim();
            var genreTerms = String(selectedGenre || "").trim().toLowerCase().split("|");
            var scoredList = [];
            for (i = 0; i < base.length; i++) {
                var it = base[i];
                if (!it || it.mediaType === "youtube") continue;
                if (activeTab === "movies" && it.mediaType !== "movie") continue;
                if (activeTab === "series" && it.mediaType !== "series") continue;
                if (!matchesLetter(it.title, activeLetter)) continue;
                if (activeTab === "genre" && genreTerms.length > 0 && genreTerms[0] !== "") {
                    var blob = (String(it.genre || "") + " " + String(it.title || "") + " " + String(it.overview || "")).toLowerCase();
                    var gMatched = false;
                    for (var gt = 0; gt < genreTerms.length; gt++) {
                        if (genreTerms[gt] !== "" && blob.indexOf(genreTerms[gt]) >= 0) { gMatched = true; break; }
                    }
                    if (!gMatched) continue;
                }
                if (qClean !== "") {
                    var sc = scoreMediaSearchRelevance(it, qClean);
                    if (sc <= 0) continue;
                    scoredList.push({ item: it, score: sc });
                } else {
                    src.push(it);
                }
            }
            if (qClean !== "") {
                scoredList.sort(function(a, b) {
                    if (b.score !== a.score) return b.score - a.score;
                    var ta = String(a.item.title || "").toLowerCase();
                    var tb = String(b.item.title || "").toLowerCase();
                    return ta < tb ? -1 : (ta > tb ? 1 : 0);
                });
                for (i = 0; i < scoredList.length; i++) src.push(scoredList[i].item);
            } else if (activeTab === "forme" && activeLetter === "All" && (savedFavorites.length > 0 || continueWatching.length > 0)) {
                var prefMap = {};
                var seedLists = [savedFavorites, continueWatching];
                for (var sl = 0; sl < seedLists.length; sl++) {
                    for (var si = 0; si < seedLists[sl].length; si++) {
                        var seedItem = seedLists[sl][si];
                        if (!seedItem || !seedItem.genre) continue;
                        var gParts = String(seedItem.genre).toLowerCase().split(/[\/,|]/);
                        for (var gp = 0; gp < gParts.length; gp++) {
                            var gk = gParts[gp].trim();
                            if (gk.length >= 3 && gk !== "películas" && gk !== "series") {
                                prefMap[gk] = (prefMap[gk] || 0) + 1;
                            }
                        }
                    }
                }
                var withPref = [];
                for (i = 0; i < src.length; i++) {
                    var curIt = src[i];
                    var aff = 0;
                    var cg = String(curIt.genre || "").toLowerCase();
                    for (var pk in prefMap) {
                        if (Object.prototype.hasOwnProperty.call(prefMap, pk) && cg.indexOf(pk) >= 0) {
                            aff += prefMap[pk];
                        }
                    }
                    withPref.push({ item: curIt, aff: aff, idx: i });
                }
                withPref.sort(function(a, b) {
                    if (b.aff !== a.aff) return b.aff - a.aff;
                    return a.idx - b.idx;
                });
                src = [];
                for (i = 0; i < withPref.length; i++) src.push(withPref[i].item);
            }
        }
        if (activeLetter !== "All" && String(searchQuery || "").trim() === "") {
            src.sort(function(a, b) {
                var ta = String(a.title || "").toLowerCase();
                var tb = String(b.title || "").toLowerCase();
                return ta < tb ? -1 : (ta > tb ? 1 : 0);
            });
        }
        for (i = 0; i < src.length; i++) {
            filteredStreamModel.append(src[i]);
        }
        rebuildPageSlice();
    }

    function destroyPreviewPlayer() {
        detailPreviewDirectUrl = "";
        try { previewVideoPlayer.stop(); } catch (e0) {}
        if (inlineWebView) {
            try { inlineWebView.destroy(); } catch (e) {}
            inlineWebView = null;
        }
    }

    function destroyFullscreenPlayer() {
        activeFullscreenStream = "";
        fsVideoReady = false;
        fsTitleTimer.stop();
        fsLogoTimer.stop();
        fsWebReadyFallbackTimer.stop();
        try { fullscreenVideoPlayer.stop(); } catch (e0) {}
        if (fullWebView) {
            try { fullWebView.destroy(); } catch (e2) {}
            fullWebView = null;
        }
    }

    function mountNativeVideo(streamUrl) {
        if (!streamUrl) return false;
        destroyFullscreenPlayer();
        activeFullscreenStream = String(streamUrl).trim();
        fullscreenStatusText = "";
        osdVisible = false;
        osdHideTimer.stop();
        showFullscreenIntroOverlays();
        try { fullscreenVideoPlayer.play(); } catch (e) {}
        return true;
    }

    function mountWebInto(hostItem, targetUrl, disableInput, assignProp, optionalHtml, optionalBaseUrl) {
        if ((!targetUrl && !optionalHtml) || !hostItem) return;
        var extra = disableInput ? "; enabled: false" : "";
        var candidates = [
            "import QtQuick 2.12; import QtWebView 1.1; WebView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }",
            "import QtQuick 2.12; import QtWebView 1.0; WebView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }",
            "import QtQuick 2.12; import QtWebView 1.15; WebView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }",
            "import QtQuick 2.12; import QtWebEngine 1.8; WebEngineView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }"
        ];
        for (var i = 0; i < candidates.length; i++) {
            try {
                var o = Qt.createQmlObject(candidates[i], hostItem, "netflixWeb_" + assignProp + "_" + i);
                if (o) {
                    if (optionalHtml && typeof o.loadHtml === "function") {
                        o.loadHtml(optionalHtml, optionalBaseUrl || targetUrl || "https://lamovie.org/");
                    } else {
                        o.url = String(targetUrl);
                    }
                    if (assignProp === "inline") inlineWebView = o;
                    else if (assignProp === "full") {
                        fullWebView = o;
                        fsWebReadyFallbackTimer.restart();
                    }
                    else if (assignProp === "external") nativeWebView = o;
                    fullscreenStatusText = "";
                    return;
                }
            } catch (e) {}
        }
    }

    function startPreviewPlayback(streamOrEmbedUrl) {
        destroyPreviewPlayer();
        if (!streamOrEmbedUrl || previewPaused || fullscreenVideo) return;
        var clean = String(streamOrEmbedUrl).trim();
        if (/\.(m3u8|mp4|webm)(\?|$)/i.test(clean)) {
            detailPreviewDirectUrl = clean;
            try { previewVideoPlayer.play(); } catch (e) {}
        } else {
            mountWebInto(previewVideoHost, clean, true, "inline", "", "");
        }
    }

    function togglePreviewPlayback() {
        previewPaused = !previewPaused;
        if (previewPaused) {
            destroyPreviewPlayer();
        } else {
            if (detailPreviewUrl !== "") startPreviewPlayback(detailPreviewUrl);
        }
    }

    function pickSubPlaylistFromMaster(m3u8Text, masterUrl, rttMs) {
        var lines = String(m3u8Text || "").split(/\r?\n/);
        var baseDir = String(masterUrl || "").replace(/\/[^\/?#]*(?:\?[^#]*)?(?:#.*)?$/, "/");
        var best380 = "";
        var best480 = "";
        var best720 = "";
        var firstUri = "";
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (!line || line.indexOf("#") === 0) continue;
            var abs = line.indexOf("http") === 0 ? line : (baseDir + line.replace(/^\//, ""));
            abs = abs.split("#")[0];
            if (!firstUri) firstUri = abs;
            var prev = i > 0 ? lines[i - 1] : "";
            var tagLine = prev + " " + abs;
            if (/NAME="380"|x380|640x360/i.test(tagLine)) best380 = abs;
            if (/NAME="480"|x480|854x480/i.test(tagLine)) best480 = abs;
            if (/NAME="720"|x720|1280x720|NAME="1080"|1920x1080/i.test(tagLine)) best720 = abs;
        }
        // Adaptive ABR: return master HLS for ExoPlayer/Qt ABR on responsive connections; step down on slow links
        if (typeof rttMs === "number" && rttMs > 0) {
            if (rttMs <= 750) return String(masterUrl).split("#")[0] || best720 || best480 || best380 || firstUri;
            if (rttMs <= 1500) return best480 || String(masterUrl).split("#")[0] || best380 || firstUri;
            return best380 || best480 || firstUri || String(masterUrl).split("#")[0];
        }
        return String(masterUrl).split("#")[0] || best480 || best380 || firstUri;
    }

    function applyResolvedDailymotionStream(streamUrl, expectedTitle, forFullscreen) {
        if (!detailOpen || detailItem.title !== expectedTitle || !streamUrl) return;
        var cleanUrl = String(streamUrl).split("#")[0];
        detailPreviewUrl = cleanUrl;
        if (detailPlayUrl === "" || forFullscreen) detailPlayUrl = cleanUrl;
        if (fullscreenVideo && (forFullscreen || fullscreenPending)) {
            fullscreenPending = false;
            mountNativeVideo(cleanUrl);
        } else if (!previewPaused && !fullscreenVideo) {
            startPreviewPlayback(cleanUrl);
        }
    }

    function resolveDailymotionHlsForId(dmId, expectedTitle, forFullscreen) {
        if (!dmId) return;
        var dmStart = Date.now();
        var xhrM = new XMLHttpRequest();
        xhrM.onreadystatechange = function() {
            if (xhrM.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) return;
            if (xhrM.status >= 200 && xhrM.status < 400 && xhrM.responseText) {
                try {
                    var metaRtt = Date.now() - dmStart;
                    var mj = JSON.parse(xhrM.responseText);
                    var q = mj && mj.qualities ? mj.qualities : null;
                    var directFast = "";
                    var masterHls = "";
                    if (q && Array.isArray(q["380"]) && q["380"].length > 0 && q["380"][0].url) {
                        directFast = String(q["380"][0].url).split("#")[0];
                    } else if (q && Array.isArray(q["480"]) && q["480"].length > 0 && q["480"][0].url) {
                        directFast = String(q["480"][0].url).split("#")[0];
                    }
                    if (q && Array.isArray(q.auto) && q.auto.length > 0 && q.auto[0].url) {
                        masterHls = String(q.auto[0].url).split("#")[0];
                    }
                    if (masterHls !== "" && metaRtt <= 1200) {
                        var hlsStart = Date.now();
                        var xhrP = new XMLHttpRequest();
                        xhrP.onreadystatechange = function() {
                            if (xhrP.readyState !== XMLHttpRequest.DONE) return;
                            if (!detailOpen || detailItem.title !== expectedTitle) return;
                            var manRtt = Date.now() - hlsStart;
                            if (xhrP.status >= 200 && xhrP.status < 400 && xhrP.responseText && xhrP.responseText.indexOf("#EXT-X-STREAM-INF") >= 0) {
                                var subUrl = pickSubPlaylistFromMaster(xhrP.responseText, masterHls, Math.max(metaRtt, manRtt));
                                applyResolvedDailymotionStream(subUrl, expectedTitle, forFullscreen);
                            } else {
                                applyResolvedDailymotionStream(masterHls, expectedTitle, forFullscreen);
                            }
                        };
                        xhrP.onerror = function() {
                            applyResolvedDailymotionStream(directFast || masterHls, expectedTitle, forFullscreen);
                        };
                        xhrP.open("GET", masterHls);
                        xhrP.send();
                        return;
                    }
                    if (directFast !== "") {
                        applyResolvedDailymotionStream(directFast, expectedTitle, forFullscreen);
                        return;
                    }
                    if (masterHls !== "") {
                        applyResolvedDailymotionStream(masterHls, expectedTitle, forFullscreen);
                        return;
                    }
                } catch (e) {}
            }
            if (forFullscreen && fullscreenVideo) {
                mountWebInto(fullscreenHost, "https://www.dailymotion.com/embed/video/" + dmId + "?autoplay=1", false, "full", "", "");
            }
        };
        xhrM.open("GET", "https://www.dailymotion.com/player/metadata/video/" + encodeURIComponent(dmId));
        xhrM.send();
    }

    function resolvePreviewTrailerForTitle(itemTitle, dmIdHint, isYouTubeItem) {
        if (dmIdHint && dmIdHint !== "") {
            resolveDailymotionHlsForId(dmIdHint, itemTitle, isYouTubeItem);
            return;
        }
        var expected = itemTitle;
        var clean = String(itemTitle || "").replace(/\([^)]*\)/g, " ").replace(/\[[^\]]*\]/g, " ").trim();
        var xhrT = new XMLHttpRequest();
        xhrT.onreadystatechange = function() {
            if (xhrT.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expected) return;
            if (xhrT.status >= 200 && xhrT.status < 400 && xhrT.responseText) {
                try {
                    var pj = JSON.parse(xhrT.responseText);
                    /* SKL3_YT_TRAILER_FALLBACK */
                    var list = (pj && Array.isArray(pj.list)) ? pj.list : [];
                    if (list.length > 0 && list[0] && list[0].id) {
                        resolveDailymotionHlsForId(String(list[0].id), expected, isYouTubeItem);
                    } else {
                        var xhrYt = new XMLHttpRequest();
                        xhrYt.onreadystatechange = function() {
                            if (xhrYt.readyState !== XMLHttpRequest.DONE || !detailOpen || detailItem.title !== expected) return;
                            var mYt = String(xhrYt.responseText || "").match(/"videoId":"([A-Za-z0-9_-]{11})"/);
                            if (mYt && mYt[1]) {
                                var ytEmb = "https://www.youtube.com/embed/" + mYt[1] + "?autoplay=1&mute=" + (browserRoot.previewMuted ? "1" : "0") + "&controls=0&modestbranding=1&rel=0&playsinline=1&loop=1&playlist=" + mYt[1];
                                detailPreviewUrl = ytEmb;
                                startPreviewPlayback(ytEmb);
                            }
                        };
                        xhrYt.open("GET", "https://www.youtube.com/results?search_query=" + encodeURIComponent(clean + " official trailer"));
                        xhrYt.send();
                    }
                } catch (e) {}
            }
        };
        xhrT.open("GET", "https://api.dailymotion.com/videos?search=" + encodeURIComponent(clean + " official trailer") + "&fields=id,title&limit=4&sort=relevance");
        xhrT.send();
    }

    function appendPlayerEmbedsFromJson(jsonText, providerLabel) {
        var preferred = "";
        try {
            var res = JSON.parse(jsonText);
            var embeds = (res && res.data && Array.isArray(res.data.embeds)) ? res.data.embeds
                       : (res && Array.isArray(res.embeds) ? res.embeds
                       : (res && res.data && Array.isArray(res.data.sources) ? res.data.sources : []));
            for (var i = 0; i < embeds.length; i++) {
                var emb = embeds[i];
                var srcUrl = String(emb.url || emb.src || "").trim();
                if (srcUrl.indexOf("//") === 0) srcUrl = "https:" + srcUrl;
                if (srcUrl !== "") {
                    var dup = false;
                    for (var k = 0; k < playerSourcesModel.count; k++) {
                        if (playerSourcesModel.get(k).url === srcUrl) { dup = true; break; }
                    }
                    if (dup) continue;
                    var srvName = String(emb.service_name || emb.server || emb.lang || emb.language || emb.audio || ("Server " + (playerSourcesModel.count + 1)));
                    var lbl = providerLabel !== "" ? (srvName + " (" + providerLabel + ")") : srvName;
                    playerSourcesModel.append({ label: lbl, url: srcUrl });
                    if (preferred === "" || (srcUrl.indexOf("vimeos.net") >= 0 && preferred.indexOf("vimeos.net") < 0)) {
                        preferred = srcUrl;
                    }
                }
            }
        } catch (e) {}
        return preferred;
    }

    function loadPlayerSourcesByPostId(targetId, expectedTitle, andAutoLaunch, providerOverride) {
        var prov = providerOverride || (detailItem && detailItem.sourceProvider ? detailItem.sourceProvider : "lamovie");
        var isFp = (prov === "fanpelis");
        var isCj = (prov === "cinejoy");
        var baseUrl = isCj
            ? ("https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(expectedTitle || "") + "&postType=any&postsPerPage=12&page=1")
            : (isFp
                ? ("https://fanpelis.to/api/rest/player?post_id=" + encodeURIComponent(targetId) + "&_any=1")
                : ("https://lamovie.org/wp-api/v1/player?postId=" + encodeURIComponent(targetId) + "&demo=0"));

        playerSourcesModel.clear();
        selectedPlayerIdx = 0;

        var pending = 1;
        var hasAlt = (detailItem && detailItem.altId && detailItem.altId !== "" && detailItem.altProvider && detailItem.altProvider !== "" && detailItem.mediaType === "movie");
        if (hasAlt) pending = 2;

        var finishLoad = function() {
            pending--;
            if (pending > 0) return;
            streamsLoading = false;
            if (detailPlayUrl === "" && playerSourcesModel.count > 0) {
                detailPlayUrl = playerSourcesModel.get(0).url;
            } else if (detailPlayUrl === "" && detailItem && detailItem.pageUrl) {
                detailPlayUrl = detailItem.pageUrl;
            }
            if ((andAutoLaunch || fullscreenPending) && fullscreenVideo) {
                fullscreenPending = false;
                mountFullscreenTarget(detailPlayUrl !== "" ? detailPlayUrl : detailItem.pageUrl);
            }
        };

        var xhrP = new XMLHttpRequest();
        xhrP.onreadystatechange = function() {
            if (xhrP.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) return;
            if (xhrP.status >= 200 && xhrP.status < 400 && xhrP.responseText) {
                var provLbl = isCj ? "CineJoy" : (isFp ? "Fanpelis" : "LaMovie");
                var pref = appendPlayerEmbedsFromJson(xhrP.responseText, provLbl);
                if (pref !== "") detailPlayUrl = pref;
            }
            finishLoad();
        };
        xhrP.onerror = function() { finishLoad(); };
        xhrP.open("GET", baseUrl);
        xhrP.setRequestHeader("Accept", "application/json");
        xhrP.send();

        if (hasAlt) {
            var altIsFp = (detailItem.altProvider === "fanpelis");
            var altIsCj = (detailItem.altProvider === "cinejoy");
            var altUrl = altIsCj
                ? ("https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(expectedTitle || "") + "&postType=any&postsPerPage=8&page=1")
                : (altIsFp
                    ? ("https://fanpelis.to/api/rest/player?post_id=" + encodeURIComponent(detailItem.altId) + "&_any=1")
                    : ("https://lamovie.org/wp-api/v1/player?postId=" + encodeURIComponent(detailItem.altId) + "&demo=0"));
            var xhrA = new XMLHttpRequest();
            xhrA.onreadystatechange = function() {
                if (xhrA.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) return;
                if (xhrA.status >= 200 && xhrA.status < 400 && xhrA.responseText) {
                    var altLbl = altIsCj ? "CineJoy" : (altIsFp ? "Fanpelis" : "LaMovie");
                    var prefA = appendPlayerEmbedsFromJson(xhrA.responseText, altLbl);
                    if (detailPlayUrl === "" && prefA !== "") detailPlayUrl = prefA;
                }
                finishLoad();
            };
            xhrA.onerror = function() { finishLoad(); };
            xhrA.open("GET", altUrl);
            xhrA.setRequestHeader("Accept", "application/json");
            xhrA.send();
        }
    }

    function loadSeasonEpisodes(postId, seasonNum, expectedTitle) {
        if (!postId) return;
        activeSeason = Math.max(1, parseInt(seasonNum, 10) || 1);
        streamsLoading = true;
        episodesModel.clear();
        selectedEpisodeIdx = 0;

        var isFp = (detailItem && detailItem.sourceProvider === "fanpelis");
        var epUrl = isFp
            ? ("https://fanpelis.to/api/rest/episodes?post_id=" + encodeURIComponent(postId))
            : ("https://lamovie.org/wp-api/v1/single/episodes/list?_id=" + encodeURIComponent(postId) + "&season=" + activeSeason + "&page=1&postsPerPage=80");

        var xhrEp = new XMLHttpRequest();
        xhrEp.onreadystatechange = function() {
            if (xhrEp.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) return;
            var firstEpId = "";
            if (xhrEp.status >= 200 && xhrEp.status < 400 && xhrEp.responseText) {
                try {
                    var epJson = JSON.parse(xhrEp.responseText);
                    if (isFp) {
                        var rawPosts = (epJson && epJson.data && Array.isArray(epJson.data.posts)) ? epJson.data.posts
                                     : (epJson && epJson.data && Array.isArray(epJson.data.episodes) ? epJson.data.episodes
                                     : (Array.isArray(epJson && epJson.data) ? epJson.data : []));
                        var seasonMap = {};
                        var sList = [];
                        for (var k = 0; k < rawPosts.length; k++) {
                            var rp = rawPosts[k];
                            if (!rp) continue;
                            var sn = parseInt(rp.season || rp.season_number || 1, 10) || 1;
                            if (!seasonMap[sn]) { seasonMap[sn] = true; sList.push(sn); }
                            if (sn === activeSeason) {
                                var rpid = String(rp._id || rp.id || "");
                                if (rpid !== "") {
                                    episodesModel.append({ eid: rpid, title: decodeEntities(rp.title || rp.name || ("Episode " + (episodesModel.count + 1))) });
                                    if (firstEpId === "") firstEpId = rpid;
                                }
                            }
                        }
                        if (sList.length > 0) {
                            sList.sort(function(a, b) { return a - b; });
                            seasonsModel.clear();
                            for (var si2 = 0; si2 < sList.length; si2++) seasonsModel.append({ seasonNum: sList[si2] });
                        }
                    } else {
                        if (epJson && epJson.data && Array.isArray(epJson.data.seasons) && epJson.data.seasons.length > 0) {
                            var sArr = epJson.data.seasons;
                            seasonsModel.clear();
                            for (var si = 0; si < sArr.length; si++) {
                                var sNum = parseInt(sArr[si], 10);
                                if (!isNaN(sNum) && sNum >= 1)
                                    seasonsModel.append({ seasonNum: sNum });
                            }
                        }
                        var epPosts = (epJson && epJson.data && Array.isArray(epJson.data.posts)) ? epJson.data.posts : [];
                        for (var i = 0; i < epPosts.length; i++) {
                            var ep = epPosts[i];
                            if (!ep || (!ep._id && !ep.id)) continue;
                            var epIdStr = String(ep._id || ep.id);
                            episodesModel.append({ eid: epIdStr, title: decodeEntities(ep.title || ("Episode " + (i + 1))) });
                            if (firstEpId === "") firstEpId = epIdStr;
                        }
                    }
                } catch (e) {}
            }
            if (seasonsModel.count === 0) seasonsModel.append({ seasonNum: 1 });
            selectedEpisodeIdx = 0;
            loadPlayerSourcesByPostId(firstEpId !== "" ? firstEpId : postId, expectedTitle, false, isFp ? "fanpelis" : "lamovie");
        };
        xhrEp.onerror = function() {
            if (seasonsModel.count === 0) seasonsModel.append({ seasonNum: 1 });
            streamsLoading = false;
        };
        xhrEp.open("GET", epUrl);
        xhrEp.setRequestHeader("Accept", "application/json");
        xhrEp.send();
    }

    function fetchProviderPlayers(postId, mediaType, expectedTitle, providerName) {
        playerSourcesModel.clear();
        seasonsModel.clear();
        episodesModel.clear();
        activeSeason = 1;
        if (!postId) { streamsLoading = false; return; }
        streamsLoading = true;
        if (mediaType === "series") {
            loadSeasonEpisodes(postId, 1, expectedTitle);
        } else {
            loadPlayerSourcesByPostId(postId, expectedTitle, false, providerName);
        }
    }

    function openItemDetail(idx) {
        if (idx < 0 || idx >= pageStreamModel.count) return;
        var item = pageStreamModel.get(idx);
        detailItem = {
            id: item.id, slug: item.slug, apiSlug: item.apiSlug || "", mediaType: item.mediaType,
            source: item.source, sourceProvider: item.sourceProvider || "lamovie",
            altId: item.altId || "", altSlug: item.altSlug || "", altProvider: item.altProvider || "",
            title: item.title, year: item.year, rating: item.rating, genre: item.genre,
            thumb: item.thumb, backdrop: item.backdrop, overview: item.overview,
            trailerId: item.trailerId, dmId: item.dmId || "", pageUrl: item.pageUrl
        };
        detailSynopsis = item.overview || "";
        detailBackdrop = item.backdrop || item.thumb || "";
        detailPreviewUrl = "";
        detailPreviewDirectUrl = "";
        detailPlayUrl = "";
        previewPaused = false;
        previewMuted = false;
        streamsLoading = true;
        fullscreenPending = false;
        detailBtnIdx = 1;
        activeSeason = 1;
        selectedEpisodeIdx = 0;
        selectedPlayerIdx = 0;
        seasonDropdownOpen = false;
        episodeDropdownOpen = false;
        seasonPickerIdx = 0;
        episodePickerIdx = 0;
        seasonsModel.clear();
        episodesModel.clear();
        playerSourcesModel.clear();
        detailOpen = true;
        fullscreenVideo = false;
        focusZone = "detail";
        resolvePreviewTrailerForTitle(item.title, item.dmId || "", false);
        fetchProviderPlayers(item.id, item.mediaType, item.title, item.sourceProvider || "lamovie");
        Qt.callLater(syncDetailSelector);
    }

    // ES5 Dean Edwards p,a,c,k,e,d unpacker to extract .m3u8 / .mp4 streams natively on Android Pegasus
    function unpackPacker(packedCode) {
        var match = packedCode.match(/eval\(\s*function\(\s*p\s*,\s*a\s*,\s*c\s*,\s*k\s*,\s*e\s*,\s*[dr]\s*\)\s*\{[\s\S]*?\}\(\s*(['"])([\s\S]*?)\1\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(['"])([\s\S]*?)\5\.split\(\s*(['"])\|\7\s*\)/i);
        if (!match) return "";
        var p = match[2].replace(/\\'/g, "'").replace(/\\"/g, "\"").replace(/\\\\/g, "\\");
        var a = parseInt(match[3], 10) || 36;
        var c = parseInt(match[4], 10) || 0;
        var k = match[6].split("|");
        var encodeBase = function(num) {
            var prefix = num < a ? "" : encodeBase(Math.floor(num / a));
            var rem = num % a;
            var ch = rem > 35 ? String.fromCharCode(rem + 29) : rem.toString(36);
            return prefix + ch;
        };
        var dict = {};
        while (c--) {
            var key = encodeBase(c);
            dict[key] = k[c] || key;
        }
        return p.replace(/\b\w+\b/g, function(word) {
            return dict[word] !== undefined ? dict[word] : word;
        });
    }

    function extractDirectStream(html) {
        var cands = [String(html || "")];
        var packedRe = /eval\(\s*function\(\s*p\s*,\s*a\s*,\s*c\s*,\s*k\s*,\s*e\s*,\s*[dr]\s*\)[\s\S]*?\.split\([^)]+\)[^)]*\)\s*\)/gi;
        var pm;
        while ((pm = packedRe.exec(cands[0])) !== null) {
            var unp = unpackPacker(pm[0]);
            if (unp !== "") cands.push(unp);
        }
        var i;
        for (i = 0; i < cands.length; i++) {
            var t = cands[i];
            var hm = t.match(/(?:file|src|url|hls)\s*[:=]\s*["'](https?:\/\/[^"'\s]+\.m3u8(?:\?[^"'\s]*)?)["']/i)
                  || t.match(/["'](https?:\/\/[^"'\s<>]+\/master\.m3u8(?:\?[^"'\s<>]*)?)["']/i)
                  || t.match(/["'](https?:\/\/[^"'\s<>]+\.m3u8(?:\?[^"'\s<>]*)?)["']/i);
            if (hm && hm[1]) return { url: hm[1].replace(/\\\//g, "/"), kind: "hls" };
        }
        for (i = 0; i < cands.length; i++) {
            var t2 = cands[i];
            var mm = t2.match(/(?:file|src|url)\s*[:=]\s*["'](https?:\/\/[^"'\s]+\.mp4(?:\?[^"'\s]*)?)["']/i)
                  || t2.match(/["'](https?:\/\/[^"'\s<>]+\.mp4(?:\?[^"'\s<>]*)?)["']/i);
            if (mm && mm[1]) return { url: mm[1].replace(/\\\//g, "/"), kind: "mp4" };
        }
        return null;
    }

    function cleanSandboxHtml(html, baseUrl) {
        var cleaned = String(html || "")
            .replace(/<script\b[^>]*>[\s\S]*?(?:voeSandboxBlocked|SANDBOX DETECTADO)[\s\S]*?<\/script>/gi, "")
            .replace(/<script\b[^>]*disable-devtool[^>]*>[\s\S]*?<\/script>/gi, "")
            .replace(/<script\b[^>]*src=["'][^"']*\/js\/pop\.js[^"']*["'][^>]*>[\s\S]*?<\/script>/gi, "")
            .replace(/<meta[^>]+http-equiv=["']?Content-Security-Policy["']?[^>]*>/gi, "");
        var headInject = '<base href="' + String(baseUrl || "https://vimeos.net/") + '"><style>html,body{margin:0!important;padding:0!important;width:100%!important;height:100%!important;background:#000!important;overflow:hidden!important;}#vplayer,video{width:100%!important;height:100%!important;}</style>';
        if (/<head[^>]*>/i.test(cleaned)) cleaned = cleaned.replace(/<head([^>]*)>/i, "<head$1>" + headInject);
        else cleaned = "<!doctype html><html><head>" + headInject + "</head><body>" + cleaned + "</body></html>";
        return cleaned;
    }

    function fetchAndMountStreamHtml(targetUrl, refererUrl) {
        fullscreenStatusText = tr("Connecting to stream server...");
        var xhrE = new XMLHttpRequest();
        xhrE.onreadystatechange = function() {
            if (xhrE.readyState !== XMLHttpRequest.DONE) return;
            if (!fullscreenVideo) return;
            if (xhrE.status >= 200 && xhrE.status < 400 && xhrE.responseText) {
                var html = xhrE.responseText;
                var fm = html.match(/<iframe[^>]+id=["']frame["'][^>]+src=["']([^"']+)["']/i)
                      || html.match(/<iframe[^>]+src=["']((?:https?:)?\/\/vimeos\.net\/embed-[^"']+)["']/i)
                      || html.match(/<iframe[^>]+src=["']((?:https?:)?\/\/[^"']+)["']/i)
                      || html.match(/window\.location(?:\.href)?\s*=\s*["']((?:https?:)?\/\/[^"']+)["']/i);
                if (fm && fm[1] && targetUrl.indexOf("videoapp.zip") >= 0) {
                    var unwrapped = fm[1].trim();
                    if (unwrapped.indexOf("//") === 0) unwrapped = "https:" + unwrapped;
                    if (unwrapped.indexOf("vimeos.net/embed-") >= 0) unwrapped = unwrapped.split("?")[0];
                    if (unwrapped !== targetUrl) {
                        fetchAndMountStreamHtml(unwrapped, targetUrl);
                        return;
                    }
                }
                var direct = extractDirectStream(html);
                if (direct && direct.url && mountNativeVideo(direct.url)) {
                    return;
                }
                var baseOrigin = "https://vimeos.net/";
                var om = targetUrl.match(/^(https?:\/\/[^\/]+)/i);
                if (om && om[1]) baseOrigin = om[1] + "/";
                mountWebInto(fullscreenHost, targetUrl, false, "full", cleanSandboxHtml(html, baseOrigin), baseOrigin);
                return;
            }
            mountWebInto(fullscreenHost, targetUrl, false, "full", "", "");
        };
        xhrE.open("GET", targetUrl);
        if (refererUrl) {
            try { xhrE.setRequestHeader("Referer", refererUrl); } catch (eR) {}
        }
        xhrE.setRequestHeader("Accept", "text/html,application/xhtml+xml,*/*");
        xhrE.send();
    }

    function mountFullscreenTarget(playTarget) {
        if (!playTarget || playTarget === "") return;
        destroyFullscreenPlayer();
        var clean = String(playTarget).trim();
        if (/\.(mp4|m3u8|webm)(\?|$)/i.test(clean)) {
            if (mountNativeVideo(clean)) return;
        }
        if (clean.indexOf("dailymotion.com/video/") >= 0) {
            var dmM = clean.match(/dailymotion\.com\/video\/([A-Za-z0-9]+)/i);
            if (dmM && dmM[1]) {
                resolveDailymotionHlsForId(dmM[1], detailItem ? detailItem.title : "", true);
                return;
            }
        }
        if (clean.indexOf("videoapp.zip") >= 0 || clean.indexOf("vimeos.net") >= 0 || clean.indexOf("bysedikamoum.com") >= 0 || clean.indexOf("voe.sx") >= 0 || clean.indexOf("filemoon") >= 0 || clean.indexOf("doo.lat") >= 0) {
            var ref = (detailItem && detailItem.sourceProvider === "cinejoy") ? "https://cinejoy.pk/" : ((detailItem && detailItem.sourceProvider === "fanpelis") ? "https://fanpelis.to/" : "https://lamovie.org/");
            fetchAndMountStreamHtml(clean, ref);
            return;
        }
        fullscreenStatusText = "";
        mountWebInto(fullscreenHost, clean, false, "full", "", "");
    }

    function openFullscreenPlayback() {
        previewPaused = true;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        fullscreenVideo = true;
        fsVideoReady = false;
        fsTitleOverlayVisible = true;
        fsLogoOverlayVisible = true;
        aspectMode = 0;
        osdVisible = false;
        osdHideTimer.stop();
        fsControlIdx = 2;
        fullscreenStatusText = tr("Loading stream...");
        focusZone = "fullscreenVideo";
        if (detailItem && detailItem.title) recordContinueWatching(detailItem);

        if (detailPlayUrl !== "") {
            fullscreenPending = false;
            mountFullscreenTarget(detailPlayUrl);
        } else if (streamsLoading) {
            fullscreenPending = true;
        } else {
            var fallbackTarget = (detailItem && detailItem.pageUrl) ? detailItem.pageUrl : detailPreviewUrl;
            fullscreenPending = false;
            if (fallbackTarget !== "") mountFullscreenTarget(fallbackTarget);
            else if (detailItem && detailItem.dmId) resolveDailymotionHlsForId(detailItem.dmId, detailItem.title, true);
        }
    }

    function closeFullscreenPlayback() {
        fullscreenVideo = false;
        fullscreenPending = false;
        fsVideoReady = false;
        osdVisible = false;
        fullscreenStatusText = "";
        fsTitleTimer.stop();
        fsLogoTimer.stop();
        fsWebReadyFallbackTimer.stop();
        stopCassetteScrub();
        osdHideTimer.stop();
        focusZone = "detail";
        detailBtnIdx = 1;
        destroyFullscreenPlayer();
        if (detailPreviewUrl !== "" && !previewPaused) startPreviewPlayback(detailPreviewUrl);
        Qt.callLater(syncDetailSelector);
    }

    function openSearchKeyboard() {
        browserRoot.editingUrl = true;
        openSwitchKeyboard(tr("Search Movies & Series"), browserRoot.searchQuery, false, 120, function(val) {
            browserRoot.editingUrl = false;
            var q = String(val || "").trim();
            browserRoot.searchQuery = q;
            browserRoot.currentPage = 0;
            browserRoot.gridIndex = 0;
            browserRoot.pendingGridIdx = 0;
            if (q !== "") {
                browserRoot.activeLetter = "All";
                browserRoot.selectedGenre = "";
                browserRoot.categoriesExpanded = false;
                browserRoot.activeTab = "search";
                browserRoot.detailOpen = false;
                browserRoot.fullscreenVideo = false;
                browserRoot.focusZone = "grid";
                fetchMultiSourceSearch(q);
            }
            rebuildFilteredStream();
            browserRoot.forceActiveFocus();
        }, function() {
            browserRoot.editingUrl = false;
            browserRoot.forceActiveFocus();
        });
    }

    function activateTopTab(idx) {
        if (idx < 0 || idx >= topNavItems.length) return;
        var entry = topNavItems[idx];
        tabFocusIdx = idx;
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        if (entry.kind === "categories") {
            categoriesExpanded = !categoriesExpanded;
            if (categoriesExpanded) {
                focusZone = "genres";
                if (genreFocusIdx < 0 || genreFocusIdx >= genreNavItems.length) genreFocusIdx = 0;
                if (typeof genreTabsList !== "undefined") genreTabsList.positionViewAtIndex(genreFocusIdx, ListView.Contain);
            }
            return;
        }
        saveTabMemory();
        categoriesExpanded = false;
        activeTab = entry.id;
        selectedGenre = "";
        searchQuery = "";
        restoreTabMemory(entry.id, "");
        focusZone = "grid";
        rebuildFilteredStream();
        if (entry.id === "estrenos" && estrenosItems.length === 0) {
            fetchCineJoyFeed("movie/now_playing?page=1", "movie", "estrenos", null);
        } else if (entry.id === "tendencias" && tendenciasItems.length === 0) {
            fetchCineJoyFeed("trending/all/week?page=1", "movie", "tendencias", null);
        }
    }

    function activateGenreItem(idx) {
        if (idx < 0 || idx >= genreNavItems.length) return;
        var gEntry = genreNavItems[idx];
        genreFocusIdx = idx;
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        saveTabMemory();
        categoriesExpanded = true;
        activeTab = "genre";
        selectedGenre = gEntry.genre;
        searchQuery = "";
        restoreTabMemory("genre", gEntry.genre);
        focusZone = "grid";
        rebuildFilteredStream();
        hasMoreMovies = true; hasMoreSeries = true; hasMoreFanMovies = true; hasMoreFanSeries = true;
        var lmG = gEntry.lmIds || "";
        var fpG = gEntry.fpIds || "";
        if (lmG !== "") {
            fetchLaMovieFeed("listing/movies?page=1&postsPerPage=24&postType=movies&orderBy=latest&order=desc&genres=" + encodeURIComponent(lmG), "movie", null);
            fetchLaMovieFeed("listing/tvshows?page=1&postsPerPage=24&postType=tvshows&orderBy=latest&order=desc&genres=" + encodeURIComponent(lmG), "series", null);
        }
        if (fpG !== "") {
            fetchFanpelisFeed("listing?page=1&posts_per_page=24&post_type=movies&order_by=latest&order=desc&genres=" + encodeURIComponent(fpG), "movie", null);
            fetchFanpelisFeed("listing?page=1&posts_per_page=24&post_type=tvshows&order_by=latest&order=desc&genres=" + encodeURIComponent(fpG), "series", null);
        }
    }

    function openSeasonPickerModal() {
        if (seasonsModel.count === 0) return;
        episodeDropdownOpen = false;
        seasonDropdownOpen = true;
        var curIdx = 0;
        for (var i = 0; i < seasonsModel.count; i++) {
            if (seasonsModel.get(i).seasonNum === activeSeason) { curIdx = i; break; }
        }
        seasonPickerIdx = curIdx;
        focusZone = "seasonPicker";
    }

    function openEpisodePickerModal() {
        if (episodesModel.count === 0) return;
        seasonDropdownOpen = false;
        episodeDropdownOpen = true;
        episodePickerIdx = Math.max(0, Math.min(episodesModel.count - 1, selectedEpisodeIdx));
        focusZone = "episodePicker";
    }

    function pickSeasonFromModal(idx) {
        if (idx < 0 || idx >= seasonsModel.count) return;
        var sNum = seasonsModel.get(idx).seasonNum;
        seasonDropdownOpen = false;
        episodeDropdownOpen = false;
        detailPlayUrl = "";
        loadSeasonEpisodes(detailItem.id, sNum, detailItem.title);
        detailBtnIdx = 1; // Move selector smoothly to Watch button
        focusZone = "detail";
        Qt.callLater(syncDetailSelector);
    }

    function pickEpisodeFromModal(idx) {
        if (idx < 0 || idx >= episodesModel.count) return;
        var ep = episodesModel.get(idx);
        episodeDropdownOpen = false;
        seasonDropdownOpen = false;
        selectedEpisodeIdx = idx;
        detailPlayUrl = "";
        streamsLoading = true;
        fullscreenPending = false;
        loadPlayerSourcesByPostId(ep.eid, detailItem.title, false, detailItem.sourceProvider || "lamovie");
        detailBtnIdx = 1; // Move selector smoothly to Watch button without launching fullscreen
        focusZone = "detail";
        Qt.callLater(syncDetailSelector);
    }

    function syncDetailSelector() {
        if (!detailOpen || typeof detailPage === "undefined" || !detailFluidSelector) return;
        var target = null;
        if (detailBtnIdx === 0 && typeof detailPreviewBox !== "undefined") target = detailPreviewBox;
        else if (detailBtnIdx === 1 && typeof detailWatchBtn !== "undefined") target = detailWatchBtn;
        else if (detailBtnIdx === 2 && typeof detailFavBtn !== "undefined") target = detailFavBtn;
        else if (detailBtnIdx === 3 && typeof detailDlBtn !== "undefined") target = detailDlBtn;
        else if (detailBtnIdx === 4 && typeof detailBackBtn !== "undefined") target = detailBackBtn;
        else if (detailBtnIdx === 5 && typeof detailServersRow !== "undefined" && playerSourcesModel.count > 0) target = detailServersRow;
        else if (detailBtnIdx === 6 && typeof detailSeasonBtn !== "undefined" && seasonsModel.count > 0 && detailItem.mediaType === "series") target = detailSeasonBtn;
        else if (detailBtnIdx === 7 && typeof detailEpisodeBtn !== "undefined" && episodesModel.count > 0) target = detailEpisodeBtn;
        if (!target || !target.visible || target.width <= 0 || target.height <= 0) {
            detailFluidSelector.visible = false;
            return;
        }
        var pt = target.mapToItem(detailPage, 0, 0);
        detailFluidSelector.visible = true;
        detailFluidSelector.x = pt.x - vpx(3);
        detailFluidSelector.y = pt.y - vpx(3);
        detailFluidSelector.width = target.width + vpx(6);
        detailFluidSelector.height = target.height + vpx(6);
        detailFluidSelector.radius = (detailBtnIdx === 0 ? vpx(16) : vpx(12));
    }

    onDetailBtnIdxChanged: Qt.callLater(syncDetailSelector)
    onDetailOpenChanged: Qt.callLater(syncDetailSelector)
    onWidthChanged: Qt.callLater(syncDetailSelector)

    function stepDetailHorizontal(dir) {
        if (detailBtnIdx === 5 && playerSourcesModel.count > 1) {
            var nextSrv = (selectedPlayerIdx + dir + playerSourcesModel.count) % playerSourcesModel.count;
            selectedPlayerIdx = nextSrv;
            detailPlayUrl = playerSourcesModel.get(nextSrv).url;
            return;
        }
        if (dir < 0) {
            if (detailBtnIdx >= 1 && detailBtnIdx <= 4) {
                if (detailBtnIdx === 1) detailBtnIdx = 0;
                else detailBtnIdx -= 1;
            } else if (detailBtnIdx >= 5) {
                detailBtnIdx = 0;
            } else {
                detailBtnIdx = (seasonsModel.count > 0 && detailItem.mediaType === "series") ? 6 : (episodesModel.count > 0 ? 7 : 1);
            }
        } else {
            if (detailBtnIdx === 0) {
                detailBtnIdx = (seasonsModel.count > 0 && detailItem.mediaType === "series") ? 6 : (episodesModel.count > 0 ? 7 : 1);
            } else if (detailBtnIdx >= 1 && detailBtnIdx < 4) {
                detailBtnIdx += 1;
            } else if (detailBtnIdx === 4) {
                if (seasonsModel.count > 0 && detailItem.mediaType === "series") detailBtnIdx = 6;
                else if (episodesModel.count > 0) detailBtnIdx = 7;
                else detailBtnIdx = 1;
            }
        }
    }

    function stepDetailVertical(dir) {
        if (dir < 0) {
            if (detailBtnIdx >= 1 && detailBtnIdx <= 4) detailBtnIdx = 0;
            else if (detailBtnIdx === 7) detailBtnIdx = (seasonsModel.count > 0 && detailItem.mediaType === "series") ? 6 : (playerSourcesModel.count > 0 ? 5 : 0);
            else if (detailBtnIdx === 6) detailBtnIdx = playerSourcesModel.count > 0 ? 5 : 0;
            else if (detailBtnIdx === 5) detailBtnIdx = 0;
            else detailBtnIdx = 1;
        } else {
            if (detailBtnIdx === 0) detailBtnIdx = 1;
            else if (detailBtnIdx === 5) {
                if (seasonsModel.count > 0 && detailItem.mediaType === "series") detailBtnIdx = 6;
                else if (episodesModel.count > 0) detailBtnIdx = 7;
                else detailBtnIdx = 1;
            } else if (detailBtnIdx === 6) {
                detailBtnIdx = episodesModel.count > 0 ? 7 : 1;
            } else if (detailBtnIdx === 7) {
                detailBtnIdx = 1;
            }
        }
    }

    function goHome() {
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        searchQuery = "";
        activeTab = "forme";
        activeLetter = "All";
        selectedGenre = "";
        categoriesExpanded = false;
        tabFocusIdx = 0;
        currentPage = 0;
        focusZone = "grid";
        rebuildFilteredStream();
    }

    function navigate(rawTarget) {
        var t = String(rawTarget || "").trim();
        if (t === "" || t === "https://lamovie.org" || t === "netflix://") {
            goHome();
            return;
        }
        currentUrl = t;
        activeTab = "external";
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        if (nativeWebView) {
            try { nativeWebView.destroy(); } catch (e) {}
            nativeWebView = null;
        }
        mountWebInto(externalWebHost, t, false, "external", "", "");
    }

    function goBack() {
        if (fullscreenVideo) {
            if (osdVisible) {
                osdVisible = false;
                osdHideTimer.stop();
            } else {
                closeFullscreenPlayback();
            }
        } else if (seasonDropdownOpen || episodeDropdownOpen) {
            seasonDropdownOpen = false;
            episodeDropdownOpen = false;
            focusZone = "detail";
        } else if (detailOpen) {
            detailOpen = false;
            previewPaused = false;
            destroyPreviewPlayer();
            focusZone = "grid";
        } else if (activeTab === "external") {
            goHome();
        } else {
            closeInThemeBrowser();
        }
    }

    function loadAllStreamingFeeds(forceRefresh) {
        if (!forceRefresh && typeof api !== "undefined" && api.memory && api.memory.has("STREAM_CACHE_V5")) {
            try {
                var cObj = JSON.parse(String(api.memory.get("STREAM_CACHE_V5")));
                if (cObj && cObj.ts && (Date.now() - cObj.ts) < 900000 && Array.isArray(cObj.items) && cObj.items.length > 8) {
                    var cleanItems = [];
                    var estTmp = [];
                    var tenTmp = [];
                    for (var ci = 0; ci < cObj.items.length; ci++) {
                        var cit = cObj.items[ci];
                        if (!cit || cit.mediaType === "youtube") continue;
                        cleanItems.push(cit);
                        if (String(cit.feedTag || "").indexOf("estrenos") >= 0) estTmp.push(cit);
                        if (String(cit.feedTag || "").indexOf("tendencias") >= 0) tenTmp.push(cit);
                    }
                    allStreamItems = cleanItems;
                    if (estTmp.length > 0) estrenosItems = estTmp;
                    if (tenTmp.length > 0) tendenciasItems = tenTmp;
                    isLoading = false;
                    rebuildFilteredStream();
                    return;
                }
            } catch (eC) {}
        }
        isLoading = true;
        moviesApiPage = 2;
        seriesApiPage = 2;
        fanMoviesApiPage = 2;
        fanSeriesApiPage = 2;
        cinejoyMoviesPage = 2;
        cinejoySeriesPage = 2;
        cinejoyEstrenosPage = 1;
        cinejoyTendenciasPage = 1;
        hasMoreMovies = true;
        hasMoreSeries = true;
        hasMoreFanMovies = true;
        hasMoreFanSeries = true;
        hasMoreCinejoyMovies = true;
        hasMoreCinejoySeries = true;
        hasMoreCinejoyEstrenos = true;
        hasMoreCinejoyTendencias = true;

        var pending = 14;
        var markDone = function() {
            pending--;
            if (pending <= 0) isLoading = false;
        };

        for (var mp = 1; mp <= 2; mp++) {
            fetchLaMovieFeed("listing/movies?page=" + mp + "&postsPerPage=24&postType=movies&orderBy=latest&order=desc", "movie", function(cnt) {
                if (cnt === 0) hasMoreMovies = false;
                markDone();
            });
            fetchFanpelisFeed("listing?page=" + mp + "&posts_per_page=24&post_type=movies&order_by=latest&order=desc", "movie", function(cnt2) {
                if (cnt2 === 0) hasMoreFanMovies = false;
                markDone();
            });
            fetchCineJoyFeed("discover/movie?sort_by=popularity.desc&page=" + mp, "movie", "", function(cntC1) {
                if (cntC1 === 0) hasMoreCinejoyMovies = false;
                markDone();
            });
        }
        for (var sp = 1; sp <= 2; sp++) {
            fetchLaMovieFeed("listing/tvshows?page=" + sp + "&postsPerPage=24&postType=tvshows&orderBy=latest&order=desc", "series", function(cnt3) {
                if (cnt3 === 0) hasMoreSeries = false;
                markDone();
            });
            fetchFanpelisFeed("listing?page=" + sp + "&posts_per_page=24&post_type=tvshows&order_by=latest&order=desc", "series", function(cnt4) {
                if (cnt4 === 0) hasMoreFanSeries = false;
                markDone();
            });
            fetchCineJoyFeed("discover/tv?sort_by=popularity.desc&page=" + sp, "series", "", function(cntC2) {
                if (cntC2 === 0) hasMoreCinejoySeries = false;
                markDone();
            });
        }
        fetchCineJoyFeed("movie/now_playing?page=1", "movie", "estrenos", function(cntE) {
            if (cntE === 0) hasMoreCinejoyEstrenos = false;
            markDone();
        });
        fetchCineJoyFeed("trending/all/week?page=1", "movie", "tendencias", function(cntT) {
            if (cntT === 0) hasMoreCinejoyTendencias = false;
            markDone();
        });
    }

    Component.onCompleted: {
        loadSavedFavorites();
        loadSavedDownloads();
        loadContinueWatching();
        allStreamItems = fallbackCatalog.slice(0);
        rebuildFilteredStream();
    }

    onVisibleChanged: {
        if (visible) {
            loadSavedFavorites();
            loadSavedDownloads();
            loadContinueWatching();
            if (allStreamItems.length <= fallbackCatalog.length) loadAllStreamingFeeds(false);
            browserRoot.forceActiveFocus();
        } else {
            destroyPreviewPlayer();
            destroyFullscreenPlayer();
        }
    }

    Keys.onLeftPressed: {
        if (editingUrl) return;
        if (fullscreenVideo) {
            moveFsControlFocus(-1);
            return;
        }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = (seasonPickerIdx - 1 + seasonsModel.count) % seasonsModel.count;
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.max(0, episodePickerIdx - 1);
            return;
        }
        if (detailOpen) {
            stepDetailHorizontal(-1);
            return;
        }
        if (focusZone === "tabs") {
            tabFocusIdx = (tabFocusIdx - 1 + topNavItems.length) % topNavItems.length;
        } else if (focusZone === "genres") {
            genreFocusIdx = (genreFocusIdx - 1 + genreNavItems.length) % genreNavItems.length;
        } else if (focusZone === "grid") {
            if (gridIndex % gridCols === 0) {
                if (currentPage > 0) {
                    var rowL = Math.floor(gridIndex / gridCols);
                    pendingGridIdx = rowL * gridCols + (gridCols - 1);
                    prevPage();
                }
            } else {
                gridIndex = Math.max(0, gridIndex - 1);
            }
        }
    }
    Keys.onRightPressed: {
        if (editingUrl) return;
        if (fullscreenVideo) {
            moveFsControlFocus(1);
            return;
        }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = (seasonPickerIdx + 1) % seasonsModel.count;
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.min(episodesModel.count - 1, episodePickerIdx + 1);
            return;
        }
        if (detailOpen) {
            stepDetailHorizontal(1);
            return;
        }
        if (focusZone === "tabs") {
            tabFocusIdx = (tabFocusIdx + 1) % topNavItems.length;
        } else if (focusZone === "genres") {
            genreFocusIdx = (genreFocusIdx + 1) % genreNavItems.length;
        } else if (focusZone === "grid" && pageStreamModel.count > 0) {
            var isRowEnd = (gridIndex % gridCols === gridCols - 1) || (gridIndex === pageStreamModel.count - 1);
            if (isRowEnd && (currentPage + 1 < totalPages() || hasAnyMoreFeeds())) {
                var rowR = Math.floor(gridIndex / gridCols);
                pendingGridIdx = rowR * gridCols;
                nextPage();
            } else {
                gridIndex = Math.min(pageStreamModel.count - 1, gridIndex + 1);
            }
        }
    }
    Keys.onUpPressed: {
        if (editingUrl) return;
        if (fullscreenVideo) { wakePlayerOsd(); return; }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = Math.max(0, seasonPickerIdx - 1);
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.max(0, episodePickerIdx - 1);
            return;
        }
        if (detailOpen) {
            stepDetailVertical(-1);
            return;
        }
        if (focusZone === "tabs") {
            focusZone = "search";
        } else if (focusZone === "genres") {
            focusZone = "tabs";
        } else if (focusZone === "grid") {
            if (gridIndex < gridCols) {
                focusZone = (categoriesExpanded || activeTab === "genre") ? "genres" : "tabs";
            } else {
                gridIndex = Math.max(0, gridIndex - gridCols);
            }
        }
    }
    Keys.onDownPressed: {
        if (editingUrl) return;
        if (fullscreenVideo) { wakePlayerOsd(); return; }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = Math.min(seasonsModel.count - 1, seasonPickerIdx + 1);
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.min(episodesModel.count - 1, episodePickerIdx + 1);
            return;
        }
        if (detailOpen) {
            stepDetailVertical(1);
            return;
        }
        if (focusZone === "search") {
            focusZone = "tabs";
        } else if (focusZone === "tabs") {
            if (categoriesExpanded || activeTab === "genre") {
                focusZone = "genres";
                if (typeof genreTabsList !== "undefined") genreTabsList.positionViewAtIndex(genreFocusIdx, ListView.Contain);
            } else focusZone = "grid";
        } else if (focusZone === "genres") {
            focusZone = "grid";
        } else if (pageStreamModel.count > 0) {
            gridIndex = Math.min(pageStreamModel.count - 1, gridIndex + gridCols);
        }
    }
    Keys.onBackPressed: {
        event.accepted = true;
        goBack();
    }
    Keys.onEscapePressed: {
        event.accepted = true;
        goBack();
    }
    Keys.onReleased: {
        if (typeof root !== "undefined" && typeof root.handleGlobalSleepCombo === "function")
            root.handleGlobalSleepCombo(event.key, false, event.isAutoRepeat);
        if (fullscreenVideo && !event.isAutoRepeat) {
            if (event.key === Qt.Key_MediaRewind || event.key === Qt.Key_Comma || event.key === Qt.Key_PageUp
             || event.key === Qt.Key_MediaFastForward || event.key === Qt.Key_Period || event.key === Qt.Key_PageDown) {
                stopCassetteScrub();
            }
        }
    }
    Keys.onPressed: {
        if (typeof root !== "undefined" && typeof root.handleGlobalSleepCombo === "function" && root.handleGlobalSleepCombo(event.key, true, event.isAutoRepeat)) { event.accepted = true; return; }
        var isB = api.keys.isCancel(event) || event.key === Qt.Key_Escape || event.key === Qt.Key_B || event.key === Qt.Key_Backspace;
        if (fullscreenVideo) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                if (osdVisible) {
                    osdVisible = false;
                    osdHideTimer.stop();
                } else {
                    closeFullscreenPlayback();
                }
                return;
            }
            if ((event.key === Qt.Key_Space || event.key === Qt.Key_P) && !event.isAutoRepeat) {
                event.accepted = true;
                fsControlIdx = 2;
                toggleFullscreenPlayPause();
                return;
            }
            if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (!osdVisible) {
                    fsControlIdx = 2;
                    wakePlayerOsd();
                } else {
                    activateFsFocusedControl();
                }
                return;
            }
            if (api.keys.isPrevPage(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (episodesModel.count > 1) playEpisodeOffset(-1);
                else seekFullscreenRelative(-30000);
                return;
            }
            if (api.keys.isNextPage(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (episodesModel.count > 1) playEpisodeOffset(1);
                else seekFullscreenRelative(30000);
                return;
            }
            if (event.key === Qt.Key_MediaRewind || event.key === Qt.Key_Comma || event.key === Qt.Key_PageUp) {
                event.accepted = true;
                startCassetteScrub(-1);
                return;
            }
            if (event.key === Qt.Key_MediaFastForward || event.key === Qt.Key_Period || event.key === Qt.Key_PageDown) {
                event.accepted = true;
                startCassetteScrub(1);
                return;
            }
            if ((api.keys.isDetails(event) || event.key === Qt.Key_Y || event.key === Qt.Key_A) && !event.isAutoRepeat) {
                event.accepted = true;
                cycleAspectMode();
                return;
            }
            wakePlayerOsd();
            return;
        }
        if (seasonDropdownOpen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                seasonDropdownOpen = false;
                focusZone = "detail";
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                pickSeasonFromModal(seasonPickerIdx);
            }
            return;
        }
        if (episodeDropdownOpen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                episodeDropdownOpen = false;
                focusZone = "detail";
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                pickEpisodeFromModal(episodePickerIdx);
            }
            return;
        }
        if (detailOpen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                goBack();
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (detailBtnIdx === 0) togglePreviewPlayback();
                else if (detailBtnIdx === 2) toggleFavorite();
                else if (detailBtnIdx === 3) toggleDownloadItem();
                else if (detailBtnIdx === 4) goBack();
                else if (detailBtnIdx === 5 && playerSourcesModel.count > 0) {
                    selectedPlayerIdx = (selectedPlayerIdx + 1) % playerSourcesModel.count;
                    detailPlayUrl = playerSourcesModel.get(selectedPlayerIdx).url;
                } else if (detailBtnIdx === 6) {
                    openSeasonPickerModal();
                } else if (detailBtnIdx === 7) {
                    openEpisodePickerModal();
                } else {
                    openFullscreenPlayback();
                }
            } else if ((api.keys.isDetails(event) || event.key === Qt.Key_F) && !event.isAutoRepeat) {
                event.accepted = true;
                toggleFavorite();
            } else if (event.key === Qt.Key_M && !event.isAutoRepeat) {
                event.accepted = true;
                previewMuted = !previewMuted;
            }
            return;
        }
        if (isB && !event.isAutoRepeat) {
            event.accepted = true;
            goBack();
        } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
            event.accepted = true;
            if (focusZone === "search") {
                openSearchKeyboard();
            } else if (focusZone === "tabs") {
                activateTopTab(tabFocusIdx);
            } else if (focusZone === "genres") {
                activateGenreItem(genreFocusIdx);
            } else {
                openItemDetail(gridIndex);
            }
        } else if ((api.keys.isFilters(event) || event.key === Qt.Key_Y || event.key === Qt.Key_Z) && !event.isAutoRepeat) {
            event.accepted = true;
            cycleGridZoom();
        } else if ((api.keys.isDetails(event) || event.key === Qt.Key_X || event.key === Qt.Key_Select || event.key === Qt.Key_F3 || event.key === Qt.Key_S) && !event.isAutoRepeat) {
            event.accepted = true;
            openSearchKeyboard();
        } else if (event.key === Qt.Key_F && !event.isAutoRepeat) {
            event.accepted = true;
            toggleFavorite();
        } else if (api.keys.isNextPage(event)) {
            event.accepted = true;
            nextPage();
        } else if (api.keys.isPrevPage(event)) {
            event.accepted = true;
            prevPage();
        }
    }

    Rectangle { anchors.fill: parent; color: "#0B0B0F" }

    // Top Netflix Header Bar (Zero TextInput -> Zero Blue Box!)
    Rectangle {
        id: browserTopBar
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: vpx(58)
        color: "#111116"
        z: 30

        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#27272A" }

        RowLayout {
            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16) }
            spacing: vpx(10)

            Rectangle {
                Layout.preferredWidth: vpx(38); Layout.preferredHeight: vpx(38)
                width: vpx(38); height: vpx(38); radius: vpx(10); color: "#1C1C22"
                Text { anchors.centerIn: parent; text: "<"; color: "#FFFFFF"; font.family: titleFont.name; font.bold: true; font.pixelSize: vpx(18) }
                MouseArea { anchors.fill: parent; onClicked: browserRoot.goBack() }
            }

            Text {
                text: "NETFLIX"
                color: "#E50914"
                font.family: titleFont.name
                font.pixelSize: vpx(25)
                font.bold: true
                font.letterSpacing: 1.5
            }

            Rectangle {
                id: topSearchBox
                Layout.fillWidth: true; Layout.preferredHeight: vpx(38); radius: vpx(10)
                color: browserRoot.focusZone === "search" ? "#24242D" : "#18181D"
                border.color: (browserRoot.editingUrl || browserRoot.focusZone === "search") ? "#FFFFFF" : "#3F3F46"
                border.width: (browserRoot.editingUrl || browserRoot.focusZone === "search") ? vpx(2) : vpx(1)

                Text {
                    anchors { fill: parent; leftMargin: vpx(14); rightMargin: vpx(14) }
                    verticalAlignment: Text.AlignVCenter
                    text: browserRoot.searchQuery !== "" ? ("Search: " + browserRoot.searchQuery) : tr("Search LaMovie + Fanpelis + CineJoy...")
                    color: browserRoot.searchQuery !== "" ? "#FFFFFF" : "#A1A1AA"
                    font.family: titleFont.name; font.pixelSize: vpx(14); elide: Text.ElideRight
                }
                MouseArea { anchors.fill: parent; onClicked: { browserRoot.focusZone = "search"; browserRoot.openSearchKeyboard(); } }
            }

            Rectangle {
                visible: browserRoot.searchQuery !== ""
                Layout.preferredWidth: vpx(66); Layout.preferredHeight: vpx(38); radius: vpx(10); color: "#27272A"
                Text { anchors.centerIn: parent; text: tr("Clear"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: { browserRoot.searchQuery = ""; browserRoot.currentPage = 0; browserRoot.goHome(); } }
            }
        }
    }

    // Horizontal Top Navigation Bar (Replaces Sidebar -> Full-Width Content)
    Rectangle {
        id: netflixTopTabsBar
        visible: browserRoot.activeTab !== "external" && !browserRoot.detailOpen
        anchors { top: browserTopBar.bottom; left: parent.left; right: parent.right }
        height: visible ? vpx(48) : 0
        color: "#121217"
        z: 28

        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#27272A" }

        ListView {
            id: topTabsList
            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16); topMargin: vpx(6); bottomMargin: vpx(6) }
            orientation: ListView.Horizontal
            spacing: vpx(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: browserRoot.tabFocusIdx
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            model: browserRoot.topNavItems
            delegate: Rectangle {
                height: topTabsList.height
                width: topTabRow.implicitWidth + vpx(26)
                radius: vpx(8)
                property bool isActive: (modelData.kind === "categories" && (browserRoot.categoriesExpanded || browserRoot.activeTab === "genre"))
                                     || (modelData.kind === "tab" && browserRoot.activeTab === modelData.id)
                property bool isKb: browserRoot.focusZone === "tabs" && index === browserRoot.tabFocusIdx
                color: isActive ? "#E50914" : (isKb ? "#27272E" : "#1B1B22")
                border.width: isKb ? vpx(2) : (isActive ? 0 : 1)
                border.color: isKb ? "#FFFFFF" : "#2E2E38"

                Row {
                    id: topTabRow
                    anchors.centerIn: parent
                    spacing: vpx(5)
                    Image {
                        visible: Boolean(modelData.icon && modelData.icon !== "")
                        anchors.verticalCenter: parent.verticalCenter
                        width: visible ? vpx(14) : 0
                        height: visible ? vpx(14) : 0
                        source: modelData.icon || ""
                        sourceSize.width: 28; sourceSize.height: 28
                        fillMode: Image.PreserveAspectFit
                    }
                    Text {
                        id: topTabTxt
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: "#FFFFFF"
                        font.family: titleFont.name
                        font.pixelSize: vpx(14)
                        font.bold: isActive || isKb
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { browserRoot.focusZone = "tabs"; browserRoot.activateTopTab(index); }
                }
            }
        }
    }

    // Collapsible Horizontal Genres Strip (when Categorías expanded or genre active)
    Rectangle {
        id: netflixGenreStrip
        visible: browserRoot.activeTab !== "external" && !browserRoot.detailOpen && (browserRoot.categoriesExpanded || browserRoot.activeTab === "genre")
        anchors { top: netflixTopTabsBar.bottom; left: parent.left; right: parent.right }
        height: visible ? vpx(42) : 0
        color: "#18181F"
        z: 27

        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#27272A" }

        ListView {
            id: genreTabsList
            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16); topMargin: vpx(5); bottomMargin: vpx(5) }
            orientation: ListView.Horizontal
            spacing: vpx(7)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: browserRoot.genreFocusIdx
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            model: browserRoot.genreNavItems
            delegate: Rectangle {
                height: genreTabsList.height
                width: gTabTxt.implicitWidth + vpx(22)
                radius: vpx(6)
                property bool isActive: browserRoot.activeTab === "genre" && browserRoot.selectedGenre === modelData.genre
                property bool isKb: browserRoot.focusZone === "genres" && index === browserRoot.genreFocusIdx
                color: isActive ? "#E50914" : (isKb ? "#2C2C36" : "#22222A")
                border.width: isKb ? vpx(2) : (isActive ? 0 : 1)
                border.color: isKb ? "#FFFFFF" : "#34343F"

                Text {
                    id: gTabTxt
                    anchors.centerIn: parent
                    text: modelData.label
                    color: "#FFFFFF"
                    font.family: titleFont.name
                    font.pixelSize: vpx(13)
                    font.bold: isActive || isKb
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { browserRoot.focusZone = "genres"; browserRoot.activateGenreItem(index); }
                }
            }
        }
    }

    // Full-Width Content Body (Grid / External / Detail)
    Item {
        id: browserContentBody
        anchors {
            top: browserRoot.detailOpen ? browserTopBar.bottom : (netflixGenreStrip.visible ? netflixGenreStrip.bottom : (netflixTopTabsBar.visible ? netflixTopTabsBar.bottom : browserTopBar.bottom))
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }

        Item {
            visible: browserRoot.activeTab === "external"
            anchors.fill: parent
            Item { id: externalWebHost; anchors { top: parent.top; bottom: extBar.top; left: parent.left; right: parent.right } }
            Rectangle {
                id: extBar
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: vpx(46)
                color: "#14141A"
                Row {
                    anchors.centerIn: parent; spacing: vpx(16)
                    Text { text: browserRoot.currentUrl; color: "#D4D4D8"; font.pixelSize: vpx(13); elide: Text.ElideRight; width: vpx(420) }
                    Rectangle {
                        width: vpx(130); height: vpx(32); radius: vpx(6); color: "#2563EB"
                        Text { anchors.centerIn: parent; text: tr("Open Chrome"); color: "#FFFFFF"; font.pixelSize: vpx(13); font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: Qt.openUrlExternally(browserRoot.currentUrl) }
                    }
                    Rectangle {
                        width: vpx(130); height: vpx(32); radius: vpx(6); color: "#E50914"
                        Text { anchors.centerIn: parent; text: tr("Back to Netflix"); color: "#FFFFFF"; font.pixelSize: vpx(13); font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: browserRoot.goHome() }
                    }
                }
            }
        }

        // Streaming Cards Grid (4x4 / 3x3 / 2x1 Carousel) + Bottom A-Z Bar & Prev/Next Pagination
        Item {
            visible: browserRoot.activeTab !== "external" && !browserRoot.detailOpen
            anchors { fill: parent; margins: vpx(14) }

            Text {
                visible: pageStreamModel.count === 0
                anchors.centerIn: streamGridWrap
                text: browserRoot.activeTab === "favorites"
                      ? tr("No Favorites matched. Press F inside any movie or series.")
                      : (browserRoot.isLoading ? tr("Loading streaming catalog...") : tr("No titles matched. Press Next Page or pick another letter."))
                color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(17)
            }

            Item {
                id: streamGridWrap
                anchors { top: parent.top; left: parent.left; right: parent.right; bottom: netflixAzBar.top; bottomMargin: vpx(8) }
                clip: true

                GridView {
                    id: streamGrid
                    x: browserRoot.gridAnimOffset
                    y: 0
                    width: parent.width
                    height: parent.height
                    clip: true
                    cellWidth: Math.floor(width / browserRoot.gridCols)
                    cellHeight: browserRoot.gridCols === 2 ? Math.floor(height - vpx(8)) : (browserRoot.gridCols === 3 ? Math.floor(height / 3) : Math.floor(height / 4))
                    model: pageStreamModel
                    currentIndex: browserRoot.gridIndex

                    delegate: Item {
                        width: streamGrid.cellWidth; height: streamGrid.cellHeight
                        property bool selected: browserRoot.focusZone === "grid" && index === browserRoot.gridIndex
                        property bool isFav: browserRoot.isFavoriteItem(model.slug)

                        Rectangle {
                            anchors { fill: parent; margins: browserRoot.gridCols === 2 ? vpx(10) : vpx(6) }
                            radius: vpx(12); color: "#18181F"; clip: true
                            scale: selected && browserRoot.gridCols === 2 ? 1.015 : 1.0
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Item {
                                id: mediaThumbWrap
                                anchors { top: parent.top; left: parent.left; right: parent.right }
                                height: browserRoot.gridCols === 2 ? Math.round(parent.height * 0.72) : Math.round(parent.height * 0.62); clip: true
                                Image { anchors.fill: parent; source: model.backdrop || model.thumb; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true }
                                Rectangle {
                                    anchors { top: parent.top; left: parent.left; margins: vpx(6) }
                                    height: vpx(20); width: srcTxt.implicitWidth + vpx(12); radius: vpx(5)
                                    color: model.mediaType === "series" ? "#7C3AED" : "#E50914"
                                    Text { id: srcTxt; anchors.centerIn: parent; text: model.mediaType === "series" ? "SERIES" : "MOVIE"; color: "#FFFFFF"; font.pixelSize: vpx(10); font.bold: true }
                                }
                                Rectangle {
                                    visible: isFav
                                    anchors { top: parent.top; right: parent.right; margins: vpx(6) }
                                    width: vpx(24); height: vpx(24); radius: vpx(12); color: "#E50914"
                                    Text { anchors.centerIn: parent; text: "★"; color: "#FDE047"; font.pixelSize: vpx(13) }
                                }
                            }

                            Column {
                                anchors { top: mediaThumbWrap.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: vpx(8) }
                                spacing: vpx(3)
                                Text {
                                    width: parent.width; text: model.title; color: "#FFFFFF"
                                    font.family: titleFont.name
                                    font.pixelSize: browserRoot.gridCols === 2 ? vpx(18) : (browserRoot.gridCols === 3 ? vpx(15) : vpx(14))
                                    font.bold: true; elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: (model.source || "LaMovie") + " · " + (model.genre || "")
                                    color: model.sourceProvider === "cinejoy" ? "#10B981" : (model.sourceProvider === "fanpelis" ? "#38BDF8" : "#E50914")
                                    font.family: titleFont.name; font.pixelSize: browserRoot.gridCols === 2 ? vpx(13) : vpx(11); font.bold: true; elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                anchors.fill: parent; radius: vpx(12); color: "transparent"
                                border.width: selected ? vpx(4) : 1
                                border.color: selected ? "#E50914" : "#27272A"
                                z: 20
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { browserRoot.focusZone = "grid"; browserRoot.gridIndex = index; browserRoot.openItemDetail(index); }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: netflixAzBar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: vpx(40)
                radius: vpx(8)
                color: "#15151C"
                border.width: 1
                border.color: "#27272A"

                RowLayout {
                    anchors { fill: parent; leftMargin: vpx(8); rightMargin: vpx(8) }
                    spacing: vpx(8)

                    Rectangle {
                        Layout.preferredWidth: vpx(28); Layout.preferredHeight: vpx(28)
                        radius: vpx(6)
                        color: browserRoot.currentPage > 0 ? "#27272A" : "#18181D"
                        Text {
                            anchors.centerIn: parent; text: "<"
                            color: browserRoot.currentPage > 0 ? "#FFFFFF" : "#71717A"
                            font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                        }
                        MouseArea { anchors.fill: parent; enabled: browserRoot.currentPage > 0; onClicked: browserRoot.prevPage() }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: netflixAzRow.implicitWidth
                        clip: true

                        Row {
                            id: netflixAzRow
                            height: parent.height
                            spacing: vpx(4)
                            Repeater {
                                model: browserRoot.alphabetLetters
                                delegate: Rectangle {
                                    property bool cur: browserRoot.activeLetter === modelData
                                    width: modelData === "All" ? vpx(36) : vpx(26)
                                    height: vpx(26)
                                    radius: vpx(6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: cur ? "#E50914" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: cur ? "#FFFFFF" : "#D4D4D8"
                                        font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: browserRoot.selectAlphabetLetter(modelData) }
                                }
                            }
                        }
                    }

                    Text {
                        text: "Page " + (browserRoot.currentPage + 1) + "/" + browserRoot.totalPages() + (browserRoot.hasAnyMoreFeeds() ? "+" : "")
                        color: "#D4D4D8"
                        font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true
                    }

                    Rectangle {
                        property bool canNext: (browserRoot.currentPage + 1 < browserRoot.totalPages()) || browserRoot.hasAnyMoreFeeds()
                        Layout.preferredWidth: vpx(28); Layout.preferredHeight: vpx(28)
                        radius: vpx(6)
                        color: canNext ? "#E50914" : "#18181D"
                        Text {
                            anchors.centerIn: parent; text: ">"
                            color: canNext ? "#FFFFFF" : "#71717A"
                            font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                        }
                        MouseArea { anchors.fill: parent; enabled: parent.canNext; onClicked: browserRoot.nextPage() }
                    }
                }
            }
        }

        // Full-Width Nintendo-Style Detail Page (Matches Preview 1:1 + Fluid Selector + Dark Pickers)
        Rectangle {
            id: detailPage
            visible: browserRoot.activeTab !== "external" && browserRoot.detailOpen
            anchors.fill: parent; color: "#0B0B0F"; z: 35

            RowLayout {
                anchors { fill: parent; margins: vpx(24) }
                spacing: vpx(24)

                // Left: 16:9 Bounded Preview + Single Clean Row of Action Buttons
                ColumnLayout {
                    Layout.preferredWidth: Math.round(parent.width * 0.48)
                    Layout.fillHeight: true
                    spacing: vpx(14)

                    Rectangle {
                        id: detailPreviewBox
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(parent.height - vpx(62), Math.round(Math.round(detailPage.width * 0.48) * 9 / 16))
                        radius: vpx(14); color: "#050507"; clip: true
                        border.width: 2; border.color: "#E50914"

                        Image { anchors.fill: parent; source: browserRoot.detailBackdrop; fillMode: Image.PreserveAspectCrop }
                        Video {
                            id: previewVideoPlayer
                            anchors.fill: parent
                            source: (!browserRoot.previewPaused && !browserRoot.fullscreenVideo) ? browserRoot.detailPreviewDirectUrl : ""
                            fillMode: VideoOutput.PreserveAspectCrop
                            autoPlay: true
                            muted: browserRoot.previewMuted
                            volume: browserRoot.previewMuted ? 0.0 : 0.5
                            visible: browserRoot.detailPreviewDirectUrl !== "" && !browserRoot.previewPaused && !browserRoot.fullscreenVideo && previewVideoPlayer.hasVideo
                        }
                        Item { id: previewVideoHost; anchors.fill: parent; visible: browserRoot.detailPreviewDirectUrl === "" && !browserRoot.previewPaused && !browserRoot.fullscreenVideo; enabled: false }
                        Rectangle {
                            anchors { top: parent.top; right: parent.right; margins: vpx(10) }
                            width: muteBadgeTxt.implicitWidth + vpx(20); height: vpx(26); radius: vpx(13)
                            color: "#CC0B0B0F"; border.width: 1; border.color: "#44FFFFFF"
                            z: 5
                            Text {
                                id: muteBadgeTxt
                                anchors.centerIn: parent
                                text: browserRoot.previewMuted ? tr("Muted") : tr("Audio On")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    browserRoot.previewMuted = !browserRoot.previewMuted;
                                }
                            }
                        }
                        MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 0; browserRoot.togglePreviewPlayback(); } }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: vpx(8)

                        Rectangle {
                            id: detailWatchBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(10); color: "#E50914"
                            Row {
                                anchors.centerIn: parent; spacing: vpx(6)
                                Image {
                                    width: vpx(14); height: vpx(14); anchors.verticalCenter: parent.verticalCenter
                                    source: "../assets/images/icons/media_play.svg"
                                    sourceSize.width: 32; sourceSize.height: 32
                                    layer.enabled: true
                                    layer.effect: ColorOverlay { color: "#FFFFFF" }
                                }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: tr("Watch"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 1; browserRoot.openFullscreenPlayback(); } }
                        }

                        Rectangle {
                            id: detailFavBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(10)
                            color: browserRoot.isFavoriteItem(browserRoot.detailItem.slug) ? "#D97706" : "#1C1C24"
                            border.width: 1; border.color: "#3F3F46"
                            Text { anchors.centerIn: parent; text: browserRoot.isFavoriteItem(browserRoot.detailItem.slug) ? tr("★ Favorited") : tr("☆ Favorite"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 2; browserRoot.toggleFavorite(); } }
                        }

                        Rectangle {
                            id: detailDlBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(10)
                            color: browserRoot.isDownloadedItem(browserRoot.detailItem.slug) ? "#0284C7" : "#1C1C24"
                            border.width: 1; border.color: "#3F3F46"
                            Text { anchors.centerIn: parent; text: browserRoot.isDownloadedItem(browserRoot.detailItem.slug) ? tr("✓ Saved") : tr("↓ Download"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 3; browserRoot.toggleDownloadItem(); } }
                        }

                        Rectangle {
                            id: detailBackBtn
                            Layout.preferredWidth: vpx(84); Layout.preferredHeight: vpx(44); radius: vpx(10)
                            color: "#1C1C24"; border.width: 1; border.color: "#3F3F46"
                            Text { anchors.centerIn: parent; text: tr("Back"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 4; browserRoot.goBack(); } }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // Right: Metadata, Synopsis, Servers, & Strict 2-Line Season / Episode Triggers
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: vpx(10)

                    Row {
                        spacing: vpx(8)
                        Rectangle {
                            height: vpx(22); width: badgeTypeTxt.implicitWidth + vpx(14); radius: vpx(4); color: "#E50914"
                            Text {
                                id: badgeTypeTxt
                                anchors.centerIn: parent
                                text: (browserRoot.detailItem.mediaType === "series" ? "SERIES" : "MOVIE") + " · " + (browserRoot.detailItem.source || "LaMovie")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                            }
                        }
                        Text {
                            visible: Boolean(browserRoot.detailItem.year)
                            anchors.verticalCenter: parent.verticalCenter
                            text: browserRoot.detailItem.year || ""
                            color: "#D4D4D8"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                        }
                        Text {
                            visible: Boolean(browserRoot.detailItem.rating)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "★ " + (browserRoot.detailItem.rating || "")
                            color: "#FBBF24"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                        }
                    }

                    Text {
                        Layout.fillWidth: true; text: browserRoot.detailItem.title || ""; color: "#FFFFFF"
                        font.family: titleFont.name; font.pixelSize: Math.round(screenheight * 0.038); font.bold: true; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: browserRoot.detailItem.genre || ""
                        color: browserRoot.detailItem.sourceProvider === "fanpelis" ? "#38BDF8" : "#F87171"
                        font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true; elide: Text.ElideRight
                    }

                    Flickable {
                        Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: width; contentHeight: detailSynopsisCol.implicitHeight + vpx(8); clip: true
                        Column {
                            id: detailSynopsisCol
                            width: parent.width
                            spacing: vpx(8)
                            Text {
                                width: parent.width; text: browserRoot.detailSynopsis; color: "#D4D4D8"
                                font.family: titleFont.name; font.pixelSize: Math.round(screenheight * 0.022); wrapMode: Text.WordWrap; lineHeight: 1.38
                            }
                        }
                    }

                    // Server source pills compact single horizontal strip
                    ListView {
                        id: detailServersRow
                        visible: playerSourcesModel.count > 0
                        Layout.fillWidth: true; Layout.preferredHeight: vpx(34)
                        orientation: ListView.Horizontal; spacing: vpx(6); clip: true
                        model: playerSourcesModel
                        delegate: Rectangle {
                            width: srvLbl.implicitWidth + vpx(18); height: vpx(32); radius: vpx(6)
                            color: browserRoot.selectedPlayerIdx === index ? "#E50914" : "#1C1C24"
                            border.width: 1; border.color: browserRoot.selectedPlayerIdx === index ? "#E50914" : "#34343E"
                            Text { id: srvLbl; anchors.centerIn: parent; text: model.label; color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 5; browserRoot.selectedPlayerIdx = index; browserRoot.detailPlayUrl = model.url; } }
                        }
                    }

                    // Strict 2-Line Nintendo-Style Selectors (Line 1: Season, Line 2: Episode -> opens Spacious Dark Modal)
                    Rectangle {
                        id: detailSeasonBtn
                        visible: seasonsModel.count > 0 && browserRoot.detailItem.mediaType === "series"
                        onVisibleChanged: Qt.callLater(browserRoot.syncDetailSelector)
                        Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(8)
                        color: "#14151B"; border.width: 1; border.color: "#3A3D46"
                        RowLayout {
                            anchors { fill: parent; leftMargin: vpx(14); rightMargin: vpx(14) }
                            Text {
                                text: tr("SEASON")
                                color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true; font.letterSpacing: 1.0
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: tr("Season ") + browserRoot.activeSeason
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                            }
                            Image {
                                width: vpx(14); height: vpx(14)
                                source: "../assets/images/icons/chevron_down.svg"
                                sourceSize.width: 32; sourceSize.height: 32
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#9CA3AF" }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { browserRoot.detailBtnIdx = 6; browserRoot.openSeasonPickerModal(); }
                        }
                    }

                    Rectangle {
                        id: detailEpisodeBtn
                        visible: episodesModel.count > 0
                        onVisibleChanged: Qt.callLater(browserRoot.syncDetailSelector)
                        Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(8)
                        color: "#14151B"; border.width: 1; border.color: "#3A3D46"
                        RowLayout {
                            anchors { fill: parent; leftMargin: vpx(14); rightMargin: vpx(14) }
                            spacing: vpx(10)
                            Text {
                                text: tr("EPISODE")
                                color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true; font.letterSpacing: 1.0
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: (episodesModel.count > 0 && browserRoot.selectedEpisodeIdx < episodesModel.count)
                                      ? ((browserRoot.selectedEpisodeIdx + 1) + ". " + episodesModel.get(browserRoot.selectedEpisodeIdx).title)
                                      : tr("Select Episode")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true; elide: Text.ElideRight
                            }
                            Image {
                                width: vpx(14); height: vpx(14)
                                source: "../assets/images/icons/chevron_down.svg"
                                sourceSize.width: 32; sourceSize.height: 32
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#9CA3AF" }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { browserRoot.detailBtnIdx = 7; browserRoot.openEpisodePickerModal(); }
                        }
                    }
                }
            }

            // Fluid Animated Selector Frame Gliding Across Controls on Detail Screen
            Rectangle {
                id: detailFluidSelector
                visible: false
                color: "transparent"
                border.width: vpx(3)
                border.color: "#FFFFFF"
                radius: vpx(12)
                z: 45
                Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on radius { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            }
        }
    }

    // Spacious Dark UserSelectOverlay-Style Season Picker Modal
    Rectangle {
        visible: browserRoot.detailOpen && browserRoot.seasonDropdownOpen && seasonsModel.count > 0
        anchors.fill: parent
        color: "#88000000"
        z: 90

        MouseArea {
            anchors.fill: parent
            onClicked: { browserRoot.seasonDropdownOpen = false; browserRoot.focusZone = "detail"; }
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.min(Math.round(parent.height * 0.56), Math.max(vpx(220), Math.ceil(seasonsModel.count / 3) * vpx(66) + vpx(90)))
            color: "#22242A"
            z: 91

            MouseArea { anchors.fill: parent }
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#3B3F4A" }

            RowLayout {
                id: seasonModalHeader
                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: vpx(32); rightMargin: vpx(32) }
                height: vpx(58)
                Text {
                    text: tr("Select Season")
                    color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(22); font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: tr("A Select  ·  B Cancel")
                    color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                }
            }
            Rectangle { anchors.top: seasonModalHeader.bottom; width: parent.width; height: 1; color: "#3B3F4A" }

            GridView {
                id: seasonModalGrid
                anchors { top: seasonModalHeader.bottom; topMargin: vpx(14); bottom: parent.bottom; bottomMargin: vpx(14); left: parent.left; leftMargin: vpx(32); right: parent.right; rightMargin: vpx(32) }
                clip: true
                cellWidth: Math.floor(width / 3)
                cellHeight: vpx(62)
                model: seasonsModel
                currentIndex: browserRoot.seasonPickerIdx
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
                delegate: Item {
                    width: seasonModalGrid.cellWidth; height: seasonModalGrid.cellHeight
                    property bool isKb: index === browserRoot.seasonPickerIdx
                    property bool isAct: browserRoot.activeSeason === model.seasonNum
                    Rectangle {
                        anchors { fill: parent; margins: vpx(6) }
                        radius: vpx(8)
                        color: isAct ? "#E50914" : "#2C2F37"
                        border.width: isKb ? vpx(3) : 1
                        border.color: isKb ? "#FFFFFF" : "#3B3F4A"
                        RowLayout {
                            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16) }
                            Text {
                                Layout.fillWidth: true
                                text: tr("Season ") + model.seasonNum
                                color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(16); font.bold: true
                            }
                            Text {
                                visible: isAct
                                text: tr("ACTIVE")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: browserRoot.pickSeasonFromModal(index)
                        }
                    }
                }
            }
        }
    }

    // Spacious Dark UserSelectOverlay-Style Episode Picker Modal
    Rectangle {
        visible: browserRoot.detailOpen && browserRoot.episodeDropdownOpen && episodesModel.count > 0
        anchors.fill: parent
        color: "#88000000"
        z: 90

        MouseArea {
            anchors.fill: parent
            onClicked: { browserRoot.episodeDropdownOpen = false; browserRoot.focusZone = "detail"; }
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.min(Math.round(parent.height * 0.68), Math.max(vpx(240), episodesModel.count * vpx(56) + vpx(90)))
            color: "#22242A"
            z: 91

            MouseArea { anchors.fill: parent }
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#3B3F4A" }

            RowLayout {
                id: episodeModalHeader
                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: vpx(32); rightMargin: vpx(32) }
                height: vpx(58)
                Text {
                    text: tr("Season ") + browserRoot.activeSeason + " · " + tr("Episodes")
                    color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(22); font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: tr("A Select  ·  B Cancel")
                    color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                }
            }
            Rectangle { anchors.top: episodeModalHeader.bottom; width: parent.width; height: 1; color: "#3B3F4A" }

            ListView {
                id: episodeModalList
                anchors { top: episodeModalHeader.bottom; topMargin: vpx(12); bottom: parent.bottom; bottomMargin: vpx(14); left: parent.left; leftMargin: vpx(32); right: parent.right; rightMargin: vpx(32) }
                clip: true
                spacing: vpx(8)
                model: episodesModel
                currentIndex: browserRoot.episodePickerIdx
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Rectangle {
                    width: episodeModalList.width; height: vpx(50); radius: vpx(8)
                    property bool isKb: index === browserRoot.episodePickerIdx
                    property bool isAct: browserRoot.selectedEpisodeIdx === index
                    color: isAct ? "#E50914" : "#2C2F37"
                    border.width: isKb ? vpx(3) : 1
                    border.color: isKb ? "#FFFFFF" : "#3B3F4A"

                    RowLayout {
                        anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16) }
                        Text {
                            Layout.fillWidth: true
                            text: (index + 1) + ". " + model.title
                            color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(15); font.bold: isKb || isAct; elide: Text.ElideRight
                        }
                        Image {
                            visible: isAct
                            width: vpx(14); height: vpx(14)
                            source: "../assets/images/icons/media_play.svg"
                            sourceSize.width: 32; sourceSize.height: 32
                            layer.enabled: true
                            layer.effect: ColorOverlay { color: "#FFFFFF" }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: browserRoot.pickEpisodeFromModal(index)
                    }
                }
            }
        }
    }

    // Fullscreen Streaming Overlay (Ambient Artwork Under ALL Videos + Frosted Transition + ParadiseTV Lower-Third + Flat Nintendo Black Switch Controls)
    Rectangle {
        visible: browserRoot.fullscreenVideo
        anchors.fill: parent
        color: "#090A0F"
        z: 120

        // Ambient movie artwork backdrop replacing all black bars across all 4 aspect styles
        Image {
            id: ambientBackArt
            anchors.fill: parent
            source: browserRoot.detailBackdrop || browserRoot.detailItem.thumb || ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            visible: false
        }
        FastBlur {
            anchors.fill: parent
            source: ambientBackArt
            radius: 44
            transparentBorder: false
        }
        Rectangle {
            anchors.fill: parent
            color: "#55090A10"
        }
        // Subtle Switch ambient surround trim decals
        Rectangle {
            anchors { fill: parent; margins: vpx(12) }
            radius: vpx(14)
            color: "transparent"
            border.width: 1
            border.color: "#22FFFFFF"
        }
        Rectangle {
            anchors { top: parent.top; left: parent.left; margins: vpx(20) }
            width: vpx(6); height: vpx(72); radius: vpx(3); color: "#660AB5E6"
        }
        Rectangle {
            anchors { bottom: parent.bottom; right: parent.right; margins: vpx(20) }
            width: vpx(6); height: vpx(72); radius: vpx(3); color: "#66FF3C28"
        }

        // Aspect Ratio Video Frame (0=Fit, 1=16:9, 2=1:1 Square, 3=Fill)
        Item {
            id: fullscreenHost
            anchors.centerIn: parent
            width: browserRoot.aspectMode === 2
                   ? Math.min(parent.width, parent.height)
                   : (browserRoot.aspectMode === 1 ? Math.min(parent.width, Math.round(parent.height * 16 / 9)) : parent.width)
            height: browserRoot.aspectMode === 1
                    ? Math.min(parent.height, Math.round(parent.width * 9 / 16))
                    : parent.height
            clip: true

            Video {
                id: fullscreenVideoPlayer
                anchors.fill: parent
                source: browserRoot.activeFullscreenStream
                fillMode: (browserRoot.aspectMode === 3 || browserRoot.aspectMode === 2) ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
                autoPlay: true
                muted: false
                volume: 1.0
                visible: browserRoot.activeFullscreenStream !== ""
                onStatusChanged: {
                    if (status === MediaPlayer.Loaded || status === MediaPlayer.Buffered) {
                        browserRoot.markFsVideoReady();
                    } else if (status === MediaPlayer.EndOfMedia) {
                        if (episodesModel.count > 1 && browserRoot.selectedEpisodeIdx + 1 < episodesModel.count) {
                            browserRoot.playEpisodeOffset(1);
                        } else {
                            browserRoot.wakePlayerOsd();
                        }
                    } else if (status === MediaPlayer.InvalidMedia) {
                        if (browserRoot.fullscreenVideo && browserRoot.detailItem && browserRoot.detailItem.dmId) {
                            var dmFallback = "https://www.dailymotion.com/embed/video/" + browserRoot.detailItem.dmId + "?autoplay=1";
                            browserRoot.activeFullscreenStream = "";
                            browserRoot.mountWebInto(fullscreenHost, dmFallback, false, "full", "", "");
                        }
                    }
                }
                onPlaybackStateChanged: {
                    if (playbackState === MediaPlayer.PlayingState) {
                        browserRoot.markFsVideoReady();
                    }
                }
            }
        }

        // Smooth Frosted Scrim While Loading / Switching Streams or Episodes
        Rectangle {
            anchors.fill: parent
            z: 15
            color: "#4D000000"
            opacity: !browserRoot.fsVideoReady ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
        }

        Text {
            visible: !browserRoot.fsVideoReady && (browserRoot.fullscreenPending || browserRoot.fullscreenStatusText !== "")
            anchors.centerIn: parent
            z: 16
            text: browserRoot.fullscreenStatusText !== "" ? browserRoot.fullscreenStatusText : tr("Loading stream...")
            color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(20); font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            z: 5
            onClicked: browserRoot.wakePlayerOsd()
        }

        /* SKL3_PARADISE_TV_OVERLAY */
        // Full-Bleed Corner Black-to-Transparent Radial Vignette + "YOU'RE WATCHING" Lower-Third + 108px ParadiseTV Logo
        Item {
            id: paradiseTvIntroOverlay
            anchors.fill: parent
            z: 18
            opacity: (browserRoot.fullscreenVideo && (browserRoot.fsLogoOverlayVisible || !browserRoot.fsVideoReady)) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

            Canvas {
                id: paradiseRadialVignette
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var rLeft = Math.max(width, height) * 0.72;
                    var gradL = ctx.createRadialGradient(0, height, 0, 0, height, rLeft);
                    gradL.addColorStop(0.0, "rgba(0, 0, 0, 0.88)");
                    gradL.addColorStop(0.42, "rgba(0, 0, 0, 0.48)");
                    gradL.addColorStop(0.68, "rgba(0, 0, 0, 0.14)");
                    gradL.addColorStop(0.90, "rgba(0, 0, 0, 0.0)");
                    ctx.fillStyle = gradL;
                    ctx.fillRect(0, 0, width, height);

                    var rRight = Math.max(width, height) * 0.48;
                    var gradR = ctx.createRadialGradient(width, height, 0, width, height, rRight);
                    gradR.addColorStop(0.0, "rgba(0, 0, 0, 0.86)");
                    gradR.addColorStop(0.45, "rgba(0, 0, 0, 0.42)");
                    gradR.addColorStop(0.75, "rgba(0, 0, 0, 0.12)");
                    gradR.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                    ctx.fillStyle = gradR;
                    ctx.fillRect(0, 0, width, height);
                }
            }

            Column {
                id: paradiseTitleMetaCol
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                    leftMargin: vpx(40)
                    bottomMargin: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? vpx(164) : vpx(32)
                }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                width: parent.width * 0.64
                spacing: vpx(6)
                opacity: (browserRoot.fsTitleOverlayVisible || !browserRoot.fsVideoReady) ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

                Text {
                    text: "YOU'RE WATCHING"
                    color: "#D9FFFFFF"
                    font.family: titleFont.name; font.pixelSize: vpx(20); font.bold: true; font.letterSpacing: 3.0
                }
                Text {
                    width: parent.width
                    text: String((browserRoot.detailItem && browserRoot.detailItem.title) || "").replace(/\s*\([^)]*\)/g, "").replace(/\s*\[[^\]]*\]/g, "").trim()
                    color: "#FFFFFF"
                    font.family: titleFont.name; font.pixelSize: vpx(56); font.bold: true; font.letterSpacing: -2.2
                    lineHeight: 0.98; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                }
                Text {
                    property string cleanYear: (browserRoot.detailItem && browserRoot.detailItem.year) ? String(browserRoot.detailItem.year) : ""
                    property string epStr: (browserRoot.detailItem && browserRoot.detailItem.mediaType === "series" && episodesModel.count > 0 && browserRoot.selectedEpisodeIdx >= 0 && browserRoot.selectedEpisodeIdx < episodesModel.count)
                        ? ("S" + browserRoot.activeSeason + " · E" + (browserRoot.selectedEpisodeIdx + 1) + (episodesModel.get(browserRoot.selectedEpisodeIdx).title ? (" — " + episodesModel.get(browserRoot.selectedEpisodeIdx).title) : ""))
                        : ""
                    text: cleanYear !== "" && epStr !== "" ? (cleanYear + "  •  " + epStr) : (cleanYear || epStr)
                    visible: text !== ""
                    color: "#F0FFFFFF"
                    font.family: titleFont.name; font.pixelSize: vpx(21); font.bold: true
                    elide: Text.ElideRight
                    width: parent.width
                }
            }

            Image {
                source: "../assets/images/paradise-tv-logo.png"
                height: vpx(108)
                fillMode: Image.PreserveAspectFit
                smooth: true
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    rightMargin: vpx(40)
                    bottomMargin: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? vpx(164) : vpx(32)
                }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            }
        }

        // Flat Dark UserSelectOverlay-Style Bottom Media Controls (Slow Soft Reveal & 3s Auto-Hide)
        Rectangle {
            id: switchPlayerOsd
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: vpx(132)
            color: "#EB22242A"
            z: 20
            opacity: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#3B3F4A" }

            Column {
                anchors { fill: parent; leftMargin: vpx(32); rightMargin: vpx(32); topMargin: vpx(14); bottomMargin: vpx(14) }
                spacing: vpx(14)

                // Time Scrubber Above with Start - End Timestamps
                RowLayout {
                    width: parent.width
                    spacing: vpx(14)
                    Text {
                        text: browserRoot.formatMsTime(fullscreenVideoPlayer.position)
                        color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: vpx(10)
                        radius: vpx(5)
                        color: "#3B3F4A"
                        property real prog: fullscreenVideoPlayer.duration > 0 ? Math.min(1, Math.max(0, fullscreenVideoPlayer.position / fullscreenVideoPlayer.duration)) : 0
                        Rectangle {
                            width: Math.max(vpx(10), parent.width * parent.prog)
                            height: parent.height
                            radius: vpx(5)
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (fullscreenVideoPlayer.duration > 0 && fullscreenVideoPlayer.seekable) {
                                    var ratio = Math.min(1, Math.max(0, mouse.x / width));
                                    fullscreenVideoPlayer.seek(ratio * fullscreenVideoPlayer.duration);
                                    browserRoot.wakePlayerOsd();
                                }
                            }
                        }
                    }
                    Text {
                        text: browserRoot.formatMsTime(fullscreenVideoPlayer.duration)
                        color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                    }
                }

                // Big Flat Dark Media Control Buttons (D-Pad Focusable via fsControlIdx, Zero Canvas)
                Item {
                    width: parent.width
                    height: vpx(54)

                    Row {
                        anchors.centerIn: parent
                        spacing: vpx(14)

                        // 0: Prev Episode
                        Rectangle {
                            visible: episodesModel.count > 1
                            width: vpx(58); height: vpx(50); radius: vpx(10)
                            color: browserRoot.fsControlIdx === 0 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 0 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 0 ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(22); height: vpx(22)
                                source: "../assets/images/icons/media_prev.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: browserRoot.selectedEpisodeIdx > 0 ? "#FFFFFF" : "#6B7280" }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 0; browserRoot.playEpisodeOffset(-1); } }
                        }

                        // 1: Rewind
                        Rectangle {
                            width: vpx(64); height: vpx(50); radius: vpx(10)
                            color: browserRoot.scrubDirection < 0 ? "#E50914" : (browserRoot.fsControlIdx === 1 ? "#1C1E24" : "#2C2F37")
                            border.width: (browserRoot.scrubDirection < 0 || browserRoot.fsControlIdx === 1) ? vpx(3) : 1
                            border.color: (browserRoot.scrubDirection < 0 || browserRoot.fsControlIdx === 1) ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(24); height: vpx(24)
                                source: "../assets/images/icons/media_rw.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#FFFFFF" }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onPressed: { browserRoot.fsControlIdx = 1; browserRoot.startCassetteScrub(-1); }
                                onReleased: browserRoot.stopCassetteScrub()
                                onCanceled: browserRoot.stopCassetteScrub()
                            }
                        }

                        // 2: Play / Pause
                        Rectangle {
                            width: vpx(82); height: vpx(54); radius: vpx(12)
                            color: browserRoot.fsControlIdx === 2 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 2 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 2 ? "#FFFFFF" : "#4B5563"
                            property bool isPlaying: fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState
                            Image {
                                anchors.centerIn: parent; width: vpx(24); height: vpx(24)
                                source: parent.isPlaying ? "../assets/images/icons/media_pause.svg" : "../assets/images/icons/media_play.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#FFFFFF" }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 2; browserRoot.toggleFullscreenPlayPause(); } }
                        }

                        // 3: Fast-Forward
                        Rectangle {
                            width: vpx(64); height: vpx(50); radius: vpx(10)
                            color: browserRoot.scrubDirection > 0 ? "#E50914" : (browserRoot.fsControlIdx === 3 ? "#1C1E24" : "#2C2F37")
                            border.width: (browserRoot.scrubDirection > 0 || browserRoot.fsControlIdx === 3) ? vpx(3) : 1
                            border.color: (browserRoot.scrubDirection > 0 || browserRoot.fsControlIdx === 3) ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(24); height: vpx(24)
                                source: "../assets/images/icons/media_ff.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#FFFFFF" }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onPressed: { browserRoot.fsControlIdx = 3; browserRoot.startCassetteScrub(1); }
                                onReleased: browserRoot.stopCassetteScrub()
                                onCanceled: browserRoot.stopCassetteScrub()
                            }
                        }

                        // 4: Next Episode
                        Rectangle {
                            visible: episodesModel.count > 1
                            width: vpx(58); height: vpx(50); radius: vpx(10)
                            color: browserRoot.fsControlIdx === 4 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 4 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 4 ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(22); height: vpx(22)
                                source: "../assets/images/icons/media_next.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: (browserRoot.selectedEpisodeIdx + 1 < episodesModel.count) ? "#FFFFFF" : "#6B7280" }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 4; browserRoot.playEpisodeOffset(1); } }
                        }

                        // 5: Aspect Ratio Toggle Icon
                        Rectangle {
                            width: vpx(58); height: vpx(50); radius: vpx(10)
                            color: browserRoot.fsControlIdx === 5 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 5 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 5 ? "#FFFFFF" : "#3B3F4A"
                            Rectangle {
                                anchors.centerIn: parent
                                width: browserRoot.aspectMode === 2 ? vpx(18) : (browserRoot.aspectMode === 1 ? vpx(26) : (browserRoot.aspectMode === 3 ? vpx(28) : vpx(22)))
                                height: browserRoot.aspectMode === 2 ? vpx(18) : (browserRoot.aspectMode === 1 ? vpx(15) : (browserRoot.aspectMode === 3 ? vpx(20) : vpx(16)))
                                radius: vpx(3)
                                color: browserRoot.aspectMode === 3 ? "#55FFFFFF" : "transparent"
                                border.width: vpx(2)
                                border.color: "#FFFFFF"
                                Rectangle {
                                    visible: browserRoot.aspectMode === 0
                                    anchors.centerIn: parent
                                    width: vpx(8); height: vpx(6); radius: vpx(1)
                                    color: "#FFFFFF"
                                }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 5; browserRoot.cycleAspectMode(); } }
                        }
                    }
                }
            }
        }
    }
}
