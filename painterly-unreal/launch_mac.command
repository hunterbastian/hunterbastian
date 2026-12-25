#!/bin/bash
# Launches Painterly Cliffs in the newest Unreal Engine 5 on this Mac.
#   bash launch_mac.command             build it the first time, then open it
#   bash launch_mac.command --rebuild   build it again (after changing the shaders or the script)
#   bash launch_mac.command --check     only show what it found; changes nothing
# Optional: UE_ROOT=/path/to/UE_5.x if Unreal is somewhere unusual, PROJECT_DIR=/path for the project.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-$HOME/UnrealProjects/PainterlyCliffs}"
PROJECT="$PROJECT_DIR/PainterlyCliffs.uproject"
LEVEL_FILE="$PROJECT_DIR/Content/PainterlyCliffs/PainterlyCliffs.umap"
BUILD_LOG="$PROJECT_DIR/painterly_build.log"
MODE="${1:-}"
die() { printf '\n%s\n' "$*" >&2; exit 1; }

case "$MODE" in ""|--rebuild|--check) ;; *) die "Unknown option: $MODE" ;; esac
case "$PROJECT_DIR" in *" "*) die "Unreal can't take a startup script from a path with spaces. Set PROJECT_DIR to one without." ;; esac

# --- Find the newest Unreal Engine 5 ---
if [ -z "${UE_ROOT:-}" ]; then
  UE_ROOT="$(find "/Users/Shared/Epic Games" -maxdepth 1 -type d -name 'UE_5.*' 2>/dev/null | sort -V | tail -1 || true)"
fi
EDITOR="$UE_ROOT/Engine/Binaries/Mac/UnrealEditor.app/Contents/MacOS/UnrealEditor"
[ -n "$UE_ROOT" ] && [ -x "$EDITOR" ] || die "Unreal Engine 5 isn't installed where I looked (/Users/Shared/Epic Games).
Install the newest version from the Epic Games Launcher: Unreal Engine > Library > + > Install.
If it's somewhere else, run:  UE_ROOT=/path/to/UE_5.x bash \"$0\""
VERSION="$(basename "$UE_ROOT" | sed 's/^UE_//')"
TEMPLATE="$UE_ROOT/Templates/TP_ThirdPersonBP"

echo "Unreal Engine: $VERSION  ($UE_ROOT)"
echo "Project:       $PROJECT_DIR"
[ -d "$TEMPLATE" ] && echo "Character:     Third Person template" || echo "Character:     none (template not installed), so you'll fly instead of walk"
[ "$MODE" = "--check" ] && exit 0

# --- Create the project once ---
if [ ! -f "$PROJECT" ]; then
  [ ! -e "$PROJECT_DIR" ] || die "$PROJECT_DIR already exists but isn't this project. Move it, or set PROJECT_DIR."
  echo "Creating the project..."
  mkdir -p "$(dirname "$PROJECT_DIR")"
  NEW="$PROJECT_DIR.partial"
  rm -rf "$NEW"; mkdir "$NEW"
  if [ -d "$TEMPLATE" ]; then
    cp -R "$TEMPLATE/." "$NEW/"
    # The character meshes and input live in shared packs that the template names in TemplateDefs.ini.
    DEFS="$NEW/Config/TemplateDefs.ini"
    if [ -f "$DEFS" ]; then
      for PACK in $(grep -o 'MountName="[^"]*"' "$DEFS" | cut -d'"' -f2 | sort -u); do
        SOURCE="$(find "$UE_ROOT/Templates/TemplateResources" -maxdepth 3 -type d -path "*/$PACK/Content" 2>/dev/null | sort | head -1 || true)"
        if [ -n "$SOURCE" ]; then mkdir -p "$NEW/Content/$PACK"; cp -R "$SOURCE/." "$NEW/Content/$PACK/"
        else echo "  Note: shared pack '$PACK' wasn't found, so the character may look wrong."; fi
      done
      rm -f "$DEFS"
    fi
    OLD="$(find "$NEW" -maxdepth 1 -name '*.uproject' | head -1)"
    [ -z "$OLD" ] || mv "$OLD" "$NEW/PainterlyCliffs.uproject"
  fi
  # Unreal ships its own Python; use it so nothing else has to be installed.
  UE_PYTHON="$(find "$UE_ROOT/Engine/Binaries/ThirdParty/Python3/Mac/bin" -name 'python3*' ! -name '*config*' 2>/dev/null | sort | head -1 || true)"
  [ -n "$UE_PYTHON" ] || UE_PYTHON="$(command -v python3 || true)"
  [ -n "$UE_PYTHON" ] || die "Couldn't find the Python that comes with Unreal in $UE_ROOT."
  "$UE_PYTHON" - "$NEW/PainterlyCliffs.uproject" "$VERSION" <<'PY'
import json, os, sys
path, version = sys.argv[1:3]
project = {"FileVersion": 3, "Category": "", "Description": ""}
if os.path.exists(path):
    with open(path, encoding="utf-8-sig") as f:
        project = json.load(f)
project["EngineAssociation"] = version
plugins = project.setdefault("Plugins", [])
for name in ("PythonScriptPlugin", "EditorScriptingUtilities"):
    entry = next((p for p in plugins if p.get("Name") == name), None)
    if entry is None:
        plugins.append({"Name": name, "Enabled": True})
    else:
        entry["Enabled"] = True
with open(path, "w", encoding="utf-8") as f:
    json.dump(project, f, indent=2)
PY
  mv "$NEW" "$PROJECT_DIR"
fi

# --- Build the level (Unreal closes itself after a startup script) ---
if [ ! -f "$LEVEL_FILE" ] || [ "$MODE" = "--rebuild" ]; then
  mkdir -p "$PROJECT_DIR/PainterlyBuild"
  cp -R "$HERE/build_painterly_cliffs.py" "$HERE/painterly_cliffs.glb" "$HERE/shaders" "$PROJECT_DIR/PainterlyBuild/"
  rm -f "$BUILD_LOG"
  echo "Building the scene. Unreal will open, work for a while, then close. The first run compiles shaders, so it can be slow."
  "$EDITOR" "$PROJECT" -ExecutePythonScript="$PROJECT_DIR/PainterlyBuild/build_painterly_cliffs.py" -abslog="$BUILD_LOG" >/dev/null 2>&1 || true
  if ! grep -q "Painterly Cliffs is ready" "$BUILD_LOG" 2>/dev/null; then
    echo; echo "The build didn't finish. What Unreal reported:"
    grep -E "LogPython: Error|Error:|Fatal" "$BUILD_LOG" 2>/dev/null | tail -25 || true
    die "Full log: $BUILD_LOG"
  fi
  if grep -E "Failed to compile Material|Painterly Cliffs:" "$BUILD_LOG"; then echo "Built, with the warnings above."; fi
fi

# --- Open it ---
echo "Opening Painterly Cliffs. When it has loaded, press Play."
nohup "$EDITOR" "$PROJECT" /Game/PainterlyCliffs/PainterlyCliffs >/dev/null 2>&1 &
