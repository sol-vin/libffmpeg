# Workspace Rules — `libffmpeg` (`Z:\libffmpeg`)

- Always access this repository via canonical `Z:\libffmpeg` paths (`file:///Z:/libffmpeg/...`), never `C:\Users\sol.vin\github\libffmpeg`.
- Prebuilt static archives (`rsrc/<target>/`) are built strictly in LGPLv2.1 configuration (`--disable-gpl --disable-nonfree`) via `scripts/build_static.{sh,ps1}` and resolved automatically on `shards install` via `scripts/postinstall.cr`.
