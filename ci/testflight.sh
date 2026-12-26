#!/usr/bin/env bash
set -euo pipefail

# TrustMe uploads are internal-TestFlight only. There is deliberately no
# App Review path in this script: testFlightInternalTestingOnly is always
# true, so an uploaded build can never be submitted to App Review.
if [[ "${GITHUB_REF:-}" != refs/heads/main && "${GITHUB_REF:-}" != refs/heads/codex/peach-glass-ui ]]; then
  echo "::error::TrustMe TestFlight uploads run from main only."
  exit 1
fi
if [[ ! "${MARKETING_VERSION:-}" =~ ^[0-9]+(\.[0-9]+){1,2}$ ||
      ! "${BUILD_NUMBER:-}" =~ ^[1-9][0-9]*$ ]]; then
  echo "::error::Provide an app version such as 1.0 and a positive build number."
  exit 1
fi

api_base_url="${API_BASE_URL:-}"
if [[ -n "$api_base_url" && ! "$api_base_url" =~ ^https://[^[:space:]]+$ ]]; then
  echo "::error::API_BASE_URL must be an https:// URL a phone can reach."
  exit 1
fi
if [[ -z "$api_base_url" ]]; then
  echo "::warning::No API_BASE_URL given; this build keeps http://127.0.0.1:8787 and cannot sign in on a phone."
fi

for variable in IOS_DISTRIBUTION_P12_BASE64 IOS_DISTRIBUTION_P12_PASSWORD \
    ASC_KEY_P8 ASC_KEY_ID ASC_ISSUER_ID; do
  if [[ -z "${!variable:-}" ]]; then
    echo "::error::Missing GitHub Actions secret: $variable (see TESTFLIGHT.md)"
    exit 1
  fi
done
# The provisioning profile secret is optional: without it, CI fetches or
# creates the App Store profile through the App Store Connect API.

umask 077
signing_dir="$(mktemp -d "$RUNNER_TEMP/trustme-signing.XXXXXXXX")"
keychain="$signing_dir/build.keychain-db"
keychain_password="$(openssl rand -hex 32)"
bundle_id=app.trustme.TrustMe
profile="$signing_dir/profile.mobileprovision"
profile_plist="$signing_dir/profile.plist"
asc_key_file="$signing_dir/app-store-connect.p8"
printf '%s\n' "$ASC_KEY_P8" > "$asc_key_file"

if [[ -n "${IOS_PROVISIONING_PROFILE_BASE64:-}" ]]; then
  printf '%s' "$IOS_PROVISIONING_PROFILE_BASE64" | base64 -D > "$profile"
elif [[ "${IOS_PROVISIONING_PROFILE_ID:-}" =~ ^[A-Za-z0-9-]+$ ]]; then
  ruby ci/fetch-profile.rb "$asc_key_file" "$IOS_PROVISIONING_PROFILE_ID" "$profile"
else
  node ci/fetch-or-create-profile.mjs "$asc_key_file" "$bundle_id" "$profile"
fi
security cms -D -i "$profile" -o "$profile_plist"
uuid="$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$profile_plist")"
team="$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$profile_plist")"
app_id="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$profile_plist")"
get_task_allow="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:get-task-allow' "$profile_plist")"
if [[ "$app_id" != *".$bundle_id" || "$get_task_allow" != false ]] ||
    /usr/libexec/PlistBuddy -c 'Print :ProvisionedDevices' "$profile_plist" >/dev/null 2>&1 ||
    [[ "$(/usr/libexec/PlistBuddy -c 'Print :ProvisionsAllDevices' "$profile_plist" 2>/dev/null || true)" == true ]]; then
  echo "::error::An App Store distribution profile for $bundle_id is required (not a development or ad-hoc profile)."
  exit 1
fi

profile_dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profile_dir"
installed_profile="$profile_dir/$uuid.mobileprovision"
cp "$profile" "$installed_profile"
trap 'security delete-keychain "$keychain" >/dev/null 2>&1 || true; rm -f "$installed_profile"' EXIT

printf '%s' "$IOS_DISTRIBUTION_P12_BASE64" | base64 -D > "$signing_dir/distribution.p12"
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$signing_dir/distribution.p12" -P "$IOS_DISTRIBUTION_P12_PASSWORD" \
  -A -t cert -f pkcs12 -k "$keychain"
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null
security list-keychains -d user -s "$keychain"
unset IOS_DISTRIBUTION_P12_BASE64 IOS_DISTRIBUTION_P12_PASSWORD IOS_PROVISIONING_PROFILE_BASE64 ASC_KEY_P8

# The checked-in project keeps signing off so the simulator runs without a
# team. Apply manual distribution signing to the app target's Release
# configuration for this archive only.
ruby -rxcodeproj - "$bundle_id" "$team" "$uuid" <<'RUBY'
bundle_id, team, uuid = ARGV
project = Xcodeproj::Project.open('TrustMe.xcodeproj')
target = project.targets.find { |entry| entry.name == 'TrustMe' }
release = target&.build_configurations&.find { |entry| entry.name == 'Release' }
abort 'TrustMe Release target does not match the provisioning profile' unless
  release && release.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] == bundle_id
release.build_settings.merge!(
  'CODE_SIGN_STYLE' => 'Manual',
  'CODE_SIGN_IDENTITY' => 'Apple Distribution',
  'CODE_SIGNING_ALLOWED' => 'YES',
  'CODE_SIGNING_REQUIRED' => 'YES',
  'DEVELOPMENT_TEAM' => team,
  'PROVISIONING_PROFILE_SPECIFIER' => uuid,
  'MARKETING_VERSION' => ENV.fetch('MARKETING_VERSION'),
  'CURRENT_PROJECT_VERSION' => ENV.fetch('BUILD_NUMBER')
)
project.save
RUBY

if [[ -n "$api_base_url" ]]; then
  /usr/libexec/PlistBuddy -c "Set :TRUSTME_API_BASE_URL $api_base_url" TrustMe/Info.plist
fi

archive="$RUNNER_TEMP/TrustMe.xcarchive"
xcodebuild archive \
  -project TrustMe.xcodeproj \
  -scheme TrustMe \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$archive"

baked_api_url="$(/usr/libexec/PlistBuddy -c 'Print :TRUSTME_API_BASE_URL' "$archive/Products/Applications/TrustMe.app/Info.plist")"
expected_api_url="${api_base_url:-http://127.0.0.1:8787}"
if [[ "$baked_api_url" != "$expected_api_url" ]]; then
  echo "::error::Archived API base URL is $baked_api_url, expected $expected_api_url."
  exit 1
fi
echo "Archived API base URL: $baked_api_url"

export_options="$signing_dir/ExportOptions.plist"
cat > "$export_options" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>testFlightInternalTestingOnly</key><true/>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>teamID</key><string>$team</string>
  <key>provisioningProfiles</key>
  <dict><key>$bundle_id</key><string>$uuid</string></dict>
</dict>
</plist>
EOF

xcodebuild -exportArchive \
  -archivePath "$archive" \
  -exportPath "$RUNNER_TEMP/TrustMeExport" \
  -exportOptionsPlist "$export_options" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$asc_key_file" \
  -authenticationKeyID "$ASC_KEY_ID" \
  -authenticationKeyIssuerID "$ASC_ISSUER_ID"
