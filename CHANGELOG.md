# Changelog — BellanoirBeamAimFix

## 1.0.1

- Engage `HommingStrength` boost earlier during the 3D aiming phase
  (`StartHomming=true` and `MaintainHorizontal=false`, with fallback to
  `BeamActing=true`) to eliminate the sudden pitch snap on the first firing
  frame.
- Fix log spam when multiple Bellanoir / Bellanoir Libero cast simultaneously,
  and fix `logOnce` error deduplication and error message reporting.
- Remove unused empty post-hook callback, avoid per-tick closure allocations
  and redundant validity checks, and harden preload/retry logic with
  `StaticFindObject`, retry cap, and `ExecuteInGameThread` guard.
- Update documentation with verified dual-side root cause details, author
  metadata (`AuraFlowZ(AlayLm)`), and workshop thumbnail.

## 1.0.0 (public release)

- First public release.
- Fixes Bellanoir / Bellanoir Libero laser skills (Warp Beam / straight
  variant) not tilting toward aerial targets: raises the skill's aim
  interpolation speed (`HommingStrength`) only while the beams are firing.
- Client-side only; works against vanilla dedicated servers.
- Minimal runtime surface (reflected bool reads + one DoubleProperty write)
  for maximum stability on UE4SS.

## Internal (pre-release history)

- Internal dev builds (numbered 2.0.x-2.1.x prior to resetting to 1.0.0 for
  public release): instrumented live casts on both client and dedicated server;
  ruled out lock-on issues, flag desyncs and rotation fights; identified the
  slow aim interpolation as the root cause; mapped this UE4SS build's
  marshaling crash cases (string/table parameters and some struct reads are
  banned); found the dedicated-server install optional.
