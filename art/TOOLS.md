# Art toolchain — what ran, what did not

## Open Design (AGENTS §B7)

**Status: Plan A — connected (2026-12-09).**  The Open Design daemon runs locally and its
stdio MCP server is registered in the agent session as `open-design` (22 tools).  See
"Open Design daemon & MCP" below for how it is started and wired.  No image provider has
been configured yet, so Stage 3 concept images still need one (ask the human; never commit
a key).

Until `art/od/` exists, review also happens through the generated previews:

* `art/preview/contact_sheet.png` — every sheet, labelled, at a readable zoom.
* `art/preview/sheets/<id>_xN.png` — one file per sheet with all animation strips.
* `art/preview/readability_1x.png` — items at true 1× and at ×8 on `#0B0C10`.
* `art/preview/in_scene.png` — the 320×180 composite from `data/layout.json` at ×4
  (1280×720), i.e. the "does this look like a laundromat" check.
* `art/preview/hud.png` — the HUD strip assembled.

The art bible (`art/DESIGN.md`) is already written as a design-system document and can be
registered with the daemon without rewriting it.

### Open Design daemon & MCP

| Piece | Value |
|---|---|
| Daemon | container `open-design`, image `ghcr.io/nexu-io/od:latest` (reports 0.27.2) |
| Endpoint | `http://127.0.0.1:7456` — host networking, bound to loopback only (`OD_BIND_HOST=127.0.0.1`) |
| Data | named volume `open_design_data` → `/app/.od` (survives `docker rm`) |
| MCP server | `docker exec -i open-design node apps/daemon/dist/cli.js mcp --daemon-url http://127.0.0.1:7456` |
| Registered in | `~/.config/opencode/opencode.json` → `mcp["open-design"]` (type `local`) |

Start / restart:

```bash
docker start open-design            # or the full `docker run` below if the container is gone
curl -s http://127.0.0.1:7456/api/health
```

```bash
docker run -d --name open-design --network host --read-only --tmpfs /tmp \
  --security-opt no-new-privileges:true --memory 512m --pids-limit 256 \
  --restart unless-stopped \
  -e OD_PORT=7456 -e OD_WEB_PORT=7456 -e OD_BIND_HOST=127.0.0.1 \
  -e NODE_ENV=production -e NODE_OPTIONS=--max-old-space-size=320 \
  -v open_design_data:/app/.od ghcr.io/nexu-io/od:latest
```

Why host networking instead of the bridge mapping: the stdio MCP server does **not** send
`Authorization`, and the daemon only exempts loopback peers from `OD_API_TOKEN`.  With host
networking the MCP calls arrive as `127.0.0.1` and are exempt, so no token is needed and no
auth is disabled.  Nothing is exposed beyond loopback.

The `od` on `PATH` is GNU coreutils, not Open Design — always drive the CLI through
`docker exec`.  The host does not have the repo cloned for CLI use; the source checkout at
`/tmp/opencode/open-design` was only used to read the CLI/MCP contracts.

**Live MCP tool list** (authoritative for this session, AGENTS §B7.2-3):

`collect_brief` · `confirm_brief` · `list_projects` · `get_active_context` · `get_artifact` ·
`get_project` · `get_file` · `search_files` · `list_files` · `create_artifact` · `write_file` ·
`delete_file` · `delete_project` · `create_project` · `list_skills` · `list_plugins` ·
`start_vela_login` · `get_vela_login_status` · `start_run` · `get_run` · `cancel_run` ·
`list_agents`

Resources: `od://focus/active` (active project/file) and `od://design-systems/<id>/DESIGN.md`
(bundled design systems, e.g. `agentic`).  Smoke test passed: `create_project` →
`write_file` → `get_file` → `delete_project` round-trip.

Remaining before G1: register `art/DESIGN.md` as a design system and export the style board
to `art/od/style_board.html`.


## In-repo tools (authoritative for pixels)

| tool | role |
|---|---|
| `tools/fetch_sources.py` | downloads the three CC0 packs, verifies archive SHA-256, extracts the exact tiles/planets, writes `art/sources/SOURCES.json` and `LICENSE.txt`. `--verify` checks every pin without network. |
| `tools/pxlib.py` | palette-strict canvas (raises on off-palette colours), primitives, `shade_sphere`, `outline` (sel-out), dither, pattern masks, mask morphology (`clean_mask`), source adaptation (`source_to_canvas`, `source_pattern_mask`), 5×7 font, `Sheet`/`Registry`. |
| `tools/make_art.py` | imports every builder in `art/src/`, validates ids against `art/contract.py`, writes PNG+JSON, records hashes. `--check` compares committed pixels against a fresh build; `--only <family>` builds one family. |
| `tools/lint_sprites.py` | AGENTS §B9 rules 1–9, contract validation, manifest coverage, hash freshness. Non-zero on failure. |
| `tools/preview.py` | builds the previews listed above, including the layout composite. |
| `tools/pixelize.py` | reference-only quantiser: image → palette at a target size (never writes to `assets/sprites/`). |

## Build commands

```bash
python3 tools/fetch_sources.py --verify      # pins + licence evidence
python3 tools/make_art.py                    # all 29 sheets -> assets/sprites/
python3 tools/make_art.py --check            # reproducibility gate
python3 tools/lint_sprites.py                # AGENTS B9 gate
python3 tools/preview.py                     # contact sheet + scene composite
export XDG_DATA_HOME="$PWD/.work/xdg/data" XDG_CACHE_HOME="$PWD/.work/xdg/cache" \
       XDG_CONFIG_HOME="$PWD/.work/xdg/config"
godot --headless --path . --import           # .import sidecars
```

## 2026-12-09 — `fx_meteor`

The meteor hazard body (`art/src/fx.py` → `fx_meteor`, 32×44, 4 frames) was authored with
`pxlib` because at the time the Open Design MCP was not exposed to the agent session (only
the Unity/Godot MCPs were registered). Review used `art/preview/sheets/fx_meteor_x6.png` and
a Godot capture; see `docs/DECISIONS.md` D064.  The MCP was wired up later the same day
(D065); the pixels stay with `pxlib`, which remains authoritative (AGENTS §B7.3).

## Notes

* The archives are *not* committed; the extracted sources are, so the build works offline.
* Every builder is deterministic: no wall-clock, no unseeded randomness.  The only PRNG is
  `pxlib._Lcg`, seeded per use.
* `art/src/` holds one builder per family: `items.py`, `washer.py`, `env.py`, `pip.py`,
  `fx.py`, `ui.py`.
* Godot import settings used for the sidecars: lossless compression, mipmaps off, filter
  inherited from the project default (Nearest).
