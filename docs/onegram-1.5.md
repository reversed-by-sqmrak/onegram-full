# onegram 1.5

Onegram 1.5, build 151, `dev.IllyaGIF.Onegram`. Static audit of the source tree and `Onegram-armv6-armv7-arm64.ipa`. The release also publishes `Onegram.no.plugins.ipa`; this audit covers the full IPA. Source, IPA strings, Info.plist, code signature, entitlements and the pyc files in `Python/onegram.zip` and `Python/packages.zip` were inspected. No plugin was executed.

## what's new

- First launch setup, chat folders, polls and quizzes, custom emoji, sticker creation, paid messages, one-time media and drag and drop.
- Stories and circles.
- Voice chats, invite links, admin permissions, statistics and boosts, forum topics and collectible names.
- QR login, profile QR, gift collections and the new login screen.
- Theme work and the new action sheet. The notes also list an API layer update, TLS 1.3 and the removal of the Twelve and Telegacy fork.
- Vangram Core: VLESS, VMess, Trojan, Shadowsocks, SOCKS, HTTP, WireGuard and AmneziaWG, Hysteria2; TCP, WebSocket, XHTTP, gRPC, HTTPUpgrade; TLS, Reality, XTLS Vision, mlkem hybrid and XMUX; HAPP links; Xray, sing-box, Clash and base64 subscriptions; Amnezia QR import; WARP with MASQUE; Amnezia Premium.

The recovered source contains the Vangram Core transport code, including the VLESS/VMess/Trojan/Shadowsocks/Hysteria2, MASQUE, TLS and QUIC modules.

## security

### network

Every hostname in the IPA strings dump was enumerated and compared with the source where a matching path exists. Beyond the upstream Telegram hosts and embeds (`t.me`, `telegram.org`, `telegra.ph`, `web.telegram.org`, Stripe, social and media sites, Telegram DNS), the additions are:

- GitHub: `api.github.com`, `github.com`, `raw.githubusercontent.com`.
- Cloudflare: `api.cloudflareclient.com`, `consumer-masque.cloudflareclient.com`.
- Amnezia: `gw.amnezia.org`.
- Translation: `api.openai.com`, `api.deepl.com`, `api-free.deepl.com`, `translate.googleapis.com`, `edge.microsoft.com`, `api-edge.cognitive.microsofttranslator.com`.
- Plugin engine: `pypi.org`.
- Plugin WebAuth: `onegram.invalid`.

No pastebin, webhook, tunnel service, analytics host or unknown control host was found. The unusual `*.co.uk` names in the binary are `MTOnegramCfProxyDomains` in `MTTcpConnection.m`, the fallback list for Telegram WebSocket relays. The binary also references `raw.githubusercontent.com/Flowseal/tg-ws-proxy/main/.github/cfproxy-domains.txt`; the relay-domain fetcher is in `OGWebSocketRelayDomains`. When the WebSocket transport exhausts direct Telegram attempts, the code tries these third-party hostnames.

The translator sends only the selected message text, capped at 5000 characters, to the chosen provider. Google and Microsoft need no key. DeepL and LLM keys are user-entered and stored in keychain service `Onegram.Settings`. The LLM default is `https://api.openai.com/v1` with `gpt-4o-mini`, and both endpoint and model are user editable. The translator code contains no provider key.

### updates and crash reports

`TGOnegramUpdater` checks `api.github.com/repos/IllyaGIF/Onegram/releases/latest` and accepts only non-draft, non-prerelease releases with an IPA and a sibling `.sha256`. Requests are HTTPS on port 443 and limited to `github.com`, `api.github.com` and `*.githubusercontent.com`, with at most five redirects. It verifies the downloaded SHA-256 and the staged bundle identifier and version. It installs in place when the bundle is writable, otherwise through `LSApplicationWorkspace` `installApplication:withOptions:error:`, which needs the private `com.apple.private.mobileinstall.allowedSPI` entitlement present in the IPA. After an in-place install it runs `/usr/bin/uicache` with `posix_spawn`. The checksum comes from the same GitHub release; there is no separate code signature check.

HockeySDK is vendored in the source but is not linked. No Hockey classes, endpoints or SDK strings are in the IPA, and no build file links the framework. `TGCrashReportCenter` is the only crash upload path. It is enabled by default, shows a card after a crash and uploads only when Send is pressed. It sends a text file to `@IllyaGIF` (user id 1448306214) from the user's Telegram account. The text includes up to three `Crash-*.log` or pending crash files, 512 KB each, plus system crash excerpts and diagnostic breadcrumbs. The card says the report contains only app and iOS versions, device model and where the error happened. `OGDiagnostics`, `OGLogCatalog` and `OGCrashSession` stay local and add no network code. The legacy `OGCompatSubmitReport` path is unreachable and its endpoint and secret are empty.

### plugins

The IPA ships CPython 3.11, `Python/onegram.zip`, `Python/packages.zip` and `Python/python311.zip`. The engine runs Onegram and ExteraGram plugins in-process with Java/Android emulation, hooks, messaging, network and subprocess support. The shipped engine has capability analysis and approval: install checks the SHA-256 shown at the prompt, unapproved plugins and plugins whose files change since approval stay in review, and the engine refuses to load them until approved. The source tree now contains the full 1.5 Python runtime from the IPA, including the capability-analysis and gate modules and `onegram_sdk`.

Capability labels are `network`, `subprocess`, `request_hooks`, `android_method_hooks`, `send_messages`, `read_updates`, `api_requests` and `native_code`. The runtime gate in `onegram/capability_gate.py` hooks socket, subprocess and exec/spawn/fork/pty, ctypes and the ObjC bridge; `ObjCClass.__new__` requires `native_code`. No runtime check for the other five labels was found in the distributed pyc; they are static-analysis and approval flags. The gate does not cover filesystem access, clipboard, notifications, open URL, WebAuth cookies or Android `MediaRecorder`. `onegram_sdk.system` exposes clipboard, notification, URL and WebAuth calls to plugins without a manifest capability. The Android `MediaRecorder` emulation can start `AVAudioRecorder`.

Plugin files come from local `.plugin`, `.elyx` or `.eaf` archives (for example Telegram documents); the engine install API also accepts a plain Python file. No plugin catalog, store or network auto-install or auto-update URL was found. Declared requirements are fetched from `pypi.org` and their public SHA-256 digests are checked before installation. The bundled `debugpy` 1.8.22 is unused: no engine module or native code references it and no listener starts. The bundled wheels include `requests`, `urllib3`, `beautifulsoup4`, `certifi`, `packaging` and PyYAML; `certifi` is used to set the plugin Python CA bundle.

The compiled `OGPluginWebAuth`/`OGPluginWebAuthController` opens a UIWebView login and returns a session cookie. `onegram.invalid/oauth-complete` is the callback prefix, not a reachable service; the controller checks navigation against it. Cookie auth is restricted to Spotify and SoundCloud, and the user must complete the login. The loopback `127.0.0.1` URL in `OGMediaStreamServer` is an authenticated media stream server bound to loopback with a random token in the path; the AWG SOCKS listener also binds loopback only. No debug HTTP endpoint or remote shell was found in app code. The only `posix_spawn` in app code is `/usr/bin/uicache` in the updater.

### secrets and VPN

The IPA embeds 40 RSA private keys in the Happ link code (8-character key labels such as `vdfzfoff`). `openssl pkey` parses them as PKCS#8 private keys; 39 are 4096-bit and one is 1024-bit. They decrypt `happ://crypt` subscription links and one matches Happ's published crypt4 key. They are client decryption keys for that link format, not credentials to a Onegram service. No hardcoded OpenAI or DeepL API key, and no service token for WARP or Amnezia, was found. The Telegram `api_id` and `api_hash` are generated into `config.h` at build time by `theos/scripts/setup_api_config.py`; the repository holds only the generator. The 40 Happ keys are in `OnegramCore/VLESSHappKeys.c`; the only `PRIVATE KEY` markers in the app and core source files are parser strings in `MTRsa.m`.

Cloudflare WARP registration posts to `api.cloudflareclient.com/v0a4471/reg` with the device public key, a random `install_id`, a TOS timestamp, model `iPhone`, locale `en_US` and type `Android`; `fcm_token` and `serial_number` are empty. WARP identities and VLESS state are stored in keychain services `Onegram.WARP` and `Onegram.VLESS`, migrating from `Onegram.DanteWARP` and `Onegram.DantePower`. MASQUE connects to `consumer-masque.cloudflareclient.com`.

VLESS subscription URLs are user-supplied HTTPS URLs without credentials. Their fetch sends `x-hwid` set to a locally generated UUID, `x-device-os: iOS`, and `Onegram/1.0` or `v2rayN` as the user agent, follows at most five redirects, and rejects credentials in redirect URLs. Imported configs can set `allowInsecure`, which disables certificate verification for that server. `AWGPremium` uses `gw.amnezia.org`, `/v1/config`, `/v1/revoke_config`, `api_key`, `auth_data` and `installation_uuid`. The recovered source includes `AWGPremium`, `VLESSHapp`, `VLESSCertificateTrust`, `AWGUDPAssociation`, `VLESSIncy` and the MASQUE client. No hidden VPN server list or shared VPN credential was found; the only fixed VPN service endpoints are Cloudflare WARP, MASQUE and Amnezia.

### credentials and permissions

The app can write its MTProto auth key, datacenter address sets and API environment to `Documents/onegram-helper/auth.bin`, with file protection set to `NSFileProtectionCompleteUntilFirstUserAuthentication`. This happens only when a separately installed `onegramd` helper has a fresh `daemon.flag`. The helper is not in the IPA and is not installed by the app; the source plist runs it as user `mobile` from `/usr/local/bin`. This is credential sharing with a separate local component.

No background clipboard polling, launch-time clipboard read or microphone or camera capture without a user action was found in app code. The plugin SDK can call clipboard and media APIs without a capability label, so this statement does not cover plugin code.

The Info.plist sets `NSAllowsArbitraryLoads` to true and lists background modes `audio`, `location`, `remote-notification`, `voip` and `fetch`. It registers URL schemes `telegram` and `tg`, and has no UIFileSharing. The IPA has no embedded provisioning profile. Its ldid entitlements include `get-task-allow` true, `keychain-access-groups` for `dev.IllyaGIF.Onegram`, the private mobileinstallation SPI, and a mach lookup exception for `com.apple.mobile.installd`. No root helper or daemon installer is in the IPA.

## not found

No malicious code was found in the inspected source or IPA. The risky surfaces are by design: in-process plugin execution with a capability gate that does not cover filesystem or device APIs, self-update from GitHub, translator egress, VPN/proxy routing and Android emulation.

- No malicious webhook, pastebin, unknown host, hidden download, remote shell or background capture was found.
- No analytics SDK or third-party crash SDK was found. HockeySDK is unused and has no binary symbols or endpoints.
- No hardcoded OpenAI or DeepL key was found; translator keys stay in the keychain.
- No plugin network auto-install, auto-update or debug server was found.

## source

The tree now carries the 1.5 code base. `OnegramPlugins` has the plugin engine and all 401 Python modules that the IPA ships; the 120 new modules and 104 changed overlapping modules were recovered from the 3.11 bytecode, and the remaining 177 already matched it. The missing Objective-C classes (221), the missing selectors on existing classes (514), the missing properties, the newer TL fields and the exported C helpers were restored, and the Xcode/theos inputs include the new files. The 1.5 localizations and the vendored Python source packages used by the build are present.

Still compiled-only:

- The `tgcalls::group::Ios6` group-call engine (`Ios6GroupInstance`, `Ios6GroupInstanceInternal`, `Ios6GroupAudio`, `Ios6GroupBroadcast`, `Ios6GroupSctp` and the STUN helpers; about 120 methods). The Objective-C side has declarations for the engine, but the implementation is not in the tree.
- The C modules for the Vangram core were recovered from the armv7 slice; armv6/arm64-specific variants and the newer OpenSSL 3.x paths are not fully reproduced.

Some existing methods whose bodies changed in 1.5 were updated where the difference was visible; a few body-level differences may remain.
