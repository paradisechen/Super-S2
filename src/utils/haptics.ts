/**
 * Tactile device vibration helpers for handhelds / Android WebView / mobile browsers.
 * Silently no-ops when navigator.vibrate is unavailable.
 */

function firePattern(pattern: number | number[]): void {
  try {
    if (typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') {
      navigator.vibrate(pattern);
    }
  } catch {
    // Ignore vibration permission / sandbox restrictions
  }
}

/** Crisp tap vibration when entering a top-level section (eShop, NSO, News, Netflix, Album, Settings, Game Page) */
export function vibrateSectionOpen(): void {
  firePattern([18]);
}

/** Tactile bump when hold-to-edit triggers or an overlay/dialog opens (User Select, Game Edit, Sleep, Resume) */
export function vibrateOverlayOpen(): void {
  firePattern([24, 18, 12]);
}

/** Small crisp bump when hold-to-edit / context menu activates */
export function vibrateHoldEdit(): void {
  firePattern([16]);
}
