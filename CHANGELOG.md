# Changelog

## Phase 10 candidate

- Distinguished history span, observed interval coverage and valid discharge. Added partial Drain results, minute-aware durations and a lightweight Data page.
- Corrected the Day/Night window and units. Removed the unlabelled histogram bucket index.
- Moved the plot and inspection cursor clear of the bezel, aligned the axes to the sample transform, and enlarged the Overview runtime digits.
- Preserved Phase 9 forecast weights, storage and sampling behavior. Signed the Instinct 2 candidate for physical follow-up.

## Phase 9 candidate

- Added disjoint adaptive forecast windows, consistent current-cycle cache checks, fitted short-history plots and rounded forecast detail.

## Phase 8 candidate

- Stabilized constrained storage reads and replaced plotting arrays with a bounded packed buffer.

## 0.6 RC — 2026-12-13

- Rebuilt Learning, Normal, and Charging as exclusive layouts; removed the normal-mode bar and rows from Learning.
- Added native-font measurement and semioctagonal safe bands for headers, graph, details and settings.
- Redesigned History, Drain, Forecast, details and the two-row glance for clearer hierarchy.
- Added simulator font-height and state-selection regression checks. Physical visual acceptance remains pending.

## 0.5 RC — 2026-12-13

- Addressed the physical Instinct 2 Solar out-of-memory startup path with an immediate summary-first Overview and page-specific history and analytics loading.
- Reduced analytics heap use, released inactive page data, improved circular-display safe areas, and replaced unexplained glance placeholders.
- Added signed diagnostic checkpoints, debug metadata, and targeted fresh-install and maximum-history simulator fixtures.
- Physical confirmation of stability, memory headroom, layout, and battery overhead remains pending.

## 0.4.0 RC — 2026-12-13

- Added four native Instinct 2 pages, detail views, glance, on-watch settings, and charging and learning presentations.
- Added bounded history analytics, runtime estimates, confidence labels, activity completion markers, and contextual insights.
- Added offline background sampling, bounded versioned storage, recharge handling, and a foreground observation inbox.
- Hardened manual reset through a background request and limited inbox merging to eight observations per callback.
- Added signed device and IQ package build scripts, synthetic SDK tests, and public technical documentation.

This candidate is not hardware validated. Device layout, callback reliability, watch memory and storage use, and battery overhead require physical testing before public release.
