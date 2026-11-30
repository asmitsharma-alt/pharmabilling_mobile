#!/bin/sh
set -eu

# SwiftPM links the ML Kit binaries. The plugin ships the Latin OCR data
# separately, so copy that bundle into Runner before the app is signed.
plugin_path=$(/usr/bin/ruby -rjson -e '
  plugins = JSON.parse(File.read(ARGV.fetch(0))).fetch("plugins").fetch("ios")
  puts plugins.find { |plugin| plugin["name"] == "google_mlkit_text_recognition" }.fetch("path")
' "$SRCROOT/../.flutter-plugins-dependencies")

bundle=LatinOCRResources.bundle
source="$plugin_path/ios/google_mlkit_text_recognition/Sources/google_mlkit_text_recognition/$bundle"
if [ ! -d "$source" ]; then
  echo "error: Could not find ML Kit Latin OCR resources in $plugin_path" >&2
  exit 1
fi
/usr/bin/ditto "$source" "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/$bundle"
