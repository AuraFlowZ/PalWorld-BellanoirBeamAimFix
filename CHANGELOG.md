# Changelog — BellanoirBeamAimFix

## 1.0.0 (public release)

- First public release.
- Fixes Bellanoir / Bellanoir Libero laser skills (Warp Beam / straight
  variant) not tilting toward aerial targets: raises the skill's aim
  interpolation speed (`HommingStrength`) only while the beams are firing.
- Client-side only; works against vanilla dedicated servers.
- Minimal runtime surface (reflected bool reads + one DoubleProperty write)
  for maximum stability on UE4SS.

## Internal (pre-release history)

- 2.0.x-2.1.x: investigation builds. Instrumented live casts on both client
  and dedicated server; ruled out lock-on issues, flag desyncs and rotation
  fights; identified the slow aim interpolation as the root cause; mapped
  this UE4SS build's marshaling crash cases (string/table parameters and some
  struct reads are banned); found the dedicated-server install optional.
