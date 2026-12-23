#!/bin/sh
# 用 Xcode 里登录的 Apple 账号归档并上传到 App Store Connect（没有 API 密钥时用）
#   BUILD=2 PROFILE=/path/to/RemapperLite_MAS.provisionprofile ./upload-appstore.sh
# 环境变量：PROFILE（必填，Mac App Store 描述文件）；SIGNING_KEYCHAIN + SIGNING_KEYCHAIN_PASS（或 SIGNING_KEYCHAIN_PASS_FILE）可选，同 build-appstore.sh
set -e
cd "$(dirname "$0")"
BUILD=${BUILD:-1}
if [ -n "$SIGNING_KEYCHAIN" ] && [ -f "$SIGNING_KEYCHAIN" ]; then
  [ -n "$SIGNING_KEYCHAIN_PASS_FILE" ] && SIGNING_KEYCHAIN_PASS=$(cat "$SIGNING_KEYCHAIN_PASS_FILE")
  security unlock-keychain -p "$SIGNING_KEYCHAIN_PASS" "$SIGNING_KEYCHAIN"
fi
P=${PROFILE:?要设 PROFILE=描述文件路径}
mkdir -p ~/Library/MobileDevice/Provisioning\ Profiles
cp "$P" ~/Library/MobileDevice/Provisioning\ Profiles/$(security cms -D -i "$P" | plutil -extract UUID raw -).provisionprofile
xcodegen generate -q
T=$(mktemp -d)
xcodebuild -project RemapperLite.xcodeproj -scheme RemapperLite -configuration Release -archivePath $T/a.xcarchive BUILD_NUMBER=$BUILD archive -quiet
cat > $T/opt.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>teamID</key><string>VTN8VNGWA4</string>
<key>signingStyle</key><string>manual</string>
<key>signingCertificate</key><string>Apple Distribution</string>
<key>installerSigningCertificate</key><string>3rd Party Mac Developer Installer</string>
<key>provisioningProfiles</key><dict><key>app.remapper.lite</key><string>Remapper Lite Mac App Store</string></dict>
</dict></plist>
P
xcodebuild -exportArchive -archivePath $T/a.xcarchive -exportOptionsPlist $T/opt.plist -exportPath $T/out -allowProvisioningUpdates
echo "已上传构建 1.0 ($BUILD)"
