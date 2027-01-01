#!/bin/zsh
# build.sh INNOEXTRACT_WORK_DIR [VERSION] -> out/Arcanum Setup.app and its zip
set -e
cd ${0:h}; X=${1:?folder where build_innoextract.sh worked}; V=${2:-1.0}
A="out/Arcanum Setup.app"; rm -rf out; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources/licenses"
swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macosx12.0 Core.swift App.swift -o "$A/Contents/MacOS/arcanum-setup"
cp $X/innoextract "$A/Contents/Resources/"
cp $X/innoextract-src/LICENSE "$A/Contents/Resources/licenses/innoextract.txt"
cp $X/boost-1.93.0/LICENSE_1_0.txt "$A/Contents/Resources/licenses/boost.txt"
cp $X/xz-5.8.5/COPYING.0BSD "$A/Contents/Resources/licenses/liblzma.txt"
cp ../../macos/arcanum-ce.icns "$A/Contents/Resources/icon.icns"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.lu4nik.arcanum-setup</string>
<key>CFBundleName</key><string>Arcanum Setup</string>
<key>CFBundleExecutable</key><string>arcanum-setup</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$V</string>
<key>CFBundleVersion</key><string>$V</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>uk</string></array>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force -s - "$A/Contents/Resources/innoextract"; codesign --force -s - "$A"; codesign --verify --deep --strict "$A"
ditto -c -k --keepParent "$A" "out/arcanum-setup-macos-$V.zip"; ls -la out
