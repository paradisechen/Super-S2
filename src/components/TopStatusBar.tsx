import { useCallback, useEffect, useRef, useState } from 'react';
import { Wifi, BatteryFull, BatteryMedium, BatteryLow, BatteryCharging, Zap } from 'lucide-react';
import type { AdaptivePalette, FocusZone, GameItem, SkylineConfig, UserProfile } from '../types/skyline';
import type { Switch2LayoutMetrics } from '../utils/rp5Layout';
import { UiKitAvatar } from './UiKitAvatar';

interface BatteryManagerLike extends EventTarget {
  level: number;
  charging: boolean;
}

interface TopStatusBarProps {
  metrics: Switch2LayoutMetrics;
  palette: AdaptivePalette;
  config: SkylineConfig;
  activeUser: UserProfile;
  activeGame: GameItem | null;
  focusZone: FocusZone;
  batteryRevealSignal?: number;
  onProfileClick: () => void;
  onStatusClick: () => void;
}

function formatClock(date: Date, format: '12hr' | '24hr'): string {
  const hours = date.getHours();
  const minutes = date.getMinutes().toString().padStart(2, '0');
  if (format === '24hr') {
    return `${hours.toString().padStart(2, '0')}:${minutes}`;
  }
  const period = hours >= 12 ? 'PM' : 'AM';
  const h12 = hours % 12 === 0 ? 12 : hours % 12;
  return `${h12}:${minutes} ${period}`;
}

export function TopStatusBar({
  metrics,
  palette,
  config,
  activeUser,
  focusZone,
  batteryRevealSignal = 0,
  onProfileClick,
  onStatusClick,
}: TopStatusBarProps) {
  const [clockText, setClockText] = useState(() => formatClock(new Date(), config.timeFormat));
  const [batteryPct, setBatteryPct] = useState(86);
  const [isCharging, setIsCharging] = useState(false);
  const [batteryRevealed, setBatteryRevealed] = useState(false);
  const revealTimerRef = useRef<number | null>(null);
  const prevChargingRef = useRef<boolean | null>(null);
  const mountedRevealRef = useRef(false);

  const triggerBatteryReveal = useCallback(() => {
    if (!config.showBatteryPercent) {
      if (revealTimerRef.current !== null) {
        window.clearTimeout(revealTimerRef.current);
        revealTimerRef.current = null;
      }
      setBatteryRevealed(false);
      return;
    }
    setBatteryRevealed(true);
    if (revealTimerRef.current !== null) {
      window.clearTimeout(revealTimerRef.current);
    }
    revealTimerRef.current = window.setTimeout(() => {
      setBatteryRevealed(false);
      revealTimerRef.current = null;
    }, 5000);
  }, [config.showBatteryPercent]);

  useEffect(() => {
    if (!config.showBatteryPercent) {
      if (revealTimerRef.current !== null) {
        window.clearTimeout(revealTimerRef.current);
        revealTimerRef.current = null;
      }
      setBatteryRevealed(false);
    } else {
      triggerBatteryReveal();
    }
    return () => {
      if (revealTimerRef.current !== null) {
        window.clearTimeout(revealTimerRef.current);
        revealTimerRef.current = null;
      }
    };
  }, [config.showBatteryPercent, triggerBatteryReveal]);

  useEffect(() => {
    if (!mountedRevealRef.current) {
      mountedRevealRef.current = true;
      return;
    }
    if (batteryRevealSignal > 0 && config.showBatteryPercent) {
      triggerBatteryReveal();
    }
  }, [batteryRevealSignal, config.showBatteryPercent, triggerBatteryReveal]);

  useEffect(() => {
    let mounted = true;
    let batRef: BatteryManagerLike | null = null;

    const syncBattery = (bat: BatteryManagerLike) => {
      if (!mounted) return;
      const nextPct = Math.max(1, Math.min(100, Math.round((bat.level ?? 0.86) * 100)));
      const nextCharging = Boolean(bat.charging);
      setBatteryPct(nextPct);
      if (prevChargingRef.current !== null && prevChargingRef.current !== nextCharging) {
        triggerBatteryReveal();
      }
      prevChargingRef.current = nextCharging;
      setIsCharging(nextCharging);
    };

    const onChargeChange = () => {
      if (batRef) {
        syncBattery(batRef);
        triggerBatteryReveal();
      }
    };
    const onLevelChange = () => {
      if (batRef) syncBattery(batRef);
    };

    const nav = navigator as Navigator & { getBattery?: () => Promise<BatteryManagerLike> };
    if (typeof nav.getBattery === 'function') {
      nav
        .getBattery()
        .then((bat) => {
          if (!mounted) return;
          batRef = bat;
          prevChargingRef.current = Boolean(bat.charging);
          syncBattery(bat);
          bat.addEventListener('chargingchange', onChargeChange);
          bat.addEventListener('levelchange', onLevelChange);
        })
        .catch(() => {
          // Battery API unavailable
        });
    }

    return () => {
      mounted = false;
      if (batRef) {
        batRef.removeEventListener('chargingchange', onChargeChange);
        batRef.removeEventListener('levelchange', onLevelChange);
      }
    };
  }, [triggerBatteryReveal]);

  useEffect(() => {
    setClockText(formatClock(new Date(), config.timeFormat));
    const timer = window.setInterval(() => {
      setClockText(formatClock(new Date(), config.timeFormat));
    }, 15000);
    return () => window.clearInterval(timer);
  }, [config.timeFormat]);

  const isProfileFocused = focusZone === 'profile';
  const BatteryGlyph = isCharging
    ? BatteryCharging
    : batteryPct >= 75
      ? BatteryFull
      : batteryPct >= 35
        ? BatteryMedium
        : BatteryLow;

  const fontScale = (config.systemFontScalePct || 100) / 100;
  // Match top bar nickname, clock, and battery percentage height to the battery/Wi-Fi icon height
  const iconH = Math.round(metrics.statusIconSize * 1.12);
  const statusTextSize = Math.round(iconH * fontScale);
  const isCriticalLow = batteryPct <= 10;
  const isLowAlert = batteryPct <= 20;
  const batteryColor = isCharging
    ? '#34D399'
    : isCriticalLow
      ? '#EF4444'
      : isLowAlert
        ? '#FACC15'
        : palette.topBarText;
  const batteryIconColor = isCharging
    ? '#34D399'
    : isCriticalLow
      ? '#EF4444'
      : isLowAlert
        ? '#FACC15'
        : palette.topBarIcon;
  const showPctReveal = Boolean(config.showBatteryPercent && batteryRevealed);

  return (
    <header
      className="relative z-30 flex items-center justify-between w-full shrink-0"
      style={{
        paddingLeft: `${metrics.screenMargin}px`,
        paddingRight: `${metrics.screenMargin}px`,
        paddingTop: `${metrics.topBarTopMargin}px`,
      }}
    >
      {/* Left: UI Kit Character Avatar & Enlarged Nickname matching status icon height */}
      <div className="flex items-center gap-3.5 min-w-0">
        <button
          type="button"
          data-testid="profile-button"
          onClick={onProfileClick}
          aria-label={`Switch user (${activeUser.name})`}
          className="relative rounded-full shrink-0 cursor-pointer focus:outline-none transition-transform duration-150 active:scale-95"
          style={{
            width: `${metrics.profileSize}px`,
            height: `${metrics.profileSize}px`,
          }}
        >
          <span
            aria-hidden="true"
            className={`absolute inset-0 rounded-full pointer-events-none transition-opacity duration-150 ${
              isProfileFocused ? 'opacity-100' : 'opacity-0'
            }`}
            style={{
              margin: `-${Math.max(4, Math.round(metrics.borderStroke * 0.65))}px`,
              border: `${Math.max(3, Math.round(metrics.borderStroke * 0.55))}px solid ${palette.dockRingColor}`,
            }}
          />
          <span
            className="block w-full h-full rounded-full overflow-hidden"
            style={{ backgroundColor: palette.cardSurface }}
          >
            <UiKitAvatar
              characterId={activeUser.characterId}
              size={metrics.profileSize}
              roundedClass="rounded-full"
              alt={activeUser.name}
            />
          </span>
        </button>

        <span
          data-testid="active-username"
          className="font-ud-regular leading-none truncate transition-colors duration-200"
          style={{
            color: palette.topBarText,
            fontSize: `${statusTextSize}px`,
          }}
        >
          {activeUser.name}
        </span>
      </div>

      {/* Right: Bare Flat Status Elements matching Wi-Fi / Battery Icon Height */}
      <div
        data-testid="status-pill"
        className="flex items-center"
        style={{
          height: `${metrics.statusPillHeight}px`,
          gap: `${Math.max(10, Math.round(metrics.statusPillPaddingX * 0.6))}px`,
        }}
      >
        <button
          type="button"
          onClick={onStatusClick}
          aria-label="Open SkyLine 3 Theme Settings"
          className="flex items-center transition-opacity duration-150 cursor-pointer hover:opacity-80 active:scale-[0.98] focus:outline-none"
        >
          <span
            data-testid="status-time"
            className="font-ud-regular tabular-nums leading-none tracking-tight whitespace-nowrap transition-colors duration-200"
            style={{
              color: palette.topBarText,
              fontSize: `${statusTextSize}px`,
            }}
          >
            {clockText}
          </span>
        </button>

        <button
          type="button"
          onClick={() => triggerBatteryReveal()}
          aria-label={`Battery ${batteryPct}%${isCharging ? ' Charging' : ''}`}
          className="flex items-center whitespace-nowrap cursor-pointer focus:outline-none hover:opacity-85 transition-opacity"
          data-testid="status-battery"
        >
          <span
            aria-hidden={!showPctReveal}
            className="inline-flex items-center gap-0.5 overflow-hidden font-ud-regular tabular-nums leading-none"
            style={{
              color: batteryColor,
              fontSize: `${statusTextSize}px`,
              maxWidth: showPctReveal ? '92px' : '0px',
              marginRight: showPctReveal ? '6px' : '0px',
              opacity: showPctReveal ? 1 : 0,
              transform: showPctReveal ? 'translateX(0px)' : 'translateX(12px)',
              transition:
                'max-width 380ms cubic-bezier(0.16, 1, 0.3, 1), opacity 260ms ease, transform 380ms cubic-bezier(0.16, 1, 0.3, 1), margin-right 380ms ease',
            }}
          >
            {isCharging && <Zap className="w-3.5 h-3.5 fill-current shrink-0" />}
            <span>{batteryPct}%</span>
          </span>
          <BatteryGlyph
            aria-hidden="true"
            className="transition-colors duration-200 shrink-0"
            style={{
              width: `${Math.round(iconH * 1.1)}px`,
              height: `${iconH}px`,
              color: batteryIconColor,
            }}
            strokeWidth={2}
          />
        </button>

        {config.showWifi && (
          <button
            type="button"
            onClick={onStatusClick}
            aria-label="Wi-Fi Connected — Open Settings"
            className="flex items-center transition-opacity duration-150 cursor-pointer hover:opacity-80 active:scale-[0.98] focus:outline-none"
          >
            <Wifi
              data-testid="status-wifi"
              aria-hidden="true"
              className="transition-colors duration-200"
              style={{
                width: `${iconH}px`,
                height: `${iconH}px`,
                color: palette.topBarIcon,
              }}
              strokeWidth={2}
            />
          </button>
        )}
      </div>
    </header>
  );
}
