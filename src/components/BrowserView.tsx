import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import Hls from 'hls.js';
import {
  Check,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Clock,
  Download,
  FastForward,
  Film,
  Flame,
  Keyboard,
  Layers,
  Maximize,
  Minimize,
  Pause,
  Play,
  RectangleHorizontal,
  Rewind,
  Search,
  SkipBack,
  SkipForward,
  Sparkles,
  Square,
  Star,
  Trash2,
  Tv,
  Volume2,
  VolumeX,
} from 'lucide-react';
import type { AdaptivePalette, LaMovieMediaItem } from '../types/skyline';
import type { Switch2LayoutMetrics } from '../utils/rp5Layout';
import { ESHOP_ALPHABET_LETTERS, stepAlphabetLetter } from '../utils/eshopHelpers';
import { filterAndRankMediaByQuery, cleanMediaGenres, splitMediaTitleLines } from '../utils/cinejoyParser';
import { filterAndPaginateLaMovieCatalog, formatCleanMediaTitle, LAMOVIE_FALLBACK_ITEMS } from '../utils/lamovieParser';
import { cache } from '../utils/cache';
import { BottomControllerGlyph } from './BottomControllerGlyph';
import { SwitchPdfIcon } from './SwitchPdfIcons';
import { SwitchKeyboardModal } from './SwitchKeyboardModal';
import { HlsVideoPlayer } from './HlsVideoPlayer';

interface BrowserViewProps {
  initialUrl?: string;
  palette: AdaptivePalette;
  metrics: Switch2LayoutMetrics;
  downloadsLocation?: string;
  onClose: () => void;
}

type NetflixTab =
  | 'forMe'
  | 'all'
  | 'favorites'
  | 'downloads'
  | 'movies'
  | 'series'
  | 'estrenos'
  | 'tendencias'
  | 'categories'
  | 'search';
type DetailFocusZone =
  | 'preview'
  | 'fullscreen'
  | 'favorite'
  | 'download'
  | 'back'
  | 'seemore'
  | 'servers'
  | 'season'
  | 'episode';
type AspectMode = 'fit' | '16:9' | '1:1' | 'fill';

const FAVORITES_STORAGE_KEY = 'skyline2_netflix_favorites_v2';
const HISTORY_STORAGE_KEY = 'skyline2_netflix_continue_v1';
const PROGRESS_STORAGE_KEY = 'skyline2_netflix_progress_v1';
const DOWNLOADS_STORAGE_KEY = 'skyline2_netflix_downloads_v1';
const ASPECT_STORAGE_KEY = 'skyline2_netflix_aspect_v1';
const NAV_STORAGE_KEY = 'skyline2_netflix_nav_state_v1';

interface MediaPlaybackProgress {
  timeSec: number;
  durationSec?: number;
  season?: number;
  episodeId?: number;
  episodeLabel?: string;
  updatedAt: number;
}

function loadPlaybackProgressMap(): Record<string, MediaPlaybackProgress> {
  try {
    const raw = localStorage.getItem(PROGRESS_STORAGE_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== 'object') return {};
    return parsed as Record<string, MediaPlaybackProgress>;
  } catch {
    return {};
  }
}

interface SavedNetflixNavState {
  activeTab: NetflixTab;
  activeGenre: string;
  activeLetter: string;
  committedQuery: string;
  page: number;
  focusedIdx: number;
  carouselPairIdx: number;
  gridCols: 4 | 3 | 2;
  focusZone: 'search' | 'tabs' | 'genres' | 'grid' | 'alphabet';
}

function loadSavedNetflixNav(): SavedNetflixNavState | null {
  try {
    const raw = sessionStorage.getItem(NAV_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<SavedNetflixNavState> & { activeTab?: string };
    if (!parsed || typeof parsed !== 'object') return null;
    const rawTab: string | undefined = parsed.activeTab;
    const safeTab: NetflixTab =
      rawTab && rawTab !== 'continue'
        ? (rawTab as NetflixTab)
        : 'forMe';
    return {
      activeTab: safeTab,
      activeGenre: typeof parsed.activeGenre === 'string' ? parsed.activeGenre : 'all',
      activeLetter: typeof parsed.activeLetter === 'string' ? parsed.activeLetter : 'All',
      committedQuery: typeof parsed.committedQuery === 'string' ? parsed.committedQuery : '',
      page: Math.max(1, Number(parsed.page || 1) || 1),
      focusedIdx: Math.max(0, Number(parsed.focusedIdx || 0) || 0),
      carouselPairIdx: Math.max(0, Number(parsed.carouselPairIdx || 0) || 0),
      gridCols: parsed.gridCols === 3 || parsed.gridCols === 2 ? parsed.gridCols : 4,
      focusZone:
        parsed.focusZone === 'search' || parsed.focusZone === 'tabs' || parsed.focusZone === 'genres' || parsed.focusZone === 'alphabet'
          ? parsed.focusZone
          : 'grid',
    };
  } catch {
    return null;
  }
}

interface DownloadedMediaItem extends LaMovieMediaItem {
  downloadedAt: string;
  savedPath: string;
  sizeLabel: string;
  streamUrl?: string;
}

const GENRE_FILTERS = [
  { id: 'all', label: 'Todo' },
  { id: 'acción', label: 'Acción' },
  { id: 'aventura', label: 'Aventura' },
  { id: 'animación', label: 'Animación' },
  { id: 'comedia', label: 'Comedia' },
  { id: 'drama', label: 'Drama' },
  { id: 'terror', label: 'Terror' },
  { id: 'ciencia ficción', label: 'Sci-Fi' },
  { id: 'fantasía', label: 'Fantasía' },
  { id: 'romance', label: 'Romance' },
  { id: 'suspenso', label: 'Suspense' },
  { id: 'crimen', label: 'Crimen' },
  { id: 'documental', label: 'Documental' },
];

const NETFLIX_TABS: { id: NetflixTab; label: string; iconOnly?: boolean }[] = [
  { id: 'forMe', label: 'For Me', iconOnly: true },
  { id: 'all', label: 'All', iconOnly: true },
  { id: 'movies', label: 'Movies' },
  { id: 'series', label: 'Series' },
  { id: 'estrenos', label: 'Estrenos' },
  { id: 'tendencias', label: 'Tendencias' },
  { id: 'categories', label: 'Categorías' },
  { id: 'favorites', label: 'Favorites' },
  { id: 'downloads', label: 'Downloads' },
];

interface EpisodeItem {
  _id: number;
  title: string;
  overview?: string;
}

interface EmbedSource {
  url: string;
  server?: string;
  quality?: string;
  language?: string;
}

function formatPlayerTime(secs: number): string {
  if (!Number.isFinite(secs) || secs < 0) return '0:00';
  const h = Math.floor(secs / 3600);
  const m = Math.floor((secs % 3600) / 60);
  const s = Math.floor(secs % 60);
  if (h > 0) return `${h}:${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
  return `${m}:${s.toString().padStart(2, '0')}`;
}

function loadSavedMediaList(key: string): LaMovieMediaItem[] {
  try {
    const raw = localStorage.getItem(key);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter((x) => x && typeof x.id === 'string' && typeof x.title === 'string');
  } catch {
    return [];
  }
}

function loadDownloadsList(): DownloadedMediaItem[] {
  try {
    const raw = localStorage.getItem(DOWNLOADS_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter((x) => x && typeof x.id === 'string' && typeof x.title === 'string');
  } catch {
    return [];
  }
}

export function BrowserView({
  palette,
  metrics,
  downloadsLocation = '/storage/emulated/0/Download/ParadiseTV',
  onClose,
}: BrowserViewProps) {
  const initialNav = useMemo(() => loadSavedNetflixNav(), []);
  const [activeTab, setActiveTab] = useState<NetflixTab>(() => initialNav?.activeTab ?? 'forMe');
  const [activeGenre, setActiveGenre] = useState<string>(() => initialNav?.activeGenre ?? 'all');
  const [activeLetter, setActiveLetter] = useState<string>(() => initialNav?.activeLetter ?? 'All');
  const [searchDraft, setSearchDraft] = useState<string>(() => initialNav?.committedQuery ?? '');
  const [committedQuery, setCommittedQuery] = useState<string>(() => initialNav?.committedQuery ?? '');
  const [searchKeyboardOpen, setSearchKeyboardOpen] = useState<boolean>(false);
  const [items, setItems] = useState<LaMovieMediaItem[]>(LAMOVIE_FALLBACK_ITEMS);
  const [loading, setLoading] = useState<boolean>(true);
  const [page, setPage] = useState<number>(() => initialNav?.page ?? 1);
  const [totalPages, setTotalPages] = useState<number>(1);
  const [totalCount, setTotalCount] = useState<number>(LAMOVIE_FALLBACK_ITEMS.length);
  const [hasMore, setHasMore] = useState<boolean>(true);
  const [focusZone, setFocusZone] = useState<'search' | 'tabs' | 'genres' | 'grid' | 'alphabet'>(() => initialNav?.focusZone ?? 'grid');
  const [focusedIdx, setFocusedIdx] = useState<number>(() => initialNav?.focusedIdx ?? 0);
  const [gridCols, setGridCols] = useState<4 | 3 | 2>(() => initialNav?.gridCols ?? 4);
  const pageSize = gridCols === 4 ? 16 : gridCols === 3 ? 9 : 2;
  const [carouselPairIdx, setCarouselPairIdx] = useState<number>(() => initialNav?.carouselPairIdx ?? 0);

  const [favorites, setFavorites] = useState<LaMovieMediaItem[]>(() =>
    loadSavedMediaList(FAVORITES_STORAGE_KEY)
  );
  const [recentHistory, setRecentHistory] = useState<LaMovieMediaItem[]>(() =>
    loadSavedMediaList(HISTORY_STORAGE_KEY)
  );
  const [progressMap, setProgressMap] = useState<Record<string, MediaPlaybackProgress>>(() =>
    loadPlaybackProgressMap()
  );
  const [downloads, setDownloads] = useState<DownloadedMediaItem[]>(() => loadDownloadsList());
  const [selectedItem, setSelectedItem] = useState<LaMovieMediaItem | null>(null);
  const [previewStream, setPreviewStream] = useState<{
    url: string;
    kind: 'hls' | 'mp4' | 'youtube';
    youtubeId?: string;
  } | null>(null);
  const [previewVideoReady, setPreviewVideoReady] = useState<boolean>(false);
  const [previewMuted, setPreviewMuted] = useState<boolean>(false);
  const [previewPlaying, setPreviewPlaying] = useState<boolean>(true);
  const [descExpanded, setDescExpanded] = useState<boolean>(false);
  const [seriesSelectionConfirmed, setSeriesSelectionConfirmed] = useState<boolean>(true);
  const [resumePromptState, setResumePromptState] = useState<{
    item: LaMovieMediaItem;
    timeSec: number;
    season?: number;
    episodeId?: number;
    episodeLabel?: string;
    choice: 'yes' | 'no';
  } | null>(null);
  const [playEmbedUrl, setPlayEmbedUrl] = useState<string>('');
  const [seasons, setSeasons] = useState<number[]>([1]);
  const [currentSeason, setCurrentSeason] = useState<number>(1);
  const [episodes, setEpisodes] = useState<EpisodeItem[]>([]);
  const [activeEpisodeId, setActiveEpisodeId] = useState<number | null>(null);
  const [embeds, setEmbeds] = useState<EmbedSource[]>([]);
  const [selectedEmbedIdx, setSelectedEmbedIdx] = useState<number>(0);
  const [detailLoading, setDetailLoading] = useState<boolean>(false);
  const [detailFocusZone, setDetailFocusZone] = useState<DetailFocusZone>('fullscreen');
  const [fullscreenPlayerOpen, setFullscreenPlayerOpen] = useState<boolean>(false);
  const [fsPlaying, setFsPlaying] = useState<boolean>(true);
  const [fsCurrentTime, setFsCurrentTime] = useState<number>(0);
  const [fsDuration, setFsDuration] = useState<number>(0);
  const [fsAspectMode, setFsAspectMode] = useState<AspectMode>(() => {
    try {
      const saved = localStorage.getItem(ASPECT_STORAGE_KEY);
      if (saved === 'fit' || saved === '16:9' || saved === '1:1' || saved === 'fill') return saved;
    } catch {
      // ignore storage errors
    }
    return 'fit';
  });
  const [fsControlsVisible, setFsControlsVisible] = useState<boolean>(false);
  const [fsFocusedControl, setFsFocusedControl] = useState<'prevEp' | 'rw' | 'playPause' | 'ff' | 'nextEp' | 'aspect'>('playPause');
  const [fsVideoReady, setFsVideoReady] = useState<boolean>(false);
  const [fsBackdropStage, setFsBackdropStage] = useState<'clear' | 'frosted' | 'playing'>('clear');
  const [fsTitleOverlayVisible, setFsTitleOverlayVisible] = useState<boolean>(false);
  const [fsLogoOverlayVisible, setFsLogoOverlayVisible] = useState<boolean>(false);
  const [fsOverlayFrostedIn, setFsOverlayFrostedIn] = useState<boolean>(false);
  const [frostedTransition, setFrostedTransition] = useState<boolean>(false);
  const [resolvedStream, setResolvedStream] = useState<{
    loading: boolean;
    kind: 'hls' | 'mp4' | 'iframe';
    url: string;
    fallbackEmbedUrl: string;
  } | null>(null);
  const [seasonMenuOpen, setSeasonMenuOpen] = useState<boolean>(false);
  const [seasonOptionIdx, setSeasonOptionIdx] = useState<number>(0);
  const [episodeMenuOpen, setEpisodeMenuOpen] = useState<boolean>(false);
  const [episodeOptionIdx, setEpisodeOptionIdx] = useState<number>(0);
  const [scrubDirection, setScrubDirection] = useState<-1 | 0 | 1>(0);

  const searchInputRef = useRef<HTMLInputElement>(null);
  const hlsVideoRef = useRef<HTMLVideoElement | null>(null);
  const previewYtIframeRef = useRef<HTMLIFrameElement | null>(null);
  const fsIframeRef = useRef<HTMLIFrameElement | null>(null);
  const fsOsdTimerRef = useRef<number | null>(null);
  const fsTitleTimerRef = useRef<number | null>(null);
  const fsLogoTimerRef = useRef<number | null>(null);
  const frostedTimerRef = useRef<number | null>(null);
  const scrubTimerRef = useRef<number | null>(null);
  const previewVolumeTimerRef = useRef<number | null>(null);
  const lastProgressSaveMsRef = useRef<number>(0);
  const pendingSeekTimeRef = useRef<number | null>(null);
  const reqIdRef = useRef(0);
  const detailReqIdRef = useRef(0);
  const pendingFocusIdxRef = useRef<number | null>(null);
  const navMemoryRef = useRef<
    Record<string, { page: number; letter: string; focusedIdx: number; carouselPairIdx: number }>
  >({});

  const switchSectionWithMemory = useCallback(
    (nextTab: NetflixTab, nextGenre = activeGenre, nextFocus: 'tabs' | 'genres' | 'grid' = 'grid') => {
      const curKey = `${activeTab}::${activeTab === 'categories' ? activeGenre : ''}`;
      navMemoryRef.current[curKey] = {
        page,
        letter: activeLetter,
        focusedIdx,
        carouselPairIdx,
      };
      const targetKey = `${nextTab}::${nextTab === 'categories' ? nextGenre : ''}`;
      const restored = navMemoryRef.current[targetKey];
      setActiveTab(nextTab);
      if (nextTab === 'categories') setActiveGenre(nextGenre);
      if (restored) {
        setPage(restored.page);
        setActiveLetter(restored.letter);
        pendingFocusIdxRef.current = restored.focusedIdx;
        setFocusedIdx(restored.focusedIdx);
        setCarouselPairIdx(restored.carouselPairIdx);
      } else {
        setPage(1);
        setActiveLetter('All');
        pendingFocusIdxRef.current = 0;
        setFocusedIdx(0);
        setCarouselPairIdx(0);
      }
      setSelectedItem(null);
      setFullscreenPlayerOpen(false);
      setFocusZone(nextFocus);
    },
    [activeGenre, activeLetter, activeTab, carouselPairIdx, focusedIdx, page]
  );

  useEffect(() => {
    try {
      sessionStorage.setItem(
        NAV_STORAGE_KEY,
        JSON.stringify({
          activeTab,
          activeGenre,
          activeLetter,
          committedQuery,
          page,
          focusedIdx,
          carouselPairIdx,
          gridCols,
          focusZone,
        } satisfies SavedNetflixNavState)
      );
    } catch {
      // ignore storage errors
    }
  }, [activeGenre, activeLetter, activeTab, carouselPairIdx, committedQuery, focusZone, focusedIdx, gridCols, page]);

  useEffect(() => {
    try {
      localStorage.setItem(ASPECT_STORAGE_KEY, fsAspectMode);
    } catch {
      // ignore storage errors
    }
  }, [fsAspectMode]);

  useEffect(() => {
    return () => {
      if (fsOsdTimerRef.current) window.clearTimeout(fsOsdTimerRef.current);
      if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
      if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
      if (frostedTimerRef.current) window.clearTimeout(frostedTimerRef.current);
      if (previewVolumeTimerRef.current) window.clearInterval(previewVolumeTimerRef.current);
    };
  }, []);

  const showFsOverlayImmediate = useCallback(() => {
    setFsTitleOverlayVisible(true);
    setFsLogoOverlayVisible(true);
    setFsOverlayFrostedIn(false);
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        setFsOverlayFrostedIn(true);
      });
    });
    if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
    if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
  }, []);

  const triggerFsTitleOverlay = useCallback(() => {
    setFsTitleOverlayVisible(true);
    setFsLogoOverlayVisible(true);
    setFsOverlayFrostedIn(true);
    if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
    if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
    fsTitleTimerRef.current = window.setTimeout(() => {
      setFsTitleOverlayVisible(false);
    }, 5500);
    // Logo stays visible alongside & fades cleanly shortly after
    fsLogoTimerRef.current = window.setTimeout(() => {
      setFsLogoOverlayVisible(false);
    }, 9500);
  }, []);

  // Re-reveal title/series/year + ParadiseTV logo every 15 minutes during playback so it feels live
  useEffect(() => {
    if (!fullscreenPlayerOpen || !fsPlaying) return;
    const liveInterval = window.setInterval(() => {
      triggerFsTitleOverlay();
    }, 15 * 60 * 1000);
    return () => window.clearInterval(liveInterval);
  }, [fullscreenPlayerOpen, fsPlaying, triggerFsTitleOverlay]);

  const beginClearToFrostedBackdrop = useCallback(() => {
    setFsVideoReady(false);
    setFsBackdropStage('clear');
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        setFsBackdropStage((cur) => (cur === 'playing' ? 'playing' : 'frosted'));
      });
    });
  }, []);

  const triggerFrostedTransition = useCallback((durationMs = 700) => {
    setFrostedTransition(true);
    if (frostedTimerRef.current) window.clearTimeout(frostedTimerRef.current);
    frostedTimerRef.current = window.setTimeout(() => {
      setFrostedTransition(false);
    }, durationMs);
  }, []);

  const cycleGridZoom = useCallback(() => {
    setGridCols((prev) => (prev === 4 ? 3 : prev === 3 ? 2 : 4));
    setCarouselPairIdx(0);
    setPage(1);
    setFocusedIdx(0);
  }, []);

  const cycleAspectMode = useCallback(() => {
    setFsAspectMode((prev) =>
      prev === 'fit' ? '16:9' : prev === '16:9' ? '1:1' : prev === '1:1' ? 'fill' : 'fit'
    );
  }, []);

  const bumpFsOsd = useCallback(() => {
    setFsControlsVisible(true);
    if (fsOsdTimerRef.current) window.clearTimeout(fsOsdTimerRef.current);
    fsOsdTimerRef.current = window.setTimeout(() => {
      setFsControlsVisible(false);
    }, 3000);
  }, []);

  const fetchCatalog = useCallback(
    async (tab: NetflixTab, genre: string, letter: string, q: string, pageNum: number, curPageSize: number) => {
      const reqId = ++reqIdRef.current;
      if (tab === 'favorites') {
        const pagedFavs = filterAndPaginateLaMovieCatalog(favorites, {
          letter,
          q,
          page: pageNum,
          pageSize: curPageSize,
        });
        setItems(pagedFavs.items);
        setTotalPages(pagedFavs.totalPages);
        setTotalCount(pagedFavs.totalCount);
        setHasMore(pagedFavs.page < pagedFavs.totalPages);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, pagedFavs.items.length - 1)));
        return;
      }

      if (tab === 'downloads') {
        const pagedDl = filterAndPaginateLaMovieCatalog(downloads, {
          letter,
          q,
          page: pageNum,
          pageSize: curPageSize,
        });
        setItems(pagedDl.items);
        setTotalPages(pagedDl.totalPages);
        setTotalCount(pagedDl.totalCount);
        setHasMore(pagedDl.page < pagedDl.totalPages);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, pagedDl.items.length - 1)));
        return;
      }

      const catCacheKey = `netflix_cat_${tab}_${genre}_${letter}_${q.toLowerCase()}_p${pageNum}_ps${curPageSize}`;
      const cachedPage = cache.get<{
        items: LaMovieMediaItem[];
        totalPages: number;
        totalCount: number;
        hasMore: boolean;
      }>(catCacheKey);
      if (cachedPage && cachedPage.items.length > 0) {
        setItems(cachedPage.items);
        setTotalPages(cachedPage.totalPages);
        setTotalCount(cachedPage.totalCount);
        setHasMore(cachedPage.hasMore);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, cachedPage.items.length - 1)));
        return;
      }

      setLoading(true);
      try {
        if (tab === 'search' && q.trim()) {
          const lmRes = await fetch(
            `/api/lamovie/catalog?section=search&q=${encodeURIComponent(q.trim())}&limit=${curPageSize}&page=${pageNum}`
          )
            .then((r) => r.json())
            .catch(() => ({ items: [] }));
          if (reqId !== reqIdRef.current) return;
          const lmItems = Array.isArray(lmRes.items) ? (lmRes.items as LaMovieMediaItem[]) : [];
          const ranked = filterAndRankMediaByQuery(lmItems, q.trim());
          setItems(ranked.length > 0 ? ranked : lmItems);
          setTotalPages(Math.max(1, Number(lmRes.totalPages || 1)));
          setTotalCount(Number(lmRes.totalCount ?? lmItems.length));
          setHasMore(Boolean(lmRes.hasMore));
        } else {
          // Combined LaMovie + Fanpelis + CineJoy catalog
          const lmSection = tab === 'categories' || tab === 'forMe' || tab === 'all' ? 'all' : tab;
          const spLm = new URLSearchParams();
          spLm.set('section', lmSection);
          spLm.set('page', String(pageNum));
          spLm.set('limit', String(curPageSize));
          spLm.set('letter', letter);
          if (genre && genre !== 'all') spLm.set('genre', genre);

          const lmJson = await fetch(`/api/lamovie/catalog?${spLm.toString()}`)
            .then((r) => r.json())
            .catch(() => ({ items: [], totalPages: 1, totalCount: 0, hasMore: false }));
          if (reqId !== reqIdRef.current) return;

          let nextItems = Array.isArray(lmJson.items) ? (lmJson.items as LaMovieMediaItem[]) : [];
          if (tab === 'forMe' && (favorites.length > 0 || recentHistory.length > 0) && nextItems.length > 1) {
            const prefWeights = new Map<string, number>();
            for (const sItem of [...favorites, ...recentHistory]) {
              for (const g of sItem.genres || []) {
                const gk = String(g || '').trim().toLowerCase();
                if (gk.length >= 3 && gk !== 'películas' && gk !== 'series') {
                  prefWeights.set(gk, (prefWeights.get(gk) || 0) + 1);
                }
              }
            }
            if (prefWeights.size > 0) {
              nextItems = [...nextItems]
                .map((it, idx) => {
                  let score = 0;
                  for (const g of it.genres || []) {
                    const gk = String(g || '').trim().toLowerCase();
                    if (prefWeights.has(gk)) score += prefWeights.get(gk) || 0;
                  }
                  return { it, score, idx };
                })
                .sort((a, b) => (b.score !== a.score ? b.score - a.score : a.idx - b.idx))
                .map((x) => x.it);
            }
          }
          const tp = Math.max(1, Number(lmJson.totalPages || 1));
          const tc = Number(lmJson.totalCount ?? nextItems.length);
          const hm = Boolean(lmJson.hasMore);

          if (nextItems.length > 0 && tab !== 'forMe') {
            cache.set(catCacheKey, { items: nextItems, totalPages: tp, totalCount: tc || nextItems.length, hasMore: hm }, 10 * 60 * 1000);
          }
          setItems(nextItems);
          setTotalPages(tp);
          setTotalCount(tc || nextItems.length);
          setHasMore(hm);
        }
      } catch {
        if (reqId === reqIdRef.current) {
          const fb = filterAndPaginateLaMovieCatalog(LAMOVIE_FALLBACK_ITEMS, {
            letter,
            genre,
            page: pageNum,
            pageSize: curPageSize,
          });
          setItems(fb.items);
          setTotalPages(fb.totalPages);
          setTotalCount(fb.totalCount);
          setHasMore(false);
        }
      } finally {
        if (reqId === reqIdRef.current) {
          setLoading(false);
          setItems((curItems) => {
            const desired = pendingFocusIdxRef.current;
            pendingFocusIdxRef.current = null;
            if (desired !== null && curItems.length > 0) {
              setFocusedIdx(Math.min(curItems.length - 1, Math.max(0, desired)));
            } else {
              setFocusedIdx((curIdx) => Math.min(curIdx, Math.max(0, curItems.length - 1)));
            }
            setCarouselPairIdx((curPair) =>
              curItems.length > 0 ? Math.min(curPair, Math.max(0, curItems.length - 1)) : 0
            );
            return curItems;
          });
        }
      }
    },
    [downloads, favorites, recentHistory]
  );

  useEffect(() => {
    fetchCatalog(activeTab, activeGenre, activeLetter, committedQuery, page, pageSize);
  }, [activeTab, activeGenre, activeLetter, committedQuery, page, pageSize, fetchCatalog]);

  const persistFavorites = useCallback((next: LaMovieMediaItem[]) => {
    setFavorites(next);
    try {
      localStorage.setItem(FAVORITES_STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Ignore quota issues
    }
  }, []);

  const persistDownloads = useCallback((next: DownloadedMediaItem[]) => {
    setDownloads(next);
    try {
      localStorage.setItem(DOWNLOADS_STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Ignore quota issues
    }
  }, []);

  const isDownloadedItem = useCallback(
    (item: LaMovieMediaItem) => downloads.some((d) => d.id === item.id),
    [downloads]
  );

  const toggleDownloadItem = useCallback(
    (item: LaMovieMediaItem) => {
      const exists = downloads.some((d) => d.id === item.id);
      if (exists) {
        persistDownloads(downloads.filter((d) => d.id !== item.id));
        return;
      }
      const cleanFolder = downloadsLocation.replace(/\/+$/, '');
      const cleanName = (item.slug || item.title.toLowerCase().replace(/[^a-z0-9]+/g, '-')).slice(0, 48);
      const entry: DownloadedMediaItem = {
        ...item,
        downloadedAt: new Date().toISOString(),
        savedPath: `${cleanFolder}/${cleanName}.mp4`,
        sizeLabel: item.mediaType === 'tvshows' ? '2.4 GB' : '1.6 GB',
        streamUrl: previewStream?.url || resolvedStream?.url || undefined,
      };
      persistDownloads([entry, ...downloads]);
    },
    [downloads, downloadsLocation, persistDownloads, previewStream?.url, resolvedStream?.url]
  );

  const recordRecentHistory = useCallback((item: LaMovieMediaItem) => {
    setRecentHistory((prev) => {
      const next = [item, ...prev.filter((x) => x.id !== item.id)].slice(0, 24);
      try {
        localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // Ignore quota issues
      }
      return next;
    });
  }, []);

  const savePlaybackProgress = useCallback(
    (itemId: string, timeSec: number, durationSec?: number) => {
      if (!itemId || !Number.isFinite(timeSec) || timeSec < 3) return;
      const cleanSec = Math.floor(timeSec);
      setProgressMap((prev) => {
        const ep = episodes.find((e) => e._id === activeEpisodeId);
        const epIdx = episodes.findIndex((e) => e._id === activeEpisodeId);
        const next: Record<string, MediaPlaybackProgress> = {
          ...prev,
          [itemId]: {
            timeSec: cleanSec,
            durationSec: durationSec && Number.isFinite(durationSec) ? Math.floor(durationSec) : prev[itemId]?.durationSec,
            season: selectedItem?.mediaType === 'tvshows' ? currentSeason : undefined,
            episodeId: selectedItem?.mediaType === 'tvshows' && activeEpisodeId ? activeEpisodeId : undefined,
            episodeLabel: ep ? `S${currentSeason} · E${Math.max(1, epIdx + 1)}` : undefined,
            updatedAt: Date.now(),
          },
        };
        try {
          localStorage.setItem(PROGRESS_STORAGE_KEY, JSON.stringify(next));
        } catch {
          // ignore quota errors
        }
        return next;
      });
    },
    [activeEpisodeId, currentSeason, episodes, selectedItem?.mediaType]
  );

  const isFavoriteItem = useCallback(
    (item: LaMovieMediaItem) => favorites.some((f) => f.id === item.id),
    [favorites]
  );

  const toggleFavorite = useCallback(
    (item: LaMovieMediaItem) => {
      const exists = favorites.some((f) => f.id === item.id);
      const next = exists ? favorites.filter((f) => f.id !== item.id) : [item, ...favorites];
      persistFavorites(next);
    },
    [favorites, persistFavorites]
  );

  const enterFullscreen = useCallback(() => {
    setPreviewPlaying(false);
    setFsPlaying(true);
    setFsControlsVisible(false);
    beginClearToFrostedBackdrop();
    showFsOverlayImmediate();
    if (selectedItem) recordRecentHistory(selectedItem);
    setFullscreenPlayerOpen(true);
  }, [beginClearToFrostedBackdrop, recordRecentHistory, selectedItem, showFsOverlayImmediate]);

  const togglePreviewPlayback = useCallback(() => {
    setPreviewPlaying((p) => !p);
  }, []);

  const startYoutubeFadeIn = useCallback((win: Window | null | undefined, mutedFlag: boolean) => {
    if (!win) return;
    if (previewVolumeTimerRef.current) {
      window.clearInterval(previewVolumeTimerRef.current);
      previewVolumeTimerRef.current = null;
    }
    if (mutedFlag) {
      win.postMessage(JSON.stringify({ event: 'command', func: 'mute', args: [] }), '*');
      return;
    }
    win.postMessage(JSON.stringify({ event: 'command', func: 'setVolume', args: [0] }), '*');
    win.postMessage(JSON.stringify({ event: 'command', func: 'unMute', args: [] }), '*');
    let vol = 0;
    previewVolumeTimerRef.current = window.setInterval(() => {
      vol = Math.min(55, vol + 5);
      win.postMessage(JSON.stringify({ event: 'command', func: 'setVolume', args: [vol] }), '*');
      if (vol >= 55 && previewVolumeTimerRef.current) {
        window.clearInterval(previewVolumeTimerRef.current);
        previewVolumeTimerRef.current = null;
      }
    }, 85);
  }, []);

  useEffect(() => {
    if (previewStream?.kind !== 'youtube' || !previewYtIframeRef.current?.contentWindow) return;
    const win = previewYtIframeRef.current.contentWindow;
    win.postMessage(
      JSON.stringify({ event: 'command', func: previewPlaying ? 'playVideo' : 'pauseVideo', args: [] }),
      '*'
    );
    if (previewPlaying) {
      startYoutubeFadeIn(win, previewMuted);
    } else if (previewVolumeTimerRef.current) {
      window.clearInterval(previewVolumeTimerRef.current);
      previewVolumeTimerRef.current = null;
    }
  }, [previewMuted, previewPlaying, previewStream, startYoutubeFadeIn]);

  useEffect(() => {
    if (!previewStream || !previewPlaying || fullscreenPlayerOpen) {
      setPreviewVideoReady(false);
    }
  }, [previewStream, previewPlaying, fullscreenPlayerOpen]);

  useEffect(() => {
    if (previewStream?.kind !== 'youtube' || !previewPlaying || fullscreenPlayerOpen) return;
    const onMessage = (ev: MessageEvent) => {
      if (typeof ev.data !== 'string' || !ev.data.includes('infoDelivery')) return;
      try {
        const payload = JSON.parse(ev.data) as {
          event?: string;
          info?: { playerState?: number };
        };
        if (
          payload.event === 'infoDelivery' &&
          (payload.info?.playerState === 1 || payload.info?.playerState === 3)
        ) {
          setPreviewVideoReady(true);
        }
      } catch {
        // ignore non-json postMessage events
      }
    };
    window.addEventListener('message', onMessage);
    const fallbackTimer = window.setTimeout(() => {
      setPreviewVideoReady(true);
    }, 1100);
    return () => {
      window.removeEventListener('message', onMessage);
      window.clearTimeout(fallbackTimer);
    };
  }, [previewStream?.kind, previewStream?.youtubeId, previewPlaying, fullscreenPlayerOpen]);

  const openPreview = useCallback(async (item: LaMovieMediaItem, opts?: { keepFullscreen?: boolean }) => {
    const reqId = ++detailReqIdRef.current;
    triggerFrostedTransition(520);
    setSelectedItem(item);
    if (!opts?.keepFullscreen) {
      setFullscreenPlayerOpen(false);
    }
    setResolvedStream(null);
    setPreviewStream(null);
    setPreviewVideoReady(false);
    setPreviewMuted(false);
    setPreviewPlaying(!opts?.keepFullscreen);
    setDescExpanded(false);
    setResumePromptState(null);
    pendingSeekTimeRef.current = null;
    setSeriesSelectionConfirmed(item.mediaType !== 'tvshows');
    setDetailFocusZone('fullscreen');
    setSeasonMenuOpen(false);
    setEpisodeMenuOpen(false);
    setSeasons([1]);
    setCurrentSeason(1);
    setEpisodes([]);
    setActiveEpisodeId(null);
    setEmbeds([]);
    setSelectedEmbedIdx(0);

    setPlayEmbedUrl('');
    setDetailLoading(true);

    type VidResolvePayload = {
      ok?: boolean;
      kind?: 'hls' | 'mp4' | 'youtube';
      proxyUrl?: string;
      streamUrl?: string;
      youtubeId?: string;
      videoId?: string;
    };
    const cleanTitleMeta = formatCleanMediaTitle(item.title, item.year);
    const cleanQueryBase = cleanTitleMeta.title || item.title;
    const trailerQuery = `${cleanQueryBase}${cleanTitleMeta.year ? ` ${cleanTitleMeta.year}` : ''} official trailer`;
    const trailerCacheKey = `netflix_prev_vid_v2_${cleanQueryBase.toLowerCase()}`;
    const cachedVid = cache.get<{ url: string; kind: 'hls' | 'mp4' | 'youtube'; youtubeId?: string }>(trailerCacheKey);

    let trailerAssigned = false;

    if (cachedVid) {
      trailerAssigned = true;
      setPreviewStream(cachedVid);
    } else {
      // Launch trailer resolution independently so preview starts muted within 1-3 seconds without waiting for detail scrape
      fetch(`/api/video/resolve?q=${encodeURIComponent(trailerQuery)}`)
        .then((r) => (r.ok ? r.json() : null))
        .then(async (vidData: VidResolvePayload | null) => {
          if (reqId !== detailReqIdRef.current) return;
          if (vidData?.ok && (vidData.proxyUrl || vidData.streamUrl)) {
            const st = {
              url: vidData.proxyUrl || vidData.streamUrl!,
              kind: (vidData.kind === 'mp4' ? 'mp4' : 'hls') as 'hls' | 'mp4',
            };
            trailerAssigned = true;
            cache.set(trailerCacheKey, st, 20 * 60 * 1000);
            setPreviewStream(st);
            return;
          }
          if (vidData?.youtubeId || vidData?.videoId) {
            const st = {
              url: '',
              kind: 'youtube' as const,
              youtubeId: vidData.youtubeId || vidData.videoId,
            };
            trailerAssigned = true;
            cache.set(trailerCacheKey, st, 20 * 60 * 1000);
            setPreviewStream(st);
            return;
          }
          try {
            const ytRes = await fetch(`/api/youtube/search?q=${encodeURIComponent(trailerQuery)}`);
            const ytData = ytRes.ok ? ((await ytRes.json()) as { videoId?: string }) : null;
            if (reqId === detailReqIdRef.current && ytData?.videoId) {
              const st = { url: '', kind: 'youtube' as const, youtubeId: ytData.videoId };
              trailerAssigned = true;
              cache.set(trailerCacheKey, st, 20 * 60 * 1000);
              setPreviewStream(st);
            }
          } catch {
            // keep movie cover fallback
          }
        })
        .catch(() => {});
    }

    const providerParam =
      item.sourceProvider === 'cinejoy'
        ? 'cinejoy'
        : item.sourceProvider === 'fanpelis'
          ? 'fanpelis'
          : 'lamovie';
    const altParams = item.altSource
      ? `&altProvider=${encodeURIComponent(item.altSource.provider)}&altId=${item.altSource.postId}&altSlug=${encodeURIComponent(item.altSource.slug)}`
      : '';
    const detailCacheKey = `netflix_detail_v2_${item.id}`;
    const cachedDetail = cache.get<{
      overview?: string;
      trailer?: string;
      embeds?: EmbedSource[];
      episodes?: EpisodeItem[];
      seasons?: number[];
      currentSeason?: number;
      embedUrl?: string;
    }>(detailCacheKey);

    const detailEndpoint = `/api/lamovie/detail?id=${encodeURIComponent(String(item.postId))}&slug=${encodeURIComponent(item.slug)}&type=${item.mediaType}&provider=${providerParam}&season=1${altParams}`;

    const detData = cachedDetail
      ? cachedDetail
      : await fetch(detailEndpoint)
          .then((r) => (r.ok ? r.json() : null))
          .catch(() => null);
    if (reqId !== detailReqIdRef.current) return;

    if (detData) {
      cache.set(detailCacheKey, detData, 10 * 60 * 1000);
    }

    setSelectedItem((cur) => {
      if (!cur || cur.id !== item.id) return cur;
      return {
        ...cur,
        overview: detData?.overview || cur.overview,
      };
    });

    if (Array.isArray(detData?.seasons) && detData.seasons.length > 0) {
      setSeasons(detData.seasons);
      setCurrentSeason(detData.currentSeason || detData.seasons[0] || 1);
    }

    if (detData?.episodes && detData.episodes.length > 0) {
      setEpisodes(detData.episodes);
      setActiveEpisodeId(detData.episodes[0]._id);
    }

    const firstEmbed = detData?.embeds?.[0]?.url || detData?.embedUrl || '';
    if (detData?.embeds && detData.embeds.length > 0) {
      setEmbeds(detData.embeds);
      setPlayEmbedUrl(detData.embeds[0].url);
    } else if (detData?.embedUrl) {
      setPlayEmbedUrl(detData.embedUrl);
    } else {
      setPlayEmbedUrl(item.pageUrl);
    }

    if (!trailerAssigned && firstEmbed && /^https?:\/\//i.test(firstEmbed)) {
      fetch(`/api/lamovie/stream?url=${encodeURIComponent(firstEmbed)}`)
        .then((r) => (r.ok ? r.json() : null))
        .then((st: { ok?: boolean; kind?: 'hls' | 'mp4'; proxyHlsUrl?: string; streamUrl?: string } | null) => {
          if (reqId !== detailReqIdRef.current) return;
          if (st?.ok && (st.proxyHlsUrl || st.streamUrl)) {
            setPreviewStream((cur) => cur || { url: st.proxyHlsUrl || st.streamUrl!, kind: st.kind || 'hls' });
          }
        })
        .catch(() => {});
    }

    setDetailLoading(false);
  }, [triggerFrostedTransition]);

  const changeSeason = useCallback(
    async (seasonNum: number, openEpisodeAfter = false): Promise<EpisodeItem[]> => {
      if (!selectedItem || selectedItem.mediaType !== 'tvshows') return [];
      setCurrentSeason(seasonNum);
      setDetailLoading(true);
      const providerParam =
        selectedItem.sourceProvider === 'cinejoy'
          ? 'cinejoy'
          : selectedItem.sourceProvider === 'fanpelis'
            ? 'fanpelis'
            : 'lamovie';
      const altParams = selectedItem.altSource
        ? `&altProvider=${encodeURIComponent(selectedItem.altSource.provider)}&altId=${selectedItem.altSource.postId}&altSlug=${encodeURIComponent(selectedItem.altSource.slug)}`
        : '';
      let loadedEpisodes: EpisodeItem[] = [];
      try {
        const res = await fetch(
          `/api/lamovie/detail?id=${encodeURIComponent(String(selectedItem.postId))}&slug=${encodeURIComponent(selectedItem.slug)}&type=tvshows&provider=${providerParam}&season=${seasonNum}&episodeId=0${altParams}`
        );
        if (res.ok) {
          const data = (await res.json()) as {
            episodes?: EpisodeItem[];
            seasons?: number[];
            currentSeason?: number;
            embeds?: EmbedSource[];
            embedUrl?: string;
          };
          if (Array.isArray(data.seasons) && data.seasons.length > 0) {
            setSeasons(data.seasons);
          }
          if (Array.isArray(data.episodes)) {
            loadedEpisodes = data.episodes;
            setEpisodes(data.episodes);
            if (data.episodes[0]) setActiveEpisodeId(data.episodes[0]._id);
          }
          if (data.embeds && data.embeds.length > 0) {
            setEmbeds(data.embeds);
            setSelectedEmbedIdx(0);
            setPlayEmbedUrl(data.embeds[0].url);
          } else if (data.embedUrl) {
            setPlayEmbedUrl(data.embedUrl);
          }
        }
      } catch {
        // Keep current season list
      } finally {
        setDetailLoading(false);
      }
      if (openEpisodeAfter) {
        if (loadedEpisodes.length > 0) {
          setEpisodeOptionIdx(0);
          setDetailFocusZone('episode');
          setEpisodeMenuOpen(true);
        } else {
          setSeriesSelectionConfirmed(true);
          setDetailFocusZone('fullscreen');
        }
      }
      return loadedEpisodes;
    },
    [selectedItem]
  );

  const loadEpisodePlayer = useCallback(
    async (epId: number, andLaunchFullscreen = false) => {
      if (andLaunchFullscreen) {
        beginClearToFrostedBackdrop();
        showFsOverlayImmediate();
        triggerFrostedTransition(850);
      } else {
        triggerFrostedTransition(750);
      }
      setActiveEpisodeId(epId);
      setSeriesSelectionConfirmed(true);
      setSeasonMenuOpen(false);
      setEpisodeMenuOpen(false);
      if (!andLaunchFullscreen) {
        setDetailFocusZone('fullscreen');
      }
      setDetailLoading(true);
      const providerParam =
        selectedItem?.sourceProvider === 'cinejoy'
          ? 'cinejoy'
          : selectedItem?.sourceProvider === 'fanpelis'
            ? 'fanpelis'
            : 'lamovie';
      try {
        const res = await fetch(`/api/lamovie/detail?id=${epId}&type=movies&provider=${providerParam}`);
        if (res.ok) {
          const data = (await res.json()) as { embeds?: EmbedSource[]; embedUrl?: string };
          if (data.embeds && data.embeds.length > 0) {
            setEmbeds(data.embeds);
            setSelectedEmbedIdx(0);
            setPlayEmbedUrl(data.embeds[0].url);
          } else if (data.embedUrl) {
            setPlayEmbedUrl(data.embedUrl);
          }
        }
        if (andLaunchFullscreen) {
          setPreviewPlaying(false);
          setFsPlaying(true);
          setFsControlsVisible(false);
          setFullscreenPlayerOpen(true);
        }
      } catch {
        // keep existing
      } finally {
        setDetailLoading(false);
      }
    },
    [beginClearToFrostedBackdrop, selectedItem, showFsOverlayImmediate, triggerFrostedTransition]
  );

  const handleWatchActivation = useCallback(() => {
    if (!selectedItem) return;
    const isSeriesWithPicker =
      selectedItem.mediaType === 'tvshows' && (seasons.length > 0 || episodes.length > 0);
    if (isSeriesWithPicker && !seriesSelectionConfirmed) {
      setDetailFocusZone('season');
      setSeasonOptionIdx(Math.max(0, seasons.indexOf(currentSeason)));
      setSeasonMenuOpen(true);
      setEpisodeMenuOpen(false);
      return;
    }
    const saved = progressMap[selectedItem.id];
    if (saved && saved.timeSec >= 3) {
      setResumePromptState({
        item: selectedItem,
        timeSec: saved.timeSec,
        season: saved.season,
        episodeId: saved.episodeId,
        episodeLabel: saved.episodeLabel,
        choice: 'yes',
      });
      return;
    }
    pendingSeekTimeRef.current = null;
    enterFullscreen();
  }, [currentSeason, enterFullscreen, episodes.length, progressMap, seasons, selectedItem, seriesSelectionConfirmed]);

  const confirmResumePrompt = useCallback(
    (choice: 'yes' | 'no') => {
      if (!resumePromptState) return;
      const target = resumePromptState;
      setResumePromptState(null);
      if (choice === 'yes') {
        pendingSeekTimeRef.current = target.timeSec;
        if (
          target.item.mediaType === 'tvshows' &&
          target.episodeId &&
          target.episodeId !== activeEpisodeId
        ) {
          void loadEpisodePlayer(target.episodeId, true);
          return;
        }
      } else {
        pendingSeekTimeRef.current = 0;
      }
      enterFullscreen();
    },
    [activeEpisodeId, enterFullscreen, loadEpisodePlayer, resumePromptState]
  );

  // Show title/logo immediately over frosted blur on start/episode switch, then start 5s/10s fadeout once video plays
  useEffect(() => {
    if (!fullscreenPlayerOpen) {
      setFsTitleOverlayVisible(false);
      setFsLogoOverlayVisible(false);
      if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
      if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
      return;
    }
    if (fsVideoReady) {
      triggerFsTitleOverlay();
    } else {
      showFsOverlayImmediate();
    }
  }, [fullscreenPlayerOpen, fsVideoReady, selectedItem?.id, activeEpisodeId, showFsOverlayImmediate, triggerFsTitleOverlay]);

  const stepEpisode = useCallback(
    (delta: -1 | 1) => {
      if (selectedItem && selectedItem.mediaType === 'tvshows' && episodes.length > 1) {
        const curIdx = episodes.findIndex((ep) => ep._id === activeEpisodeId);
        const safeIdx = curIdx >= 0 ? curIdx : 0;
        const nextIdx = safeIdx + delta;
        if (nextIdx >= 0 && nextIdx < episodes.length) {
          void loadEpisodePlayer(episodes[nextIdx]._id, fullscreenPlayerOpen);
          return true;
        }
      }
      if (fullscreenPlayerOpen && selectedItem && items.length > 1) {
        const curItemIdx = items.findIndex((x) => x.id === selectedItem.id);
        const safeIdx = curItemIdx >= 0 ? curItemIdx : 0;
        const nextItem = items[(safeIdx + delta + items.length) % items.length];
        if (nextItem) {
          beginClearToFrostedBackdrop();
          showFsOverlayImmediate();
          triggerFrostedTransition(850);
          setFsPlaying(true);
          void openPreview(nextItem, { keepFullscreen: true });
          return true;
        }
      }
      return false;
    },
    [
      activeEpisodeId,
      beginClearToFrostedBackdrop,
      episodes,
      fullscreenPlayerOpen,
      items,
      loadEpisodePlayer,
      openPreview,
      selectedItem,
      showFsOverlayImmediate,
      triggerFrostedTransition,
    ]
  );

  const toggleFsPlayPause = useCallback(() => {
    const v = hlsVideoRef.current;
    if (v && (resolvedStream?.kind === 'hls' || resolvedStream?.kind === 'mp4')) {
      if (v.paused) {
        v.play().catch(() => {});
        setFsPlaying(true);
      } else {
        v.pause();
        setFsPlaying(false);
      }
      return;
    }
    setFsPlaying((wasPlaying) => {
      const nextPlaying = !wasPlaying;
      if (fsIframeRef.current?.contentWindow) {
        fsIframeRef.current.contentWindow.postMessage(
          JSON.stringify({
            event: 'command',
            func: nextPlaying ? 'playVideo' : 'pauseVideo',
            args: [],
          }),
          '*'
        );
      }
      return nextPlaying;
    });
  }, [resolvedStream?.kind]);

  const stopCassetteScrub = useCallback(() => {
    setScrubDirection(0);
    if (scrubTimerRef.current) {
      window.clearInterval(scrubTimerRef.current);
      scrubTimerRef.current = null;
    }
  }, []);

  const startCassetteScrub = useCallback(
    (dir: -1 | 1) => {
      if (scrubTimerRef.current) window.clearInterval(scrubTimerRef.current);
      setScrubDirection(dir);
      bumpFsOsd();
      const stepSeek = () => {
        const v = hlsVideoRef.current;
        if (!v) return;
        const dur = Number.isFinite(v.duration) && v.duration > 0 ? v.duration : 99999;
        const nextT = Math.max(0, Math.min(dur, v.currentTime + dir * 2.5));
        v.currentTime = nextT;
        setFsCurrentTime(nextT);
      };
      stepSeek();
      scrubTimerRef.current = window.setInterval(stepSeek, 65);
    },
    [bumpFsOsd]
  );

  useEffect(() => {
    return () => {
      if (scrubTimerRef.current) window.clearInterval(scrubTimerRef.current);
    };
  }, []);

  const submitSearch = useCallback(
    (e?: React.FormEvent) => {
      if (e) e.preventDefault();
      const q = searchDraft.trim();
      if (!q) return;
      setCommittedQuery(q);
      setActiveLetter('All');
      setActiveGenre('all');
      setActiveTab('search');
      setSelectedItem(null);
      setFullscreenPlayerOpen(false);
      setPage(1);
      setFocusedIdx(0);
      setCarouselPairIdx(0);
      setFocusZone('grid');
      searchInputRef.current?.blur();
    },
    [searchDraft]
  );

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (searchKeyboardOpen) return;

      const target = e.target as HTMLElement | null;
      if (target && target.tagName === 'INPUT') {
        if (e.key === 'Escape') {
          e.preventDefault();
          target.blur();
        }
        return;
      }

      const lower = e.key.toLowerCase();
      if (resumePromptState) {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
          setResumePromptState((cur) =>
            cur ? { ...cur, choice: cur.choice === 'yes' ? 'no' : 'yes' } : null
          );
        } else if (e.key === 'Enter' || lower === 'a') {
          confirmResumePrompt(resumePromptState.choice);
        } else if (e.key === 'Escape' || e.key === 'Backspace' || lower === 'b') {
          setResumePromptState(null);
        }
        return;
      }

      if (e.key === 'Escape' || e.key === 'Backspace' || lower === 'b') {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        if (fullscreenPlayerOpen) {
          if (fsControlsVisible) {
            setFsControlsVisible(false);
            if (fsOsdTimerRef.current) window.clearTimeout(fsOsdTimerRef.current);
          } else {
            if (selectedItem && hlsVideoRef.current) {
              savePlaybackProgress(
                selectedItem.id,
                hlsVideoRef.current.currentTime,
                hlsVideoRef.current.duration
              );
            }
            setFullscreenPlayerOpen(false);
          }
        } else if (seasonMenuOpen) {
          setSeasonMenuOpen(false);
        } else if (episodeMenuOpen) {
          setEpisodeMenuOpen(false);
        } else if (selectedItem) {
          setSelectedItem(null);
          setPreviewPlaying(false);
        } else {
          onClose();
        }
        return;
      }

      if (lower === 'f' || lower === 't') {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        setSearchKeyboardOpen(true);
        return;
      }

      if (selectedItem) {
        if (fullscreenPlayerOpen) {
          const v = hlsVideoRef.current;
          const seekPlayerDelta = (deltaSec: number) => {
            if (v) {
              const nextT = Math.max(0, Math.min(v.duration || 99999, v.currentTime + deltaSec));
              v.currentTime = nextT;
              setFsCurrentTime(nextT);
            } else if (fsIframeRef.current?.contentWindow) {
              const nextT = Math.max(0, fsCurrentTime + deltaSec);
              setFsCurrentTime(nextT);
              fsIframeRef.current.contentWindow.postMessage(
                JSON.stringify({ event: 'command', func: 'seekTo', args: [nextT, true] }),
                '*'
              );
            }
          };
          const canStepPrevNext =
            (selectedItem.mediaType === 'tvshows' && episodes.length > 1) || items.length > 1;
          const fsOrder: Array<'prevEp' | 'rw' | 'playPause' | 'ff' | 'nextEp' | 'aspect'> = [
            ...(canStepPrevNext ? (['prevEp'] as const) : []),
            'rw',
            'playPause',
            'ff',
            ...(canStepPrevNext ? (['nextEp'] as const) : []),
            'aspect',
          ];

          if (e.key === 'ArrowLeft') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!fsControlsVisible) {
              bumpFsOsd();
            } else {
              bumpFsOsd();
              setFsFocusedControl((cur) => {
                const idx = fsOrder.indexOf(cur);
                const safe = idx >= 0 ? idx : Math.max(0, fsOrder.indexOf('playPause'));
                return fsOrder[(safe - 1 + fsOrder.length) % fsOrder.length];
              });
            }
            return;
          }
          if (e.key === 'ArrowRight') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!fsControlsVisible) {
              bumpFsOsd();
            } else {
              bumpFsOsd();
              setFsFocusedControl((cur) => {
                const idx = fsOrder.indexOf(cur);
                const safe = idx >= 0 ? idx : Math.max(0, fsOrder.indexOf('playPause'));
                return fsOrder[(safe + 1) % fsOrder.length];
              });
            }
            return;
          }
          if (e.key === 'ArrowUp' || e.key === 'ArrowDown') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            bumpFsOsd();
            return;
          }
          if (lower === ' ' || lower === 'enter' || lower === 'a' || lower === 'p') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!fsControlsVisible && lower !== 'p') {
              bumpFsOsd();
              return;
            }
            bumpFsOsd();
            const act = lower === 'p' ? 'playPause' : fsFocusedControl;
            if (act === 'prevEp') {
              void stepEpisode(-1);
            } else if (act === 'nextEp') {
              void stepEpisode(1);
            } else if (act === 'rw') {
              seekPlayerDelta(-10);
            } else if (act === 'ff') {
              seekPlayerDelta(10);
            } else if (act === 'aspect') {
              cycleAspectMode();
            } else {
              toggleFsPlayPause();
            }
            return;
          }
          bumpFsOsd();
          if (e.key === '[' || lower === 'q' || e.key === 'PageUp') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!stepEpisode(-1) && v) {
              v.currentTime = Math.max(0, v.currentTime - 30);
            }
            return;
          }
          if (e.key === ']' || lower === 'e' || e.key === 'PageDown') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!stepEpisode(1) && v) {
              v.currentTime = Math.min(v.duration || 99999, v.currentTime + 30);
            }
            return;
          }
          if (e.key === ',' || e.key === '<') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!e.repeat) startCassetteScrub(-1);
            return;
          }
          if (e.key === '.' || e.key === '>') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!e.repeat) startCassetteScrub(1);
            return;
          }
          if (lower === 'y' || lower === 'z') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            cycleAspectMode();
            return;
          }
          return;
        }

        // Open Season dropdown controller navigation
        if (seasonMenuOpen && seasons.length > 0) {
          if (e.key === 'ArrowDown') {
            e.preventDefault();
            e.stopPropagation();
            setSeasonOptionIdx((i) => (i + 1) % seasons.length);
            return;
          }
          if (e.key === 'ArrowUp') {
            e.preventDefault();
            e.stopPropagation();
            setSeasonOptionIdx((i) => (i - 1 + seasons.length) % seasons.length);
            return;
          }
          if (e.key === 'Enter' || lower === 'a') {
            e.preventDefault();
            e.stopPropagation();
            const chosen = seasons[seasonOptionIdx] ?? seasons[0];
            setSeasonMenuOpen(false);
            if (chosen !== undefined) void changeSeason(chosen, true);
            else setDetailFocusZone('fullscreen');
            return;
          }
          return;
        }

        // Open Episode modal controller navigation
        if (episodeMenuOpen && episodes.length > 0) {
          if (e.key === 'ArrowDown') {
            e.preventDefault();
            e.stopPropagation();
            setEpisodeOptionIdx((i) => (i + 1) % episodes.length);
            return;
          }
          if (e.key === 'ArrowUp') {
            e.preventDefault();
            e.stopPropagation();
            setEpisodeOptionIdx((i) => (i - 1 + episodes.length) % episodes.length);
            return;
          }
          if (e.key === 'Enter' || lower === 'a') {
            e.preventDefault();
            e.stopPropagation();
            const chosen = episodes[episodeOptionIdx] ?? episodes[0];
            setEpisodeMenuOpen(false);
            setSeriesSelectionConfirmed(true);
            setDetailFocusZone('fullscreen');
            if (chosen) void loadEpisodePlayer(chosen._id, false);
            return;
          }
          return;
        }

        if (lower === 'x') {
          e.preventDefault();
          e.stopPropagation();
          toggleFavorite(selectedItem);
          return;
        }
        if (lower === 'p') {
          e.preventDefault();
          e.stopPropagation();
          togglePreviewPlayback();
          return;
        }

        const hasSeeMore = !detailLoading && (selectedItem.overview || '').trim().length > 90;
        const hasRightCol =
          hasSeeMore ||
          embeds.length > 1 ||
          (selectedItem.mediaType === 'tvshows' && (seasons.length > 0 || episodes.length > 0));
        const rightZones: DetailFocusZone[] = [
          ...(hasSeeMore ? (['seemore'] as DetailFocusZone[]) : []),
          ...(embeds.length > 1 ? (['servers'] as DetailFocusZone[]) : []),
          ...(selectedItem.mediaType === 'tvshows' && seasons.length > 0
            ? (['season'] as DetailFocusZone[])
            : []),
          ...(selectedItem.mediaType === 'tvshows' && episodes.length > 0
            ? (['episode'] as DetailFocusZone[])
            : []),
        ];
        const leftActionOrder: DetailFocusZone[] = ['fullscreen', 'favorite', 'download', 'back'];

        if (e.key === 'ArrowUp') {
          e.preventDefault();
          e.stopPropagation();
          if (leftActionOrder.includes(detailFocusZone)) {
            setDetailFocusZone('preview');
          } else if (rightZones.includes(detailFocusZone)) {
            const idx = rightZones.indexOf(detailFocusZone);
            if (idx > 0) setDetailFocusZone(rightZones[idx - 1]);
            else setDetailFocusZone('preview');
          }
          return;
        }
        if (e.key === 'ArrowDown') {
          e.preventDefault();
          e.stopPropagation();
          if (detailFocusZone === 'preview') {
            setDetailFocusZone('fullscreen');
          } else if (rightZones.includes(detailFocusZone)) {
            const idx = rightZones.indexOf(detailFocusZone);
            if (idx < rightZones.length - 1) setDetailFocusZone(rightZones[idx + 1]);
          } else if (hasRightCol && rightZones[0]) {
            setDetailFocusZone(rightZones[0]);
          }
          return;
        }
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          if (detailFocusZone === 'servers' && selectedEmbedIdx > 0) {
            const next = selectedEmbedIdx - 1;
            setSelectedEmbedIdx(next);
            if (embeds[next]) setPlayEmbedUrl(embeds[next].url);
            return;
          }
          if (rightZones.includes(detailFocusZone)) {
            setDetailFocusZone('back');
            return;
          }
          const idx = leftActionOrder.indexOf(detailFocusZone);
          if (idx > 0) setDetailFocusZone(leftActionOrder[idx - 1]);
          else setDetailFocusZone('preview');
          return;
        }
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          if (detailFocusZone === 'servers') {
            if (selectedEmbedIdx + 1 < Math.min(6, embeds.length)) {
              const next = selectedEmbedIdx + 1;
              setSelectedEmbedIdx(next);
              if (embeds[next]) setPlayEmbedUrl(embeds[next].url);
            }
            return;
          }
          if (detailFocusZone === 'preview') {
            setDetailFocusZone('fullscreen');
            return;
          }
          const idx = leftActionOrder.indexOf(detailFocusZone);
          if (idx >= 0 && idx < leftActionOrder.length - 1) {
            setDetailFocusZone(leftActionOrder[idx + 1]);
          } else if (idx === leftActionOrder.length - 1 && rightZones[0]) {
            setDetailFocusZone(rightZones[0]);
          }
          return;
        }
        if (e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          if (detailFocusZone === 'preview') {
            togglePreviewPlayback();
          } else if (detailFocusZone === 'favorite') {
            toggleFavorite(selectedItem);
          } else if (detailFocusZone === 'download') {
            toggleDownloadItem(selectedItem);
          } else if (detailFocusZone === 'back') {
            setSelectedItem(null);
            setPreviewPlaying(false);
          } else if (detailFocusZone === 'seemore') {
            setDescExpanded((v) => !v);
          } else if (detailFocusZone === 'season') {
            const curSIdx = Math.max(0, seasons.indexOf(currentSeason));
            setSeasonOptionIdx(curSIdx);
            setSeasonMenuOpen((o) => !o);
            setEpisodeMenuOpen(false);
          } else if (detailFocusZone === 'episode') {
            const curEIdx = Math.max(0, episodes.findIndex((ep) => ep._id === activeEpisodeId));
            setEpisodeOptionIdx(curEIdx);
            setEpisodeMenuOpen((o) => !o);
            setSeasonMenuOpen(false);
          } else if (detailFocusZone === 'servers') {
            handleWatchActivation();
          } else {
            handleWatchActivation();
          }
          return;
        }
        return;
      }

      if (lower === 'x') {
        e.preventDefault();
        e.stopPropagation();
        const activeGridIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
        const targetCard = items[activeGridIdx];
        if (targetCard) toggleFavorite(targetCard);
        return;
      }

      if (lower === 'y' || lower === 'z') {
        e.preventDefault();
        e.stopPropagation();
        cycleGridZoom();
        return;
      }

      if (lower === 'q' || e.key === '[') {
        e.preventDefault();
        e.stopPropagation();
        setActiveLetter((cur) => stepAlphabetLetter(cur, -1));
        setPage(1);
        setFocusedIdx(0);
        return;
      }
      if (lower === 'e' || e.key === ']') {
        e.preventDefault();
        e.stopPropagation();
        setActiveLetter((cur) => stepAlphabetLetter(cur, 1));
        setPage(1);
        setFocusedIdx(0);
        return;
      }

      if (e.key === 'PageUp' && page > 1) {
        e.preventDefault();
        e.stopPropagation();
        setPage((p) => Math.max(1, p - 1));
        return;
      }
      if (e.key === 'PageDown' && (page < totalPages || hasMore)) {
        e.preventDefault();
        e.stopPropagation();
        setPage((p) => p + 1);
        return;
      }

      const cols = gridCols;
      if (focusZone === 'search') {
        if (e.key === 'ArrowDown') {
          e.preventDefault();
          e.stopPropagation();
          setFocusZone('tabs');
        } else if (e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          setSearchKeyboardOpen(true);
        }
        return;
      }

      if (focusZone === 'tabs') {
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          const idx = NETFLIX_TABS.findIndex((t) => t.id === activeTab);
          const next = NETFLIX_TABS[(Math.max(0, idx) + 1) % NETFLIX_TABS.length];
          switchSectionWithMemory(next.id, activeGenre, 'tabs');
        } else if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          const idx = NETFLIX_TABS.findIndex((t) => t.id === activeTab);
          const prev = NETFLIX_TABS[(Math.max(0, idx) - 1 + NETFLIX_TABS.length) % NETFLIX_TABS.length];
          switchSectionWithMemory(prev.id, activeGenre, 'tabs');
        } else if (e.key === 'ArrowUp') {
          e.preventDefault();
          e.stopPropagation();
          setFocusZone('search');
        } else if (e.key === 'ArrowDown' || e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          setFocusZone(activeTab === 'categories' ? 'genres' : 'grid');
        }
        return;
      }

      if (focusZone === 'genres') {
        const gIdx = GENRE_FILTERS.findIndex((g) => g.id === activeGenre);
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          switchSectionWithMemory('categories', GENRE_FILTERS[(Math.max(0, gIdx) + 1) % GENRE_FILTERS.length].id, 'genres');
        } else if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          switchSectionWithMemory(
            'categories',
            GENRE_FILTERS[(Math.max(0, gIdx) - 1 + GENRE_FILTERS.length) % GENRE_FILTERS.length].id,
            'genres'
          );
        } else if (e.key === 'ArrowUp') {
          e.preventDefault();
          e.stopPropagation();
          setFocusZone('tabs');
        } else if (e.key === 'ArrowDown' || e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          setFocusZone('grid');
        }
        return;
      }

      if (focusZone === 'alphabet') {
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          setActiveLetter((cur) => stepAlphabetLetter(cur, -1));
          setPage(1);
          setFocusedIdx(0);
        } else if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          setActiveLetter((cur) => stepAlphabetLetter(cur, 1));
          setPage(1);
          setFocusedIdx(0);
        } else if (e.key === 'ArrowUp' || e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          setFocusZone('grid');
        }
        return;
      }

      if (gridCols === 2 && items.length > 0) {
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          if (focusedIdx === 0 && items.length > carouselPairIdx + 1) {
            setFocusedIdx(1);
          } else if (carouselPairIdx + 2 < items.length) {
            setCarouselPairIdx((c) => c + 2);
            setFocusedIdx(0);
          } else if (page < totalPages || hasMore) {
            setPage((p) => p + 1);
            setCarouselPairIdx(0);
            setFocusedIdx(0);
          }
          return;
        }
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          if (focusedIdx === 1) {
            setFocusedIdx(0);
          } else if (carouselPairIdx >= 2) {
            setCarouselPairIdx((c) => Math.max(0, c - 2));
            setFocusedIdx(1);
          } else if (page > 1) {
            setPage((p) => Math.max(1, p - 1));
            setCarouselPairIdx(0);
            setFocusedIdx(0);
          }
          return;
        }
      }

      if (e.key === 'ArrowRight' && items.length > 0) {
        e.preventDefault();
        e.stopPropagation();
        if (focusedIdx % cols === cols - 1 && (page < totalPages || hasMore)) {
          const row = Math.floor(focusedIdx / cols);
          pendingFocusIdxRef.current = row * cols;
          setPage((p) => p + 1);
        } else {
          setFocusedIdx((p) => (p + 1 < items.length ? p + 1 : 0));
        }
      } else if (e.key === 'ArrowLeft' && items.length > 0) {
        e.preventDefault();
        e.stopPropagation();
        if (focusedIdx % cols === 0 && page > 1) {
          const row = Math.floor(focusedIdx / cols);
          pendingFocusIdxRef.current = row * cols + (cols - 1);
          setPage((p) => Math.max(1, p - 1));
        } else {
          setFocusedIdx((p) => (p - 1 >= 0 ? p - 1 : items.length - 1));
        }
      } else if (e.key === 'ArrowDown' && items.length > 0) {
        e.preventDefault();
        e.stopPropagation();
        if (focusedIdx + cols < items.length) {
          setFocusedIdx((p) => p + cols);
        } else {
          setFocusZone('alphabet');
        }
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        e.stopPropagation();
        if (focusedIdx - cols >= 0) {
          setFocusedIdx((p) => p - cols);
        } else {
          setFocusZone(activeTab === 'categories' ? 'genres' : 'tabs');
        }
      } else if ((e.key === 'Enter' || lower === 'a') && items[gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx]) {
        e.preventDefault();
        e.stopPropagation();
        openPreview(items[gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx]);
      }
    };

    const onKeyUp = (ev: KeyboardEvent) => {
      if (ev.key === ',' || ev.key === '<' || ev.key === '.' || ev.key === '>') {
        stopCassetteScrub();
      }
    };

    window.addEventListener('keydown', onKey, true);
    window.addEventListener('keyup', onKeyUp, true);
    return () => {
      window.removeEventListener('keydown', onKey, true);
      window.removeEventListener('keyup', onKeyUp, true);
      stopCassetteScrub();
    };
  }, [
    activeEpisodeId,
    activeGenre,
    activeTab,
    bumpFsOsd,
    carouselPairIdx,
    changeSeason,
    confirmResumePrompt,
    currentSeason,
    cycleAspectMode,
    cycleGridZoom,
    detailFocusZone,
    detailLoading,
    embeds,
    enterFullscreen,
    episodeMenuOpen,
    episodeOptionIdx,
    episodes,
    focusZone,
    focusedIdx,
    fsControlsVisible,
    fsFocusedControl,
    fullscreenPlayerOpen,
    gridCols,
    handleWatchActivation,
    hasMore,
    items,
    loadEpisodePlayer,
    onClose,
    openPreview,
    page,
    resumePromptState,
    savePlaybackProgress,
    searchKeyboardOpen,
    seasonMenuOpen,
    seasonOptionIdx,
    seasons,
    selectedEmbedIdx,
    selectedItem,
    startCassetteScrub,
    stepEpisode,
    stopCassetteScrub,
    toggleDownloadItem,
    toggleFavorite,
    toggleFsPlayPause,
    togglePreviewPlayback,
    totalPages,
  ]);

  useEffect(() => {
    const onFrameMessage = (ev: MessageEvent) => {
      if (ev.data && typeof ev.data === 'object' && ev.data.type === 'skyline-browser-escape') {
        setFullscreenPlayerOpen(false);
      }
    };
    window.addEventListener('message', onFrameMessage);
    return () => window.removeEventListener('message', onFrameMessage);
  }, []);

  const h = metrics.viewportHeight;
  const padX = Math.max(24, Math.round(metrics.screenMargin * 0.9));
  const bg = '#141414';
  const cardBg = '#1F1F24';
  const netflixRed = '#E50914';

  const activeFullscreenUrl = useMemo(() => {
    if (!playEmbedUrl) return '';
    if (playEmbedUrl.startsWith('/api/video/hls') || playEmbedUrl.startsWith('/api/lamovie/hls')) {
      return playEmbedUrl;
    }
    if (/^https?:\/\//i.test(playEmbedUrl)) {
      // Third-party direct embed hosts should load directly in the iframe rather than rewriting HTML chunks
      if (/(bysedikamoum\.com|mega\.nz\/embed|youtube\.com\/embed|voe\.sx|doodstream\.com|zarato\.top)/i.test(playEmbedUrl)) {
        return playEmbedUrl;
      }
      return `/api/lamovie/embed?url=${encodeURIComponent(playEmbedUrl)}`;
    }
    return playEmbedUrl;
  }, [playEmbedUrl]);

  useEffect(() => {
    if (
      !fullscreenPlayerOpen ||
      fsVideoReady ||
      !resolvedStream ||
      resolvedStream.loading ||
      resolvedStream.kind !== 'iframe'
    ) {
      return;
    }
    const timer = window.setTimeout(() => {
      setFsVideoReady(true);
      setFsBackdropStage('playing');
    }, 3500);
    return () => window.clearTimeout(timer);
  }, [fullscreenPlayerOpen, fsVideoReady, resolvedStream]);

  // Fast Direct HLS/MP4 Stream Resolution for vimeos.net & LaMovie embeds when fullscreen opens
  useEffect(() => {
    if (!fullscreenPlayerOpen || !playEmbedUrl) {
      setResolvedStream(null);
      return;
    }
    if (playEmbedUrl.startsWith('/api/video/hls') || playEmbedUrl.startsWith('/api/lamovie/hls') || /\.(mp4|m3u8)(\?|$)/i.test(playEmbedUrl)) {
      setResolvedStream({
        loading: false,
        kind: playEmbedUrl.includes('.mp4') ? 'mp4' : 'hls',
        url: playEmbedUrl,
        fallbackEmbedUrl: playEmbedUrl,
      });
      return;
    }
    let cancelled = false;
    if (playEmbedUrl.startsWith('/api/video/resolve')) {
      setResolvedStream({ loading: true, kind: 'hls', url: '', fallbackEmbedUrl: activeFullscreenUrl });
      fetch(playEmbedUrl)
        .then((r) => (r.ok ? r.json() : null))
        .then((d: { ok?: boolean; kind?: 'hls' | 'mp4'; proxyUrl?: string; streamUrl?: string } | null) => {
          if (cancelled) return;
          if (d?.ok && (d.proxyUrl || d.streamUrl)) {
            setResolvedStream({
              loading: false,
              kind: d.kind || 'hls',
              url: d.proxyUrl || d.streamUrl!,
              fallbackEmbedUrl: activeFullscreenUrl,
            });
          } else {
            setResolvedStream({ loading: false, kind: 'iframe', url: activeFullscreenUrl, fallbackEmbedUrl: activeFullscreenUrl });
          }
        })
        .catch(() => {
          if (!cancelled) {
            setResolvedStream({ loading: false, kind: 'iframe', url: activeFullscreenUrl, fallbackEmbedUrl: activeFullscreenUrl });
          }
        });
      return () => {
        cancelled = true;
      };
    }

    setResolvedStream({
      loading: true,
      kind: 'iframe',
      url: '',
      fallbackEmbedUrl: activeFullscreenUrl,
    });
    const provHint =
      selectedItem?.sourceProvider === 'fanpelis' || selectedItem?.sourceProvider === 'cinejoy'
        ? `&provider=${selectedItem.sourceProvider}`
        : '';
    fetch(`/api/lamovie/stream?url=${encodeURIComponent(playEmbedUrl)}${provHint}`)
      .then((r) => (r.ok ? r.json() : null))
      .then(
        (
          data: {
            ok?: boolean;
            kind?: 'hls' | 'mp4';
            streamUrl?: string;
            proxyHlsUrl?: string;
            embedProxyUrl?: string;
          } | null
        ) => {
          if (cancelled) return;
          if (data?.ok && data.kind === 'hls' && data.proxyHlsUrl) {
            setResolvedStream({
              loading: false,
              kind: 'hls',
              url: data.proxyHlsUrl,
              fallbackEmbedUrl: data.embedProxyUrl || activeFullscreenUrl,
            });
          } else if (data?.ok && data.kind === 'mp4' && data.streamUrl) {
            setResolvedStream({
              loading: false,
              kind: 'mp4',
              url: data.streamUrl,
              fallbackEmbedUrl: data.embedProxyUrl || activeFullscreenUrl,
            });
          } else {
            setResolvedStream({
              loading: false,
              kind: 'iframe',
              url: data?.embedProxyUrl || activeFullscreenUrl,
              fallbackEmbedUrl: activeFullscreenUrl,
            });
          }
        }
      )
      .catch(() => {
        if (!cancelled) {
          setResolvedStream({
            loading: false,
            kind: 'iframe',
            url: activeFullscreenUrl,
            fallbackEmbedUrl: activeFullscreenUrl,
          });
        }
      });
    return () => {
      cancelled = true;
    };
  }, [activeFullscreenUrl, fullscreenPlayerOpen, playEmbedUrl, selectedItem?.id, selectedItem?.sourceProvider]);

  // Attach hls.js to native video player for seamless .m3u8 playback with fast start
  useEffect(() => {
    const videoEl = hlsVideoRef.current;
    if (!fullscreenPlayerOpen || !resolvedStream || !videoEl) return;
    if (resolvedStream.kind !== 'hls' && resolvedStream.kind !== 'mp4') return;

    setFsCurrentTime(0);
    setFsDuration(0);
    setFsPlaying(true);
    setFsControlsVisible(false);

    if (resolvedStream.kind === 'mp4') {
      videoEl.src = resolvedStream.url;
      videoEl.play().catch(() => {});
      return;
    }

    if (Hls.isSupported()) {
      const conn = (navigator as Navigator & {
        connection?: { effectiveType?: string; downlink?: number; saveData?: boolean };
      }).connection;
      const slowNet =
        Boolean(conn?.saveData) ||
        conn?.effectiveType === '2g' ||
        conn?.effectiveType === 'slow-2g' ||
        conn?.effectiveType === '3g' ||
        (typeof conn?.downlink === 'number' && conn.downlink > 0 && conn.downlink < 2.2);
      const estBps =
        typeof conn?.downlink === 'number' && conn.downlink > 0
          ? Math.round(conn.downlink * 850_000)
          : slowNet
            ? 550_000
            : 4_800_000;

      const hls = new Hls({
        enableWorker: true,
        lowLatencyMode: false,
        startLevel: slowNet ? 0 : -1,
        abrEwmaDefaultEstimate: estBps,
        abrBandWidthFactor: slowNet ? 0.72 : 0.92,
        abrBandWidthUpFactor: slowNet ? 0.45 : 0.72,
        capLevelToPlayerSize: true,
        maxBufferLength: slowNet ? 12 : 24,
      });
      hls.loadSource(resolvedStream.url);
      hls.attachMedia(videoEl);
      hls.on(Hls.Events.MANIFEST_PARSED, () => {
        videoEl.play().catch(() => {});
      });
      hls.on(Hls.Events.ERROR, (_ev, data) => {
        if (!data.fatal && data.details === Hls.ErrorDetails.BUFFER_STALLED_ERROR) {
          if (hls.currentLevel > 0) {
            hls.nextLoadLevel = hls.currentLevel - 1;
          }
          return;
        }
        if (data.fatal) {
          hls.destroy();
          setResolvedStream((cur) =>
            cur
              ? { ...cur, kind: 'iframe', url: cur.fallbackEmbedUrl }
              : null
          );
        }
      });
      return () => {
        hls.destroy();
      };
    } else if (videoEl.canPlayType('application/vnd.apple.mpegurl')) {
      videoEl.src = resolvedStream.url;
      videoEl.play().catch(() => {});
    }
  }, [fullscreenPlayerOpen, resolvedStream?.kind, resolvedStream?.url]);

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="Netflix Streaming Hub"
      data-testid="browser-view"
      className="animate-ns2-fade absolute inset-0 z-50 flex flex-col overflow-hidden select-none text-white"
      style={{ backgroundColor: bg }}
    >
      {/* Top Netflix Navigation + Search Bar */}
      <header
        className="shrink-0 flex items-center justify-between gap-3 border-b border-white/10"
        style={{
          paddingLeft: `${padX}px`,
          paddingRight: `${padX}px`,
          height: `${Math.max(54, Math.round(h * 0.11))}px`,
          background: 'linear-gradient(180deg, rgba(12,12,15,0.98) 0%, rgba(20,20,24,0.95) 100%)',
        }}
      >
        <div className="flex items-center gap-3 min-w-0">
          <span
            data-testid="netflix-brand-title"
            className="font-ud-bold tracking-wider uppercase shrink-0"
            style={{
              color: netflixRed,
              fontSize: `${Math.max(18, Math.round(h * 0.038))}px`,
              letterSpacing: '0.08em',
            }}
          >
            NETFLIX
          </span>

          <nav className="flex items-center gap-1 overflow-x-auto no-scrollbar py-1">
            {NETFLIX_TABS.map((tab) => {
              const active = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  data-testid={`netflix-tab-${tab.id}`}
                  onClick={() => switchSectionWithMemory(tab.id, activeGenre, 'grid')}
                  title={tab.label}
                  aria-label={tab.label}
                  className={`${
                    tab.iconOnly ? 'px-2 py-1.5' : 'px-2.5 py-1'
                  } rounded-md text-xs font-ud-semibold whitespace-nowrap cursor-pointer focus:outline-none transition-colors flex items-center gap-1.5 shrink-0`}
                  style={{
                    backgroundColor: active && focusZone === 'tabs' ? netflixRed : 'rgba(255,255,255,0.08)',
                    color: '#FFFFFF',
                    border: active
                      ? focusZone === 'tabs'
                        ? '2px solid #FFFFFF'
                        : `2px solid ${netflixRed}`
                      : '2px solid transparent',
                  }}
                >
                  {tab.id === 'forMe' && <Sparkles className="w-3.5 h-3.5" />}
                  {tab.id === 'all' && <Layers className="w-3.5 h-3.5" />}
                  {tab.id === 'favorites' && <Star className="w-3.5 h-3.5 fill-current" />}
                  {tab.id === 'downloads' && <Download className="w-3.5 h-3.5" />}
                  {tab.id === 'movies' && <Film className="w-3.5 h-3.5" />}
                  {tab.id === 'series' && <Tv className="w-3.5 h-3.5" />}
                  {tab.id === 'estrenos' && <Sparkles className="w-3.5 h-3.5 text-amber-300" />}
                  {tab.id === 'tendencias' && <Flame className="w-3.5 h-3.5 text-orange-400" />}
                  {tab.id === 'categories' && <Sparkles className="w-3.5 h-3.5" />}
                  {!tab.iconOnly && <span>{tab.label}</span>}
                </button>
              );
            })}
          </nav>
        </div>

        <div className="flex items-center gap-1.5 shrink-0">
          <form onSubmit={submitSearch} className="flex items-center gap-1.5 shrink-0">
            <div className="relative flex items-center">
              <Search className="w-3.5 h-3.5 text-white/60 absolute left-2.5 pointer-events-none" />
              <input
                ref={searchInputRef}
                type="text"
                data-testid="netflix-search-input"
                value={searchDraft}
                onChange={(e) => setSearchDraft(e.target.value)}
                onFocus={() => setFocusZone('search')}
                placeholder="Search..."
                className={`pl-8 pr-2.5 py-1.5 rounded-md text-xs bg-white/10 text-white placeholder-white/50 focus:outline-none select-text transition-all ${
                  focusZone === 'search'
                    ? 'border-2 border-white ring-2 ring-white/40'
                    : 'border border-white/15 focus:border-[#E50914]'
                }`}
                style={{
                  width: '155px',
                  outline: 'none',
                }}
              />
            </div>
            <button
              type="button"
              data-testid="netflix-keyboard-btn"
              onClick={() => setSearchKeyboardOpen(true)}
              title="On-Screen Controller Keyboard [F / T]"
              className="p-1.5 rounded-md bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none"
            >
              <Keyboard className="w-4 h-4" />
            </button>
            <button
              type="submit"
              data-testid="netflix-search-submit"
              className="px-2.5 py-1.5 rounded-md text-xs font-ud-bold text-white cursor-pointer focus:outline-none hover:opacity-90"
              style={{ backgroundColor: netflixRed }}
            >
              Search
            </button>
          </form>
        </div>
      </header>

      {/* Categories Filter Ribbon when Categories tab is active */}
      {activeTab === 'categories' && !selectedItem && (
        <div
          data-testid="netflix-genre-bar"
          className="shrink-0 flex items-center gap-2 overflow-x-auto no-scrollbar py-2 border-b border-white/10"
          style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, backgroundColor: '#19191E' }}
        >
          {GENRE_FILTERS.map((g) => {
            const active = activeGenre === g.id;
            return (
              <button
                key={g.id}
                ref={(el) => {
                  if (el && active && focusZone === 'genres') {
                    el.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'smooth' });
                  }
                }}
                type="button"
                data-testid={`netflix-genre-${g.id}`}
                onClick={() => switchSectionWithMemory('categories', g.id, 'genres')}
                className="px-3 py-1 rounded text-xs font-ud-semibold whitespace-nowrap cursor-pointer focus:outline-none shrink-0"
                style={{
                  backgroundColor: active && focusZone === 'genres' ? netflixRed : 'rgba(255,255,255,0.08)',
                  color: '#FFFFFF',
                  border: active
                    ? focusZone === 'genres'
                      ? '2px solid #FFFFFF'
                      : `2px solid ${netflixRed}`
                    : '2px solid transparent',
                }}
              >
                {g.label}
              </button>
            );
          })}
        </div>
      )}

      {/* Main Content: No-Scroll At-a-Glance Media Grid OR Game-Style In-Section Preview Window */}
      <div
        className={`flex-1 min-h-0 relative ${selectedItem ? 'overflow-y-auto no-scrollbar' : 'overflow-hidden'}`}
        style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, paddingTop: '12px', paddingBottom: '12px' }}
      >
        {selectedItem ? (
          <div data-testid="netflix-preview-page" className="flex flex-col md:flex-row gap-6 h-full">
            {/* Left / Top Preview Window (Click / A when selected -> Play/Pause Preview; Watch Fullscreen -> Stop Preview & Play Full Movie) */}
            <div className="md:w-[54%] flex flex-col gap-3 shrink-0">
              <div
                role="button"
                tabIndex={0}
                data-testid="netflix-preview-window"
                onClick={() => {
                  setDetailFocusZone('preview');
                  togglePreviewPlayback();
                }}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    setDetailFocusZone('preview');
                    togglePreviewPlayback();
                  }
                }}
                className="relative w-full aspect-video rounded-xl overflow-hidden bg-black cursor-pointer group focus:outline-none transition-all"
                style={{
                  border: detailFocusZone === 'preview' ? '3px solid #FFFFFF' : `2px solid ${netflixRed}`,
                  boxShadow:
                    detailFocusZone === 'preview' ? '0 0 0 2px rgba(229,9,20,0.9)' : 'none',
                }}
              >
                <img
                  src={selectedItem.backdropUrl || selectedItem.posterUrl}
                  alt={selectedItem.title}
                  referrerPolicy="no-referrer"
                  className={`relative z-0 w-full h-full object-cover transition-opacity duration-500 ${
                    previewStream && previewPlaying && !fullscreenPlayerOpen && previewVideoReady
                      ? 'opacity-0'
                      : 'opacity-100'
                  }`}
                />
                {previewStream && previewPlaying && !fullscreenPlayerOpen && (
                  <div
                    className={`absolute inset-0 z-10 overflow-hidden transition-opacity duration-500 ${
                      previewVideoReady ? 'opacity-100' : 'opacity-0'
                    }`}
                  >
                    {previewStream.kind === 'youtube' && previewStream.youtubeId ? (
                      <iframe
                        ref={previewYtIframeRef}
                        key={`prev-${previewStream.youtubeId}`}
                        src={`https://www.youtube.com/embed/${previewStream.youtubeId}?autoplay=1&mute=1&controls=0&modestbranding=1&iv_load_policy=3&rel=0&playsinline=1&loop=1&playlist=${previewStream.youtubeId}&enablejsapi=1&origin=${encodeURIComponent(window.location.origin)}`}
                        title={`${selectedItem.title} Preview`}
                        onLoad={() => {
                          const win = previewYtIframeRef.current?.contentWindow;
                          win?.postMessage(JSON.stringify({ event: 'listening' }), '*');
                          win?.postMessage(JSON.stringify({ event: 'command', func: 'playVideo', args: [] }), '*');
                          startYoutubeFadeIn(win, previewMuted);
                          window.setTimeout(() => setPreviewVideoReady(true), 380);
                        }}
                        allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
                        className="w-full h-full border-0 scale-[1.12] pointer-events-none"
                      />
                    ) : (
                      <HlsVideoPlayer
                        src={previewStream.url}
                        kind={previewStream.kind === 'mp4' ? 'mp4' : 'hls'}
                        muted={previewMuted}
                        volume={0.55}
                        fadeVolume
                        fadeInOnReady
                        loop
                        autoPlay
                        onReady={() => setPreviewVideoReady(true)}
                        onError={() => {
                          setPreviewVideoReady(false);
                          setPreviewStream(null);
                        }}
                        wrapperClassName="w-full h-full"
                        className="w-full h-full object-cover pointer-events-none"
                      />
                    )}
                  </div>
                )}
                {/* Clean Cover Overlay Without Preview Playing Banner Text */}
                {previewStream ? (
                  <div
                    className="absolute inset-0 z-20 flex items-end justify-end p-3 pointer-events-none"
                    style={{
                      background:
                        'linear-gradient(180deg, rgba(0,0,0,0) 64%, rgba(0,0,0,0.58) 100%)',
                    }}
                  >
                    <div className="flex items-center gap-1.5 pointer-events-auto">
                      <button
                        type="button"
                        onClick={(ev) => {
                          ev.stopPropagation();
                          setPreviewMuted((m) => !m);
                        }}
                        className="inline-flex items-center gap-1 px-2.5 py-1 rounded-md text-xs font-ud-bold text-white bg-black/75 hover:bg-black cursor-pointer"
                      >
                        {previewMuted ? <VolumeX className="w-3.5 h-3.5" /> : <Volume2 className="w-3.5 h-3.5" />}
                        <span>{previewMuted ? 'Muted' : 'Audio'}</span>
                      </button>
                      <span
                        data-testid="netflix-preview-toggle"
                        className="inline-flex items-center gap-1.5 px-3 py-1 rounded-md text-xs font-ud-bold text-white"
                        style={{ backgroundColor: previewPlaying ? netflixRed : 'rgba(255,255,255,0.22)' }}
                      >
                        {previewPlaying ? <Pause className="w-3.5 h-3.5" /> : <Play className="w-3.5 h-3.5 fill-current" />}
                        <span>{previewPlaying ? 'Pause' : 'Play'}</span>
                      </span>
                    </div>
                  </div>
                ) : null}
              </div>

              {/* Action Buttons */}
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  data-testid="netflix-watch-fullscreen"
                  onClick={handleWatchActivation}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none hover:opacity-90 transition-all duration-200"
                  style={{
                    backgroundColor: netflixRed,
                    border: detailFocusZone === 'fullscreen' ? '2px solid #FFFFFF' : '2px solid transparent',
                  }}
                >
                  <Play className="w-4 h-4 fill-current" />
                  <span>Watch</span>
                </button>

                <button
                  type="button"
                  data-testid="netflix-toggle-favorite"
                  onClick={() => toggleFavorite(selectedItem)}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2.5 rounded-lg text-xs font-ud-semibold bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none transition-all duration-200"
                  style={{
                    border: detailFocusZone === 'favorite' ? '2px solid #FFFFFF' : '2px solid transparent',
                  }}
                >
                  <Star
                    className={`w-4 h-4 ${isFavoriteItem(selectedItem) ? 'fill-amber-400 text-amber-400' : ''}`}
                  />
                  <span>{isFavoriteItem(selectedItem) ? 'Favorited' : 'Favorite'}</span>
                </button>

                <button
                  type="button"
                  data-testid="netflix-download-btn"
                  onClick={() => toggleDownloadItem(selectedItem)}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2.5 rounded-lg text-xs font-ud-semibold bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none transition-all duration-200"
                  style={{
                    border: detailFocusZone === 'download' ? '2px solid #FFFFFF' : '2px solid transparent',
                    backgroundColor: isDownloadedItem(selectedItem) ? 'rgba(16,185,129,0.22)' : 'rgba(255,255,255,0.1)',
                  }}
                >
                  {isDownloadedItem(selectedItem) ? (
                    <Check className="w-4 h-4 text-emerald-400" />
                  ) : (
                    <Download className="w-4 h-4" />
                  )}
                  <span>{isDownloadedItem(selectedItem) ? 'Downloaded' : 'Download'}</span>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    setSelectedItem(null);
                    setPreviewPlaying(false);
                  }}
                  className="px-3.5 py-2.5 rounded-lg text-xs font-ud-semibold bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none transition-all duration-200"
                  style={{
                    border: detailFocusZone === 'back' ? '2px solid #FFFFFF' : '2px solid transparent',
                  }}
                >
                  Back
                </button>
              </div>
            </div>

            {/* Right Metadata, Synopsis, Servers & Series Episodes */}
            <div className="flex-1 min-w-0 flex flex-col gap-3 overflow-y-auto no-scrollbar pr-1">
              <div className="flex items-center gap-2 flex-wrap">
                <span
                  className="px-2.5 py-0.5 rounded text-[11px] font-ud-bold uppercase"
                  style={{ backgroundColor: netflixRed }}
                >
                  {selectedItem.sourceProvider === 'combined'
                    ? `${selectedItem.mediaType === 'tvshows' ? 'Series' : 'Movie'} · LaMovie · Fanpelis · CineJoy`
                    : selectedItem.sourceProvider === 'cinejoy'
                      ? `${selectedItem.mediaType === 'tvshows' ? 'Series' : 'Movie'} · CineJoy`
                      : selectedItem.sourceProvider === 'fanpelis'
                        ? `${selectedItem.mediaType === 'tvshows' ? 'Series' : 'Movie'} · Fanpelis`
                        : selectedItem.mediaType === 'tvshows'
                          ? 'Series · LaMovie'
                          : 'Movie · LaMovie'}
                </span>
                {selectedItem.year && (
                  <span className="text-xs text-white/75 font-ud-semibold">{selectedItem.year}</span>
                )}
                {selectedItem.rating && (
                  <span className="text-xs font-ud-bold text-amber-400">★ {selectedItem.rating}</span>
                )}
                {selectedItem.runtime && (
                  <span className="text-xs text-white/75">{selectedItem.runtime}</span>
                )}
                {progressMap[selectedItem.id]?.timeSec >= 3 && (
                  <span
                    data-testid="netflix-detail-left-at"
                    className="inline-flex items-center gap-1 text-xs font-ud-bold text-emerald-400"
                  >
                    <Clock className="w-3.5 h-3.5" />
                    <span>Left at {formatPlayerTime(progressMap[selectedItem.id].timeSec)}</span>
                  </span>
                )}
              </div>

              <h2
                className="font-ud-bold leading-tight"
                style={{ fontSize: `${Math.max(20, Math.round(h * 0.04))}px` }}
              >
                {formatCleanMediaTitle(selectedItem.title, selectedItem.year).title}
              </h2>

              {(() => {
                const cleanGenres = cleanMediaGenres(selectedItem.genres, 3);
                if (cleanGenres.length === 0) return null;
                return (
                  <div
                    data-testid="netflix-detail-genres"
                    className="text-xs font-ud-semibold text-white/80 whitespace-nowrap truncate shrink-0"
                  >
                    {cleanGenres.join(' / ')}
                  </div>
                );
              })()}

              <div className="flex flex-col gap-1.5">
                <p className={`text-sm text-white/85 leading-relaxed ${descExpanded ? '' : 'line-clamp-3'}`}>
                  {detailLoading ? 'Loading streams & synopsis...' : selectedItem.overview}
                </p>
                {!detailLoading && (selectedItem.overview || '').trim().length > 90 && (
                  <button
                    type="button"
                    data-testid="netflix-see-more-btn"
                    onClick={() => {
                      setDetailFocusZone('seemore');
                      setDescExpanded((v) => !v);
                    }}
                    className="self-start px-2.5 py-0.5 rounded text-xs font-ud-bold text-white/90 hover:text-white bg-white/10 hover:bg-white/20 cursor-pointer focus:outline-none transition-colors shrink-0"
                    style={{
                      border:
                        detailFocusZone === 'seemore'
                          ? '2px solid #FFFFFF'
                          : '1px solid rgba(255,255,255,0.18)',
                    }}
                  >
                    {descExpanded ? 'See less' : 'See more'}
                  </button>
                )}
              </div>

              {embeds.length > 1 && (
                <div
                  className="flex items-center gap-1.5 overflow-x-auto no-scrollbar py-0.5 px-1 rounded shrink-0"
                  style={{
                    outline: detailFocusZone === 'servers' ? '2px solid #FFFFFF' : 'none',
                  }}
                >
                  {embeds.slice(0, 6).map((emb, idx) => (
                    <button
                      key={`${emb.url}-${idx}`}
                      type="button"
                      onClick={() => {
                        setSelectedEmbedIdx(idx);
                        setPlayEmbedUrl(emb.url);
                      }}
                      className="px-2.5 py-1 rounded text-xs font-ud-semibold whitespace-nowrap shrink-0 cursor-pointer focus:outline-none"
                      style={{
                        backgroundColor:
                          selectedEmbedIdx === idx ? netflixRed : 'rgba(255,255,255,0.1)',
                      }}
                    >
                      {emb.server || `Server ${idx + 1}`}
                      {emb.language ? ` · ${emb.language}` : ''}
                    </button>
                  ))}
                </div>
              )}

              {/* Strictly 2 Single-Line Nintendo-Style Selectors Opening Spacious UserSelectOverlay Pickers */}
              {selectedItem.mediaType === 'tvshows' && (seasons.length > 0 || episodes.length > 0) && (
                <div data-testid="netflix-seasons-bar" className="flex flex-col gap-2 pt-1 shrink-0 relative">
                  <div>
                    <button
                      type="button"
                      data-testid={`netflix-season-${currentSeason}`}
                      onClick={() => {
                        setDetailFocusZone('season');
                        setSeasonOptionIdx(Math.max(0, seasons.indexOf(currentSeason)));
                        setSeasonMenuOpen(true);
                        setEpisodeMenuOpen(false);
                      }}
                      className="w-full h-10 px-3.5 rounded-lg flex items-center justify-between text-xs font-ud-bold text-white cursor-pointer focus:outline-none transition-all duration-200"
                      style={{
                        backgroundColor: '#111216',
                        border:
                          seasonMenuOpen || detailFocusZone === 'season'
                            ? '2px solid #FFFFFF'
                            : '1.5px solid rgba(255,255,255,0.2)',
                      }}
                    >
                      <span className="text-white/60 uppercase tracking-wider text-[11px]">Season</span>
                      <span className="flex items-center gap-2 text-white font-ud-bold">
                        <span>Season {currentSeason}</span>
                        <ChevronDown className="w-4 h-4" />
                      </span>
                    </button>
                  </div>

                  {episodes.length > 0 && (
                    <div>
                      <button
                        type="button"
                        data-testid="netflix-episode-dropdown"
                        onClick={() => {
                          setDetailFocusZone('episode');
                          const curIdx = episodes.findIndex((ep) => ep._id === activeEpisodeId);
                          setEpisodeOptionIdx(curIdx >= 0 ? curIdx : 0);
                          setEpisodeMenuOpen(true);
                          setSeasonMenuOpen(false);
                        }}
                        className="w-full h-10 px-3.5 rounded-lg flex items-center justify-between gap-3 text-xs font-ud-bold text-white cursor-pointer focus:outline-none transition-all duration-200"
                        style={{
                          backgroundColor: '#111216',
                          border:
                            episodeMenuOpen || detailFocusZone === 'episode'
                              ? '2px solid #FFFFFF'
                              : '1.5px solid rgba(255,255,255,0.2)',
                        }}
                      >
                        <span className="text-white/60 uppercase tracking-wider text-[11px] shrink-0">Episode</span>
                        <span className="flex items-center gap-2 min-w-0">
                          <span className="truncate">
                            {(() => {
                              const idx = episodes.findIndex((ep) => ep._id === activeEpisodeId);
                              const safeIdx = idx >= 0 ? idx : 0;
                              const curEp = episodes[safeIdx];
                              return curEp ? `${safeIdx + 1}. ${curEp.title}` : 'Select Episode';
                            })()}
                          </span>
                          <ChevronDown className="w-4 h-4 shrink-0" />
                        </span>
                      </button>
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        ) : loading ? (
          <div className={`h-full grid gap-2 ${gridCols === 3 ? 'grid-cols-3 grid-rows-3' : 'grid-cols-4 grid-rows-4'}`}>
            {Array.from({ length: pageSize }).map((_, i) => (
              <div
                key={i}
                className="h-full min-h-0 rounded-lg bg-white/10 animate-pulse"
              />
            ))}
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center h-full gap-2 text-white/65">
            {activeTab === 'downloads' ? <Download className="w-9 h-9" /> : <Film className="w-9 h-9" />}
            <p className="text-sm font-ud-semibold text-center max-w-md">
              {activeTab === 'favorites'
                ? `No favorites matched${activeLetter !== 'All' ? ` under "${activeLetter}"` : ''}.`
                : activeTab === 'downloads'
                  ? `No offline downloads yet. Open any movie or series and choose Download to save it to ${downloadsLocation}.`
                  : `No titles found${activeLetter !== 'All' ? ` under "${activeLetter}"` : ''}. Try another letter or category.`}
            </p>
          </div>
        ) : gridCols === 2 ? (
          /* 2-Card Side-by-Side Carousel Zoom Mode with Zero Vertical Scroll */
          <div className="h-full flex flex-col justify-center overflow-hidden">
            <div className="flex items-center justify-between gap-3 h-full max-h-full">
              <button
                type="button"
                onClick={() => {
                  if (carouselPairIdx >= 2) {
                    setCarouselPairIdx((c) => Math.max(0, c - 2));
                    setFocusedIdx(0);
                  } else if (page > 1) {
                    setPage((p) => Math.max(1, p - 1));
                  }
                }}
                disabled={carouselPairIdx === 0 && page <= 1}
                className="p-2 rounded-full bg-white/10 hover:bg-white/20 disabled:opacity-30 cursor-pointer shrink-0"
                aria-label="Previous 2 titles"
              >
                <ChevronLeft className="w-5 h-5" />
              </button>

              <div
                data-testid="netflix-media-grid"
                className="flex-1 grid grid-cols-2 gap-5 transition-all duration-300 ease-out h-full py-2"
              >
                {items.slice(carouselPairIdx, carouselPairIdx + 2).map((item, idx) => {
                  const isFocused = focusZone === 'grid' && focusedIdx === idx;
                  const isFav = isFavoriteItem(item);
                  return (
                    <button
                      key={item.id}
                      type="button"
                      data-testid={`netflix-card-${idx}`}
                      onMouseEnter={() => {
                        setFocusZone('grid');
                        setFocusedIdx(idx);
                      }}
                      onClick={() => openPreview(item)}
                      className="relative flex flex-col h-full min-h-0 overflow-hidden rounded-xl text-left cursor-pointer focus:outline-none transition-all duration-300"
                      style={{
                        backgroundColor: cardBg,
                        transform: isFocused ? 'scale(1.015)' : 'scale(0.99)',
                        border: isFocused ? `3px solid ${netflixRed}` : '3px solid rgba(255,255,255,0.1)',
                      }}
                    >
                      <div className="relative w-full flex-1 min-h-0 bg-black overflow-hidden">
                        <img
                          src={item.backdropUrl || item.posterUrl}
                          alt={item.title}
                          referrerPolicy="no-referrer"
                          className="w-full h-full object-cover"
                        />
                        <span
                          className="absolute top-2 left-2 px-2.5 py-0.5 rounded text-xs font-ud-bold text-white uppercase"
                          style={{
                            backgroundColor:
                              item.sourceProvider === 'cinejoy'
                                ? '#10B981'
                                : item.sourceProvider === 'fanpelis'
                                  ? '#0EA5E9'
                                  : item.sourceProvider === 'combined'
                                    ? '#8B5CF6'
                                    : 'rgba(229,9,20,0.9)',
                          }}
                        >
                          {item.mediaType === 'tvshows' ? 'Series' : 'Movie'}
                        </span>
                        {progressMap[item.id]?.timeSec >= 3 && (
                          <span className="absolute bottom-2 left-2 px-2 py-0.5 rounded text-[11px] font-ud-bold bg-black/80 text-emerald-400 flex items-center gap-1">
                            <Clock className="w-3 h-3" />
                            <span>Left at {formatPlayerTime(progressMap[item.id].timeSec)}</span>
                          </span>
                        )}
                        {isFav && (
                          <span className="absolute top-2 right-2 p-1.5 rounded-full bg-black/75 text-amber-400">
                            <Star className="w-3.5 h-3.5 fill-current" />
                          </span>
                        )}
                      </div>
                      <div className="p-3.5 flex flex-col gap-1 shrink-0">
                        <div className="text-base font-ud-bold text-white line-clamp-1">
                          {formatCleanMediaTitle(item.title, item.year).title}
                        </div>
                        <div className="text-xs text-white/65 truncate">
                          {[
                            item.sourceProvider === 'combined'
                              ? 'LaMovie · Fanpelis · CineJoy'
                              : item.sourceProvider === 'cinejoy'
                                ? 'CineJoy'
                                : item.sourceProvider === 'fanpelis'
                                  ? 'Fanpelis'
                                  : 'LaMovie',
                            item.year,
                            cleanMediaGenres(item.genres, 1)[0],
                          ]
                            .filter(Boolean)
                            .join(' · ')}
                        </div>
                      </div>
                    </button>
                  );
                })}
              </div>

              <button
                type="button"
                onClick={() => {
                  if (carouselPairIdx + 2 < items.length) {
                    setCarouselPairIdx((c) => c + 2);
                    setFocusedIdx(0);
                  } else if (page < totalPages || hasMore) {
                    setPage((p) => p + 1);
                  }
                }}
                disabled={carouselPairIdx + 2 >= items.length && page >= totalPages && !hasMore}
                className="p-2 rounded-full bg-white/10 hover:bg-white/20 disabled:opacity-30 cursor-pointer shrink-0"
                aria-label="Next 2 titles"
              >
                <ChevronRight className="w-5 h-5" />
              </button>
            </div>
          </div>
        ) : (
          <div
            data-testid="netflix-media-grid"
            className={`h-full grid transition-all duration-200 ${
              gridCols === 3 ? 'grid-cols-3 grid-rows-3 gap-2.5' : 'grid-cols-4 grid-rows-4 gap-2'
            }`}
          >
            {items.slice(0, pageSize).map((item, idx) => {
              const isFocused = focusZone === 'grid' && focusedIdx === idx;
              const isFav = isFavoriteItem(item);
              return (
                <button
                  key={item.id}
                  type="button"
                  data-testid={`netflix-card-${idx}`}
                  onMouseEnter={() => {
                    setFocusZone('grid');
                    setFocusedIdx(idx);
                  }}
                  onClick={() => openPreview(item)}
                  className="relative flex flex-col h-full min-h-0 overflow-hidden rounded-lg text-left cursor-pointer focus:outline-none transition-transform duration-150"
                  style={{
                    backgroundColor: cardBg,
                    border: isFocused ? `3px solid ${netflixRed}` : '3px solid rgba(255,255,255,0.08)',
                  }}
                >
                  <div className="relative w-full flex-1 min-h-0 bg-black overflow-hidden">
                    <img
                      src={item.backdropUrl || item.posterUrl}
                      alt={item.title}
                      referrerPolicy="no-referrer"
                      className="w-full h-full object-cover"
                    />
                    <span
                      className="absolute top-1.5 left-1.5 px-2 py-0.5 rounded text-[10px] font-ud-bold text-white uppercase"
                      style={{
                        backgroundColor:
                          item.sourceProvider === 'cinejoy'
                            ? '#10B981'
                            : item.sourceProvider === 'fanpelis'
                              ? '#0EA5E9'
                              : item.sourceProvider === 'combined'
                                ? '#8B5CF6'
                                : 'rgba(229,9,20,0.9)',
                      }}
                    >
                      {item.mediaType === 'tvshows' ? 'Series' : 'Movie'}
                    </span>
                    {progressMap[item.id]?.timeSec >= 3 && (
                      <span className="absolute bottom-1.5 left-1.5 px-1.5 py-0.5 rounded text-[10px] font-ud-bold bg-black/80 text-emerald-400 flex items-center gap-1">
                        <Clock className="w-2.5 h-2.5" />
                        <span>Left at {formatPlayerTime(progressMap[item.id].timeSec)}</span>
                      </span>
                    )}
                    {isFav && (
                      <span className="absolute top-1.5 right-1.5 p-1 rounded-full bg-black/75 text-amber-400">
                        <Star className="w-3 h-3 fill-current" />
                      </span>
                    )}
                  </div>
                  <div className={`${gridCols === 4 ? 'px-2 py-1' : 'p-2'} flex flex-col gap-0.5 shrink-0`}>
                    <div className="flex items-center justify-between gap-1">
                      <span className="text-xs font-ud-bold text-white line-clamp-1">
                        {formatCleanMediaTitle(item.title, item.year).title}
                      </span>
                      {activeTab === 'downloads' && (
                        <button
                          type="button"
                          onClick={(ev) => {
                            ev.stopPropagation();
                            toggleDownloadItem(item);
                          }}
                          title="Remove offline download"
                          className="p-1 rounded bg-white/10 hover:bg-red-500/80 text-white/80 hover:text-white cursor-pointer shrink-0"
                        >
                          <Trash2 className="w-3 h-3" />
                        </button>
                      )}
                    </div>
                    <div className="text-[11px] text-white/60 truncate">
                      {activeTab === 'downloads' && 'savedPath' in item
                        ? `${(item as DownloadedMediaItem).sizeLabel} · Offline Ready`
                        : [
                            item.sourceProvider === 'combined'
                              ? 'LaMovie · Fanpelis · CineJoy'
                              : item.sourceProvider === 'cinejoy'
                                ? 'CineJoy'
                                : item.sourceProvider === 'fanpelis'
                                  ? 'Fanpelis'
                                  : 'LaMovie',
                            item.year,
                            cleanMediaGenres(item.genres, 1)[0],
                          ]
                            .filter(Boolean)
                            .join(' · ')}
                    </div>
                  </div>
                </button>
              );
            })}
          </div>
        )}
      </div>

      {/* A-Z Alphabet Filter Bar BELOW Grid with Page Arrows & Page Indicator */}
      {!selectedItem && (
        <div
          data-testid="netflix-alphabet-bar"
          className="shrink-0 py-1.5 flex items-center gap-2 border-t border-white/10"
          style={{
            paddingLeft: `${padX}px`,
            paddingRight: `${padX}px`,
            backgroundColor: '#151519',
            outline: focusZone === 'alphabet' ? `2px solid ${netflixRed}` : 'none',
          }}
        >
          <button
            type="button"
            data-testid="netflix-prev-page"
            disabled={page <= 1}
            onClick={() => setPage((p) => Math.max(1, p - 1))}
            title="Previous Page"
            aria-label="Previous page"
            className="flex items-center justify-center w-7 h-7 rounded bg-white/10 hover:bg-white/20 disabled:opacity-35 text-white cursor-pointer shrink-0 focus:outline-none"
          >
            <ChevronLeft className="w-4 h-4" />
          </button>

          <div className="flex-1 flex items-center justify-between gap-0.5 overflow-x-auto no-scrollbar">
            {ESHOP_ALPHABET_LETTERS.map((ltr) => {
              const isSel = activeLetter === ltr;
              return (
                <button
                  key={ltr}
                  type="button"
                  data-testid={`netflix-letter-${ltr}`}
                  onClick={() => {
                    setActiveLetter(ltr);
                    setPage(1);
                    setFocusedIdx(0);
                  }}
                  className="px-1.5 py-0.5 rounded text-[11px] font-ud-bold cursor-pointer focus:outline-none transition-colors shrink-0"
                  style={{
                    backgroundColor: isSel ? netflixRed : 'transparent',
                    color: isSel ? '#FFFFFF' : '#9CA3AF',
                  }}
                >
                  {ltr}
                </button>
              );
            })}
          </div>

          <span
            data-testid="netflix-page-indicator"
            className="text-xs font-mono-tabular text-white/80 px-1.5 shrink-0"
          >
            Page {page} / {totalPages}
            {hasMore && page >= totalPages ? '+' : ''} · {totalCount}
          </span>

          <button
            type="button"
            data-testid="netflix-next-page"
            disabled={page >= totalPages && !hasMore}
            onClick={() => setPage((p) => p + 1)}
            title="Next Page"
            aria-label="Next page"
            className="flex items-center justify-center w-7 h-7 rounded bg-white/10 hover:bg-white/20 disabled:opacity-35 text-white cursor-pointer shrink-0 focus:outline-none"
          >
            <ChevronRight className="w-4 h-4" />
          </button>
        </div>
      )}

      {/* Bottom Controller Help */}
      <footer
        className="shrink-0 border-t border-white/10"
        style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, backgroundColor: '#101013' }}
      >
        <div
          className="flex items-center justify-between"
          style={{ height: `${Math.max(40, Math.round(h * 0.082))}px` }}
        >
          <div className="flex items-center gap-3">
            <BottomControllerGlyph size={metrics.helpIconSize} color="#FFFFFF" />
          </div>

          <div className="flex items-center gap-5">
            {!selectedItem && (
              <button
                type="button"
                onClick={cycleGridZoom}
                className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
              >
                <SwitchPdfIcon
                  button="Y"
                  size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                  fillColor="#FFFFFF"
                  cutoutColor="#101013"
                />
                <span className="text-xs font-ud-semibold">Grid</span>
              </button>
            )}

            <button
              type="button"
              onClick={() => {
                if (selectedItem) toggleFavorite(selectedItem);
                else {
                  const activeIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
                  if (items[activeIdx]) toggleFavorite(items[activeIdx]);
                }
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <SwitchPdfIcon
                button="X"
                size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                fillColor="#FFFFFF"
                cutoutColor="#101013"
              />
              <span className="text-xs font-ud-semibold">Favorite</span>
            </button>

            <button
              type="button"
              data-testid="browser-back-button"
              onClick={() => {
                if (fullscreenPlayerOpen) {
                  if (selectedItem && hlsVideoRef.current) {
                    savePlaybackProgress(
                      selectedItem.id,
                      hlsVideoRef.current.currentTime,
                      hlsVideoRef.current.duration
                    );
                  }
                  setFullscreenPlayerOpen(false);
                } else if (selectedItem) {
                  setSelectedItem(null);
                  setPreviewPlaying(false);
                } else onClose();
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <SwitchPdfIcon
                button="B"
                size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                fillColor="#FFFFFF"
                cutoutColor="#101013"
              />
              <span className="text-xs font-ud-semibold">Back</span>
            </button>

            <button
              type="button"
              onClick={() => {
                if (selectedItem) {
                  if (detailFocusZone === 'preview') togglePreviewPlayback();
                  else handleWatchActivation();
                } else if (items[gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx]) {
                  openPreview(items[gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx]);
                }
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <SwitchPdfIcon
                button="A"
                size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                fillColor="#FFFFFF"
                cutoutColor="#101013"
              />
              <span className="text-xs font-ud-semibold">
                {selectedItem
                  ? detailFocusZone === 'preview'
                    ? previewPlaying
                      ? 'Pause Preview'
                      : 'Play Preview'
                    : 'Watch'
                  : 'Preview'}
              </span>
            </button>
          </div>
        </div>
      </footer>

      {/* Spacious Dark Nintendo UserSelectOverlay-Style Season Picker */}
      {selectedItem && seasonMenuOpen && seasons.length > 0 && (
        <div
          className="absolute inset-0 z-40 bg-black/55 backdrop-blur-sm flex items-end justify-center"
          onClick={() => setSeasonMenuOpen(false)}
        >
          <div
            className="w-full max-h-[60%] bg-[#22242A] border-t border-[#3B3F4A] flex flex-col"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="px-8 py-4 border-b border-[#3B3F4A] flex items-center justify-between">
              <h3 className="text-xl font-ud-bold text-[#F3F4F6]">Select Season</h3>
              <span className="text-xs font-ud-semibold text-[#9CA3AF]">A Select · B Cancel</span>
            </div>
            <div className="px-8 py-4 overflow-y-auto grid grid-cols-2 sm:grid-cols-3 gap-3">
              {seasons.map((sNum, idx) => (
                <button
                  key={sNum}
                  type="button"
                  onClick={() => {
                    setSeasonMenuOpen(false);
                    void changeSeason(sNum, true);
                  }}
                  className="px-4 py-3.5 rounded-lg text-left text-sm font-ud-bold flex items-center justify-between cursor-pointer transition-all duration-150"
                  style={{
                    backgroundColor: currentSeason === sNum ? netflixRed : '#2C2F37',
                    border: seasonOptionIdx === idx ? '2.5px solid #FFFFFF' : '1.5px solid #3B3F4A',
                    color: '#F3F4F6',
                  }}
                >
                  <span>Season {sNum}</span>
                  {currentSeason === sNum && <span className="text-[11px] uppercase">Active</span>}
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Spacious Dark Nintendo UserSelectOverlay-Style Episode Picker */}
      {selectedItem && episodeMenuOpen && episodes.length > 0 && (
        <div
          className="absolute inset-0 z-40 bg-black/55 backdrop-blur-sm flex items-end justify-center"
          onClick={() => setEpisodeMenuOpen(false)}
        >
          <div
            className="w-full max-h-[68%] bg-[#22242A] border-t border-[#3B3F4A] flex flex-col"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="px-8 py-4 border-b border-[#3B3F4A] flex items-center justify-between">
              <h3 className="text-xl font-ud-bold text-[#F3F4F6]">Season {currentSeason} · Episodes</h3>
              <span className="text-xs font-ud-semibold text-[#9CA3AF]">A Select · B Cancel</span>
            </div>
            <div className="px-8 py-4 overflow-y-auto flex flex-col gap-2">
              {episodes.map((ep, idx) => {
                const activeEp = activeEpisodeId === ep._id;
                return (
                  <button
                    key={ep._id}
                    type="button"
                    onClick={() => {
                      setEpisodeMenuOpen(false);
                      setSeriesSelectionConfirmed(true);
                      setDetailFocusZone('fullscreen');
                      void loadEpisodePlayer(ep._id, false);
                    }}
                    className="w-full px-4 py-3 rounded-lg text-left text-sm font-ud-semibold flex items-center justify-between gap-3 cursor-pointer transition-all duration-150"
                    style={{
                      backgroundColor: activeEp ? netflixRed : '#2C2F37',
                      border: episodeOptionIdx === idx ? '2.5px solid #FFFFFF' : '1.5px solid #3B3F4A',
                      color: '#F3F4F6',
                    }}
                  >
                    <span className="truncate">{idx + 1}. {ep.title}</span>
                    {activeEp && <Play className="w-4 h-4 fill-current shrink-0" />}
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {/* Centered Black Nintendo UserSelectOverlay-Style "Continue where you left?" Card */}
      {resumePromptState && (
        <div
          data-testid="netflix-resume-overlay"
          className="absolute inset-0 z-50 bg-black/70 backdrop-blur-md flex items-center justify-center p-6 animate-ns2-fade"
          onClick={() => setResumePromptState(null)}
        >
          <div
            className="w-full max-w-md rounded-2xl bg-[#0B0C10] border-2 border-[#3B3F4A] px-8 py-7 flex flex-col items-center text-center gap-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-xl font-ud-bold text-white tracking-tight">
              Continue where you left?
            </h3>
            <div className="flex flex-col items-center gap-1">
              <div className="text-3xl font-mono-tabular font-ud-bold text-white tracking-wider">
                {formatPlayerTime(resumePromptState.timeSec)}
              </div>
              {resumePromptState.episodeLabel && (
                <div className="text-xs font-ud-semibold text-white/65">
                  {resumePromptState.episodeLabel}
                </div>
              )}
            </div>
            <div className="flex items-center justify-center gap-4 w-full pt-2">
              <button
                type="button"
                data-testid="netflix-resume-yes"
                onClick={() => confirmResumePrompt('yes')}
                onMouseEnter={() =>
                  setResumePromptState((cur) => (cur ? { ...cur, choice: 'yes' } : null))
                }
                className="min-w-[120px] px-6 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none transition-transform active:scale-95"
                style={{
                  backgroundColor: '#00A859',
                  border:
                    resumePromptState.choice === 'yes'
                      ? '3px solid #FFFFFF'
                      : '2px solid transparent',
                }}
              >
                Yes
              </button>
              <button
                type="button"
                data-testid="netflix-resume-no"
                onClick={() => confirmResumePrompt('no')}
                onMouseEnter={() =>
                  setResumePromptState((cur) => (cur ? { ...cur, choice: 'no' } : null))
                }
                className="min-w-[120px] px-6 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none transition-transform active:scale-95"
                style={{
                  backgroundColor: '#E60012',
                  border:
                    resumePromptState.choice === 'no'
                      ? '3px solid #FFFFFF'
                      : '2px solid transparent',
                }}
              >
                No
              </button>
            </div>
          </div>
        </div>
      )}

      {/* On-Screen Switch Keyboard Modal for Search */}
      {searchKeyboardOpen && (
        <SwitchKeyboardModal
          title="Search Movies & Series"
          initialValue={searchDraft}
          palette={palette}
          metrics={metrics}
          onConfirm={(val) => {
            const q = val.trim();
            setSearchDraft(q);
            setSearchKeyboardOpen(false);
            if (q) {
              setCommittedQuery(q);
              setActiveLetter('All');
              setActiveGenre('all');
              setActiveTab('search');
              setSelectedItem(null);
              setFullscreenPlayerOpen(false);
              setPage(1);
              setFocusZone('grid');
            }
          }}
          onClose={() => setSearchKeyboardOpen(false)}
        />
      )}

      {/* Flat Nintendo Switch Dark-Transparent Fullscreen Media Player + Clear-to-Frosted Ambient Backdrop */}
      {fullscreenPlayerOpen && selectedItem && (
        <div
          data-testid="streaming-fullscreen-player"
          className="absolute inset-0 z-50 bg-black flex items-center justify-center overflow-hidden"
        >
          {/* Ambient Clear -> Frosted Glass -> Less Blurry Playing Backdrop */}
          {(selectedItem.backdropUrl || selectedItem.posterUrl) && (
            <div className="absolute inset-0 z-0 pointer-events-none overflow-hidden">
              <img
                src={selectedItem.backdropUrl || selectedItem.posterUrl}
                alt=""
                referrerPolicy="no-referrer"
                className={`w-full h-full object-cover scale-105 transition-all duration-700 ${
                  fsVideoReady || fsBackdropStage === 'playing'
                    ? 'blur-sm opacity-35'
                    : fsBackdropStage === 'frosted'
                      ? 'blur-2xl opacity-75'
                      : 'blur-0 opacity-85'
                }`}
              />
              <div
                className="absolute inset-0 transition-opacity duration-700"
                style={{
                  background:
                    'radial-gradient(circle at center, rgba(10,12,18,0.18) 35%, rgba(6,8,14,0.72) 100%)',
                }}
              />
            </div>
          )}

          {/* Video Viewport with Aspect Ratio Switcher (strictly z-10 above backdrop, zero loading card) */}
          <div className="relative z-10 w-full h-full flex items-center justify-center">
            {resolvedStream?.loading || (detailLoading && !activeFullscreenUrl) ? null : resolvedStream &&
              (resolvedStream.kind === 'hls' || resolvedStream.kind === 'mp4') ? (
              <div
                className={`relative flex items-center justify-center overflow-hidden transition-all duration-500 ${
                  fsVideoReady ? 'opacity-100' : 'opacity-0'
                } ${
                  fsAspectMode === '1:1'
                    ? 'aspect-square h-full max-w-full'
                    : fsAspectMode === '16:9'
                      ? 'aspect-video w-full max-h-full'
                      : 'w-full h-full'
                }`}
              >
                <video
                  ref={hlsVideoRef}
                  data-testid="streaming-hls-video"
                  autoPlay
                  playsInline
                  onTimeUpdate={() => {
                    if (!hlsVideoRef.current) return;
                    const t = hlsVideoRef.current.currentTime;
                    const dur = hlsVideoRef.current.duration;
                    setFsCurrentTime(t);
                    const now = Date.now();
                    if (selectedItem && now - lastProgressSaveMsRef.current >= 2000 && t >= 3) {
                      lastProgressSaveMsRef.current = now;
                      savePlaybackProgress(selectedItem.id, t, dur);
                    }
                  }}
                  onLoadedMetadata={() => {
                    const v = hlsVideoRef.current;
                    if (v && pendingSeekTimeRef.current !== null && pendingSeekTimeRef.current > 0) {
                      const seekTarget = pendingSeekTimeRef.current;
                      pendingSeekTimeRef.current = null;
                      v.currentTime = seekTarget;
                      setFsCurrentTime(seekTarget);
                    }
                  }}
                  onDurationChange={() => {
                    if (hlsVideoRef.current && Number.isFinite(hlsVideoRef.current.duration)) {
                      setFsDuration(hlsVideoRef.current.duration);
                    }
                  }}
                  onPlaying={() => {
                    setFsPlaying(true);
                    setFsVideoReady(true);
                    setFsBackdropStage('playing');
                  }}
                  onCanPlay={() => {
                    const v = hlsVideoRef.current;
                    if (v && pendingSeekTimeRef.current !== null && pendingSeekTimeRef.current > 0) {
                      const seekTarget = pendingSeekTimeRef.current;
                      pendingSeekTimeRef.current = null;
                      v.currentTime = seekTarget;
                      setFsCurrentTime(seekTarget);
                    }
                    setFsVideoReady(true);
                    setFsBackdropStage('playing');
                  }}
                  onPause={() => {
                    setFsPlaying(false);
                    if (selectedItem && hlsVideoRef.current) {
                      savePlaybackProgress(
                        selectedItem.id,
                        hlsVideoRef.current.currentTime,
                        hlsVideoRef.current.duration
                      );
                    }
                  }}
                  onEnded={() => {
                    void stepEpisode(1);
                  }}
                  onClick={(e) => {
                    e.stopPropagation();
                    const v = hlsVideoRef.current;
                    if (!v) return;
                    if (v.paused) {
                      v.play().catch(() => {});
                      setFsPlaying(true);
                    } else {
                      v.pause();
                      setFsPlaying(false);
                    }
                  }}
                  className={`w-full h-full bg-transparent ${
                    fsAspectMode === 'fill' ? 'object-cover' : 'object-contain'
                  }`}
                />
              </div>
            ) : (resolvedStream?.url || activeFullscreenUrl) ? (
              <div
                className={`relative flex items-center justify-center overflow-hidden transition-all duration-500 ${
                  fsVideoReady ? 'opacity-100' : 'opacity-0'
                } ${
                  fsAspectMode === '1:1'
                    ? 'aspect-square h-full max-w-full'
                    : fsAspectMode === '16:9'
                      ? 'aspect-video w-full max-h-full'
                      : 'w-full h-full'
                }`}
              >
                <iframe
                  ref={fsIframeRef}
                  src={resolvedStream?.url || activeFullscreenUrl}
                  title={`${selectedItem.title} Fullscreen Player`}
                  onLoad={() => {
                    setFsVideoReady(true);
                    setFsBackdropStage('playing');
                    fsIframeRef.current?.contentWindow?.postMessage(
                      JSON.stringify({ event: 'listening' }),
                      '*'
                    );
                  }}
                  allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share; fullscreen"
                  referrerPolicy="strict-origin-when-cross-origin"
                  allowFullScreen
                  className="w-full h-full border-0 bg-transparent"
                />
              </div>
            ) : null}
          </div>

          {/* Smooth Frosted Glass Scrim While Resolving / Switching Movies or Episodes */}
          <div
            className={`absolute inset-0 z-20 pointer-events-none backdrop-blur-2xl bg-black/30 transition-opacity duration-700 ${
              frostedTransition ||
              ((resolvedStream?.loading ||
                (detailLoading && !activeFullscreenUrl) ||
                Boolean(resolvedStream?.url || activeFullscreenUrl)) &&
                !fsVideoReady &&
                fsBackdropStage === 'frosted')
                ? 'opacity-100'
                : 'opacity-0'
            }`}
          />

          {/* Corner Vignettes + Top-Left "You're watching" Split Title/Info + Bottom-Right ParadiseTV Logo (Revealed Simultaneously From Below Frosted Glass) */}
          {(() => {
            const cleanMeta = formatCleanMediaTitle(selectedItem.title, selectedItem.year);
            const titleLines = splitMediaTitleLines(cleanMeta.title);
            const isSeries = selectedItem.mediaType === 'tvshows' && episodes.length > 0;
            const epIdx = isSeries ? episodes.findIndex((ep) => ep._id === activeEpisodeId) : -1;
            const safeEpIdx = epIdx >= 0 ? epIdx : 0;
            const activeEp = isSeries ? episodes[safeEpIdx] : null;
            const epLabel = activeEp
              ? `S${currentSeason} · E${safeEpIdx + 1}${activeEp.title ? ` — ${activeEp.title}` : ''}`
              : null;
            const infoVisible = (fsTitleOverlayVisible || !fsVideoReady) && fsOverlayFrostedIn;
            const logoVisible = (fsLogoOverlayVisible || !fsVideoReady) && fsOverlayFrostedIn;
            const anyCornerVisible = fsTitleOverlayVisible || fsLogoOverlayVisible || !fsVideoReady;

            return (
              <div
                aria-hidden="true"
                className={`absolute inset-0 z-[25] pointer-events-none transition-opacity duration-700 ${
                  anyCornerVisible ? 'opacity-100' : 'opacity-0'
                }`}
              >
                {/* Top-left radial vignette so top-left text never sits raw over bright video */}
                <div
                  className={`absolute inset-0 transition-opacity duration-700 ${
                    infoVisible ? 'opacity-100' : 'opacity-0'
                  }`}
                  style={{
                    background:
                      'radial-gradient(ellipse 75% 65% at 0% 0%, rgba(0,0,0,0.88) 0%, rgba(0,0,0,0.52) 42%, rgba(0,0,0,0.14) 68%, rgba(0,0,0,0) 90%)',
                  }}
                />
                {/* Bottom-right radial vignette for ParadiseTV logo */}
                <div
                  className={`absolute inset-0 transition-opacity duration-700 ${
                    logoVisible ? 'opacity-100' : 'opacity-0'
                  }`}
                  style={{
                    background:
                      'radial-gradient(ellipse 68% 58% at 100% 100%, rgba(0,0,0,0.88) 0%, rgba(0,0,0,0.5) 42%, rgba(0,0,0,0.14) 68%, rgba(0,0,0,0) 90%)',
                  }}
                />

                {/* Top-Left Title & Metadata Overlay */}
                <div
                  data-testid="paradise-tv-lower-third"
                  className={`absolute top-7 left-8 sm:top-9 sm:left-10 max-w-[68%] flex flex-col items-start text-left transition-all duration-700 ease-out ${
                    infoVisible
                      ? 'opacity-100 blur-0 translate-y-0 scale-100'
                      : 'opacity-0 blur-md -translate-y-2 scale-[0.98]'
                  }`}
                >
                  <div className="text-xs sm:text-sm font-ud-bold uppercase tracking-[0.22em] text-white/80 mb-1.5 drop-shadow-[0_1px_6px_rgba(0,0,0,0.9)]">
                    You&rsquo;re watching
                  </div>
                  <h2 className="font-ud-bold font-bold text-white text-3xl sm:text-5xl leading-[1.02] tracking-[-0.03em] drop-shadow-[0_3px_16px_rgba(0,0,0,0.92)]">
                    {titleLines.mainLine}
                  </h2>
                  {titleLines.subLine && (
                    <div className="mt-0.5 font-ud-semibold text-white/90 text-lg sm:text-2xl leading-snug tracking-[-0.01em] drop-shadow-[0_2px_10px_rgba(0,0,0,0.9)]">
                      {titleLines.subLine}
                    </div>
                  )}
                  <div className="mt-1.5 flex flex-wrap items-center gap-x-2.5 gap-y-0.5 text-xs sm:text-sm font-ud-medium text-white/75 drop-shadow-[0_2px_8px_rgba(0,0,0,0.9)]">
                    {cleanMeta.year && <span>{cleanMeta.year}</span>}
                    {cleanMeta.year && epLabel && <span className="text-white/45">•</span>}
                    {epLabel && (
                      <span data-testid="fullscreen-episode-label" className="text-white/85">
                        {epLabel}
                      </span>
                    )}
                  </div>
                </div>

                {/* Bottom-Right ParadiseTV Logo */}
                <div
                  className={`absolute right-8 sm:right-10 transition-all duration-700 ease-out ${
                    fsControlsVisible || scrubDirection !== 0 ? 'bottom-36' : 'bottom-7'
                  } ${
                    logoVisible
                      ? 'opacity-100 blur-0 translate-y-0 scale-100'
                      : 'opacity-0 blur-md translate-y-2 scale-[0.98]'
                  }`}
                >
                  <img
                    src="/assets/paradise-tv-logo.png"
                    alt="ParadiseTV"
                    data-testid="paradise-tv-logo"
                    className="h-16 sm:h-20 w-auto object-contain select-none drop-shadow-[0_3px_14px_rgba(0,0,0,0.9)]"
                  />
                </div>
              </div>
            );
          })()}

          {/* Flat Dark UserSelectOverlay-Style Media Controls Overlay */}
          {fullscreenPlayerOpen && (
            <div
              className={`absolute inset-x-0 bottom-0 z-30 transition-opacity duration-300 ease-out ${
                fsControlsVisible || scrubDirection !== 0 ? 'opacity-100' : 'opacity-0 pointer-events-none'
              }`}
              onClick={(e) => e.stopPropagation()}
            >
              <div className="w-full bg-[#22242A]/95 border-t border-[#3B3F4A] px-8 py-4 flex flex-col gap-3">
                {/* Row 1: Scrubber + Start - End Time (native HLS/MP4 streams) */}
                {(resolvedStream?.kind === 'hls' || resolvedStream?.kind === 'mp4') && (
                  <div className="flex items-center gap-3">
                    <span className="text-xs font-mono-tabular text-white w-12 text-right shrink-0">
                      {formatPlayerTime(fsCurrentTime)}
                    </span>
                    <input
                      type="range"
                      min={0}
                      max={fsDuration || 100}
                      value={fsCurrentTime}
                      onChange={(e) => {
                        const val = Number(e.target.value);
                        if (hlsVideoRef.current) hlsVideoRef.current.currentTime = val;
                        setFsCurrentTime(val);
                        bumpFsOsd();
                      }}
                      className="flex-1 h-2 bg-white/25 rounded-full appearance-none cursor-pointer accent-white"
                    />
                    <span className="text-xs font-mono-tabular text-white/75 w-12 shrink-0">
                      {formatPlayerTime(fsDuration)}
                    </span>
                  </div>
                )}

                {/* Row 2: Big Flat Nintendo Black Buttons with Clear D-Pad Focus Ring */}
                <div className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2.5">
                    {((selectedItem.mediaType === 'tvshows' && episodes.length > 1) || items.length > 1) && (
                      <button
                        type="button"
                        data-testid="streaming-prev-btn"
                        onClick={() => {
                          setFsFocusedControl('prevEp');
                          void stepEpisode(-1);
                          bumpFsOsd();
                        }}
                        className={`h-11 px-3.5 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                          fsFocusedControl === 'prevEp'
                            ? 'border-2 border-white ring-2 ring-white/70 bg-black'
                            : 'border border-white/25 hover:border-white'
                        }`}
                        aria-label="Previous"
                      >
                        <SkipBack className="w-5 h-5" />
                      </button>
                    )}

                    <button
                      type="button"
                      data-testid="streaming-rw-btn"
                      onPointerDown={() => {
                        setFsFocusedControl('rw');
                        if (hlsVideoRef.current) {
                          startCassetteScrub(-1);
                        } else if (fsIframeRef.current?.contentWindow) {
                          const nextT = Math.max(0, fsCurrentTime - 10);
                          setFsCurrentTime(nextT);
                          fsIframeRef.current.contentWindow.postMessage(
                            JSON.stringify({ event: 'command', func: 'seekTo', args: [nextT, true] }),
                            '*'
                          );
                        }
                        bumpFsOsd();
                      }}
                      onPointerUp={stopCassetteScrub}
                      onPointerLeave={stopCassetteScrub}
                      onPointerCancel={stopCassetteScrub}
                      className={`h-11 px-4 rounded-lg flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                        fsFocusedControl === 'rw' && scrubDirection !== -1 ? 'ring-2 ring-white/70' : ''
                      }`}
                      style={{
                        backgroundColor: scrubDirection === -1 ? netflixRed : '#111216',
                        border:
                          scrubDirection === -1 || fsFocusedControl === 'rw'
                            ? '2px solid #FFFFFF'
                            : '1.5px solid rgba(255,255,255,0.25)',
                      }}
                      aria-label="Cassette Rewind (L2)"
                    >
                      <Rewind className="w-5 h-5" />
                    </button>

                    <button
                      type="button"
                      data-testid="streaming-play-pause-btn"
                      onClick={() => {
                        setFsFocusedControl('playPause');
                        toggleFsPlayPause();
                        bumpFsOsd();
                      }}
                      className={`h-11 w-16 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none hover:bg-black transition ${
                        fsFocusedControl === 'playPause'
                          ? 'border-2 border-white ring-2 ring-white/75'
                          : 'border border-white/40'
                      }`}
                      aria-label={fsPlaying ? 'Pause' : 'Play'}
                    >
                      {fsPlaying ? <Pause className="w-5 h-5" /> : <Play className="w-5 h-5 fill-current" />}
                    </button>

                    <button
                      type="button"
                      data-testid="streaming-ff-btn"
                      onPointerDown={() => {
                        setFsFocusedControl('ff');
                        if (hlsVideoRef.current) {
                          startCassetteScrub(1);
                        } else if (fsIframeRef.current?.contentWindow) {
                          const nextT = Math.max(0, fsCurrentTime + 10);
                          setFsCurrentTime(nextT);
                          fsIframeRef.current.contentWindow.postMessage(
                            JSON.stringify({ event: 'command', func: 'seekTo', args: [nextT, true] }),
                            '*'
                          );
                        }
                        bumpFsOsd();
                      }}
                      onPointerUp={stopCassetteScrub}
                      onPointerLeave={stopCassetteScrub}
                      onPointerCancel={stopCassetteScrub}
                      className={`h-11 px-4 rounded-lg flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                        fsFocusedControl === 'ff' && scrubDirection !== 1 ? 'ring-2 ring-white/70' : ''
                      }`}
                      style={{
                        backgroundColor: scrubDirection === 1 ? netflixRed : '#111216',
                        border:
                          scrubDirection === 1 || fsFocusedControl === 'ff'
                            ? '2px solid #FFFFFF'
                            : '1.5px solid rgba(255,255,255,0.25)',
                      }}
                      aria-label="Cassette Fast Forward (R2)"
                    >
                      <FastForward className="w-5 h-5" />
                    </button>

                    {((selectedItem.mediaType === 'tvshows' && episodes.length > 1) || items.length > 1) && (
                      <button
                        type="button"
                        data-testid="streaming-next-btn"
                        onClick={() => {
                          setFsFocusedControl('nextEp');
                          void stepEpisode(1);
                          bumpFsOsd();
                        }}
                        className={`h-11 px-3.5 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                          fsFocusedControl === 'nextEp'
                            ? 'border-2 border-white ring-2 ring-white/70 bg-black'
                            : 'border border-white/25 hover:border-white'
                        }`}
                        aria-label="Next"
                      >
                        <SkipForward className="w-5 h-5" />
                      </button>
                    )}

                    <span className="text-xs font-ud-semibold text-white/85 truncate max-w-[220px] ml-1">
                      {formatCleanMediaTitle(selectedItem.title, selectedItem.year).title}
                    </span>
                  </div>

                  {/* Single In-Place Cycling Aspect Ratio Icon (No Text) */}
                  <button
                    type="button"
                    data-testid="streaming-aspect-toggle"
                    onClick={() => {
                      setFsFocusedControl('aspect');
                      cycleAspectMode();
                      bumpFsOsd();
                    }}
                    className={`h-11 w-11 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none shrink-0 transition ${
                      fsFocusedControl === 'aspect'
                        ? 'border-2 border-white ring-2 ring-white/70 bg-black'
                        : 'border border-white/25 hover:border-white'
                    }`}
                    aria-label="Cycle Aspect Ratio"
                    title={fsAspectMode}
                  >
                    {fsAspectMode === '16:9' ? (
                      <RectangleHorizontal className="w-5 h-5" />
                    ) : fsAspectMode === '1:1' ? (
                      <Square className="w-5 h-5" />
                    ) : fsAspectMode === 'fill' ? (
                      <Maximize className="w-5 h-5" />
                    ) : (
                      <Minimize className="w-5 h-5" />
                    )}
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
