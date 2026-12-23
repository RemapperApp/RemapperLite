#!/bin/sh
# Mac App Store 版：编译、签名，生成 dist-appstore/Remapper Lite.app；有上架证书时再生成上传用的 .pkg
#   ./build-appstore.sh            有 Apple Distribution 证书就用它（要 PROFILE=描述文件路径），没有就用开发证书，只能本机试
#   PROFILE=/path/to/RemapperLite_MAS.provisionprofile ./build-appstore.sh
# 可选环境变量（本机凭据都从这里读，不写进仓库）：
#   SIGNING_KEYCHAIN       放上架证书私钥的单独钥匙串（.keychain-db）路径
#   SIGNING_KEYCHAIN_PASS  这个钥匙串的密码（或用 SIGNING_KEYCHAIN_PASS_FILE 指向存密码的文件）
#   DEV_SIGN               没有上架证书时用的开发证书（证书名或 SHA-1）；不给就自动找 Apple Development，再没有就 ad-hoc 签名
set -e
cd "$(dirname "$0")"
TEAM=VTN8VNGWA4 ID=app.remapper.lite NAME="Remapper Lite" EXE=RemapperLite VERSION=1.0 BUILD=${BUILD:-1}
# 上架证书的私钥可以放在单独的钥匙串里，签名时不用输开机密码
if [ -n "$SIGNING_KEYCHAIN" ] && [ -f "$SIGNING_KEYCHAIN" ]; then
  [ -n "$SIGNING_KEYCHAIN_PASS_FILE" ] && SIGNING_KEYCHAIN_PASS=$(cat "$SIGNING_KEYCHAIN_PASS_FILE")
  security unlock-keychain -p "$SIGNING_KEYCHAIN_PASS" "$SIGNING_KEYCHAIN"
fi
find_cert() { security find-identity -v | grep "$1" | grep "($TEAM)" | awk '{print $2; exit}'; }
APP_SIGN=$(find_cert "Apple Distribution"); [ -n "$APP_SIGN" ] || APP_SIGN=$(find_cert "3rd Party Mac Developer Application")
PKG_SIGN=$(find_cert "3rd Party Mac Developer Installer")
DIST=1; [ -n "$APP_SIGN" ] || { DIST=; APP_SIGN=${DEV_SIGN:-$(find_cert "Apple Development")}; APP_SIGN=${APP_SIGN:--}; } # 开发证书，同一个团队；都没有就 ad-hoc

OUT=dist-appstore; APP="$OUT/$NAME.app"; A="$APP/Contents"
rm -rf "$APP"; mkdir -p "$A/MacOS" "$A/Resources"
cp assets/AppIcon.icns assets/en.json "$A/Resources/"
cat > "$A/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundleName</key><string>$NAME</string>
<key>CFBundleDisplayName</key><string>$NAME</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
<key>CFBundleExecutable</key><string>$EXE</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$BUILD</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>ITSAppUsesNonExemptEncryption</key><false/>
<key>NSHumanReadableCopyright</key><string>© 2026 HBB., Inc.</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
# Apple 芯片和 Intel 各编一份再合并
T=$(mktemp -d)
for C in arm64 x86_64; do swiftc -swift-version 5 -Osize -target $C-apple-macos14.0 *.swift -o $T/$C & done; wait
lipo -create $T/arm64 $T/x86_64 -output "$A/MacOS/$EXE"; rm -r $T
ENT=assets/app.entitlements
if [ -n "$DIST" ]; then # 上架包：权限里要写上和描述文件一致的 App 标识
  ENT=$(mktemp); cp assets/app.entitlements $ENT
  /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM.$ID" $ENT
  /usr/libexec/PlistBuddy -c "Add :com.apple.developer.team-identifier string $TEAM" $ENT
fi
[ -n "$PROFILE" ] && cp "$PROFILE" "$A/embedded.provisionprofile"
codesign --force --options runtime --timestamp=none --entitlements "$ENT" --sign "$APP_SIGN" "$APP"
codesign --verify --strict "$APP"
if [ -n "$DIST" ]; then
  [ -n "$PROFILE" ] || echo "注意：没给 PROFILE，上传会被拒（Mac App Store 的 App 要带描述文件）"
  [ -n "$PKG_SIGN" ] || { echo "缺 3rd Party Mac Developer Installer 证书，没法生成上传用的 .pkg"; exit 1; }
  productbuild --component "$APP" /Applications --sign "$PKG_SIGN" "$OUT/$EXE-$VERSION.pkg"
  echo "上传：xcrun altool --upload-app -f $OUT/$EXE-$VERSION.pkg -t macos，或用 Transporter"
else
  echo "没有 Apple Distribution 证书：已用开发证书签名，只能本机测试，不能上传"
fi
ls -la "$OUT"
