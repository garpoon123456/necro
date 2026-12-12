# Environment — research (2026-11-29)
Engine: Godot 4.7.2 (GDScript), 2D, Windows 11 (no WSL distro, no admin symlinks), GTX 1050 Ti.
Claude Code runs inside the desktop app: no `claude` CLI on PATH.

## Findings
- Godot 4.7.2 stable (2026-08-18) — winget `GodotEngine.GodotEngine` 4.7.2. Without admin rights winget
  cannot create the `godot` alias (symlink) → `godot.cmd` shim next to the exe calls the console build.
- Export templates 4.7.2: `Godot_v4.7.2-stable_export_templates.tpz` (1.28 GB) from GitHub releases,
  unpacked into `%APPDATA%\Godot\export_templates\4.7.2.stable` (Windows path, not ~/Library).
- godot-ai v4.4.2 (2026-11-16, MIT): the addon is **godot-ai-v4-plugin.zip** (325 files, "Godot AI").
  `godot-ai-plugin.zip` of the same release is only the v3→v4 migration plugin — wrong package.
  Requires Godot 4.7+, uv, Python ≥3.11 <3.15 (we have 3.13). Server via
  `uvx … --from godot-ai==4.4.2 godot-ai attach --port 8000 --ws-port 9500`.
- Configure for Claude Code: uses `claude mcp add --scope user` if the CLI exists, otherwise a JSON
  fallback writes `mcpServers.godot-ai` into `~/.claude.json` (clients/claude_code.gd, #463).
- Telemetry is on by default; `GODOT_AI_DISABLE_TELEMETRY=true` in the editor's environment adds
  `--disable-telemetry` to the attach entry. We launch the editor with it.
- uv 0.13.10 via winget. gdtoolkit 4.5.0 via `uv tool install "gdtoolkit==4.*"` (gdlint, gdformat).
- GUT 9.7.1 (2026-07-10; 9.7.x = Godot 4.7) — `addons/gut` from the tag archive; CLI run verified, exit 0.
- No official GDScript plugin for Claude Code found (search 2026-11-29). LSP lives in the open editor (tcp 6005).
- Coding-Solo/godot-mcp (npx) is the editor-less alternative; not needed — godot-ai covers run, logs, screenshots.
- envcheck.py and some gate checks are macOS-oriented (brew, ~/Library template path, `test`/`grep`):
  Git for Windows `usr\bin` on PATH gives `test`/`grep`/`ls`; brew and the ~/Library path are false negatives.

## What this changes
- Installed: Godot 4.7.2 + templates, uv, gdtoolkit, GUT 9.7.1, godot-ai 4.4.2 addon.
- Not installed now (recommended by envcheck, needed later): ffmpeg (trailer, phase 10), ImageMagick, yt-dlp, gh, Node.
- Human step: one click "Configure" for Claude Code in the Godot AI dock, then a new Claude Code session.

## Sources
- https://godotengine.org/download/windows/ ; winget show GodotEngine.GodotEngine (4.7.2)
- https://github.com/godotengine/godot/releases/tag/4.7.2-stable
- https://api.github.com/repos/hi-godot/godot-ai/releases/latest (v4.4.2, 2026-11-16)
- https://github.com/hi-godot/godot-ai/blob/main/docs/client-configuration.md
- https://github.com/bitwes/Gut/releases (9.7.0 "Compatibility changes for Godot 4.7", 9.7.1)
