#!/usr/bin/env bash
set -euo pipefail

APP=com.github.wwmm.easyeffects

# Easy Effects keeps its settings in a KConfig file inside the flatpak's config
# dir, so write them with the runtime's own kwriteconfig6. It rewrites that file
# on exit, which is why it has to be stopped first.
easyeffects_config() {
  flatpak run --command=kwriteconfig6 "$APP" --file easyeffects/db/easyeffectsrc --group Window "$@"
}

echo "==> Stopping Easy Effects so it doesn't overwrite the settings..."
flatpak run "$APP" --quit 2>/dev/null || true
sleep 2

echo "==> Using the flat output preset on outputs without an autoload rule (headphones, HDMI, Bluetooth)..."
easyeffects_config --key outputAutoloadingUsesFallback --type bool true
easyeffects_config --key outputAutoloadingFallbackPreset flat

echo "==> Starting Easy Effects in the background and loading the mic preset..."
setsid -f flatpak run "$APP" --service-mode --hide-window >/dev/null 2>&1
sleep 5
flatpak run "$APP" --load-preset mic-cleanup

echo "==> Done! The speaker preset loads by itself whenever the built-in speakers are the output."
