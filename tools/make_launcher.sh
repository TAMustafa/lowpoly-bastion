#!/bin/zsh
# Builds "Lowpoly Bastion.app", a double-clickable launcher that starts the game from this project
# folder with the installed Godot. Also (re)builds icon.icns from icon.png.
# Usage: tools/make_launcher.sh [destination folder]   (default: ~/Desktop)
# The launcher needs this folder and /Applications/Godot.app to stay where they are; a standalone
# exported .app (no Godot needed) comes with the release build.
set -euo pipefail

PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${1:-$HOME/Desktop}"
APP="$DEST/Lowpoly Bastion.app"
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"

# icon.png -> icon.icns (every size macOS asks for).
SET="$(mktemp -d)/icon.iconset"
mkdir -p "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$PROJECT/icon.png" --out "$SET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) "$PROJECT/icon.png" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o "$PROJECT/icon.icns"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$PROJECT/icon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Lowpoly Bastion</string>
  <key>CFBundleDisplayName</key><string>Lowpoly Bastion</string>
  <key>CFBundleIdentifier</key><string>local.lowpoly-bastion.launcher</string>
  <key>CFBundleExecutable</key><string>launch</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.5</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.strategy-games</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

cat > "$APP/Contents/MacOS/launch" <<LAUNCH
#!/bin/zsh
GODOT="$GODOT"
PROJECT="$PROJECT"
if [[ ! -x "\$GODOT" || ! -f "\$PROJECT/project.godot" ]]; then
  osascript -e 'display alert "Lowpoly Bastion can'"'"'t start" message "It needs /Applications/Godot.app and the game folder at $PROJECT. Rebuild the launcher with tools/make_launcher.sh if either moved."'
  exit 1
fi
exec "\$GODOT" --path "\$PROJECT"
LAUNCH
chmod +x "$APP/Contents/MacOS/launch"
touch "$APP"   # refresh Finder's icon cache for the bundle
echo "Launcher: $APP"
