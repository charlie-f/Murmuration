# Murmuration: notes for Claude

Read this first in any new chat about this project. It replaces the long chat in which the
project was built (2026-10-20 onward), which ran from a Windows PC alongside a second Claude
session on Charlie's Mac. From here on, one chat (usually on the Mac) carries the whole
project, because the PC isn't always on.

## What it is

A free, open-source (Apache-2.0) screensaver and app showing public Bluesky posts live on a
spinning night-side globe, inspired by the 2007 Twingly Screensaver. Repo:
https://github.com/charlie-f/Murmuration (public). The owner is Charlie (GitHub `charlie-f`).

- `web/`: the whole app, shared by every platform (`index.html`, `app.js`, `app.css`,
  `translator.js` worker, `translate-plan.js`, `vendor/` with globe.gl and the textures).
- `windows/`: C++ host on Microsoft Edge WebView2 → `Murmuration.scr` (screensaver + app).
- `mac/`: Swift hosts on WKWebView → `Murmuration.saver` and `Murmuration.app`.
- README.md has user-facing docs and build steps; NOTICE has credits and licenses.

## Charlie's standing rules (follow these every time)

- **Plain English in replies.** No file names, made-up labels or jargon when talking to him,
  even about technical work. Say what changed and why, in his terms.
- **Nothing is pushed, merged, published or installed without his go.** Work on a branch,
  open a PR, and let him merge. "Go" for one thing doesn't cover the next.
- **Keep it thin and clean up.** Delete anything tried and not used: temp files, test data,
  dead code, extra downloads. Build output and fetched dependencies stay git-ignored.
- **Never loosen the content filters or the Content Security Policy.** It runs unattended
  on people's screens; when in doubt, hide a post.
- **Bare-machine rule:** everything must work with nothing else installed. Translation is
  an optional extra that the user installs from the app's Translation panel, shown with exact
  sizes first; it has its own uninstall, and nothing downloads later.
- **Search only where he says**, and never delete backups.
- **Ask him which model helper agents should use** before spawning them.
- **Big features go through a panel:** three independent reviewers (the "three wise men")
  design or review, all three must agree, and disagreements are resolved by evidence. After
  any change, test the final build on the real host before calling it done.
- Commits: repo-local identity `Charlie <18249971+charlie-f@users.noreply.github.com>` (never
  his personal email). End commit messages with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and PR descriptions with
  `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

## How the pieces talk (the host contract)

- A host opens `index.html?host=screensaver` or `?host=app`. `app` starts in interactive
  mode. A plain browser (no `host`) behaves like the app but starts in screensaver mode.
- The page asks the host to close with `"exit"` via `window.chrome.webview.postMessage`
  (Windows) or `window.webkit.messageHandlers.murmuration.postMessage` (macOS). Hosts ignore
  any other message.
- The Mac screensaver also passes `&explore=app` (or `install` if the app isn't found): macOS
  closes screensavers on ANY input, so the page shows "To explore, open (install) the
  Murmuration app" instead of the E/Explore hint. Only those two values are accepted.
- Windows screensaver: E explores; any other key, or a click outside Explore, closes it.
  Mouse movement alone just shows the Explore button.
- Links: the page `window.open`s `https://bsky.app/...` and the project page. Hosts open those
  in the default browser (exact repo URL or repo + "/", nothing else) and never navigate away
  from their own origin (`https://app.murmuration.local/` on Windows, `murmuration://app/` on Mac).
- Version: `APP.version` in `web/app.js` is the source. `mac/build.sh` reads it;
  `windows/version.h` is still a separate copy, so keep it in step by hand (an open item).

## Network, privacy, safety

- Connections: Bluesky Jetstream (`wss://jetstream{1,2}.us-{east,west}.bsky.network`) for the
  live stream; `public.api.bsky.app` getPosts to check labels before a post is shown; and, only
  once the translation extra is installed, the pinned Transformers.js engine on jsDelivr plus
  pinned Opus-MT models on Hugging Face. The CSP in `index.html` enforces this list.
- Safety filters: top-level posts only; skip anything labelled (post or author, which covers
  `!no-unauthenticated`); check 15 s after posting so Bluesky's labelers can act; a
  multilingual word filter plus adult-domain list on text, links, link previews and
  translations (Unicode-aware; it sees through invisible characters and look-alike letters).
- getPosts is batched (8 per round, skipped while the feed is stocked). Failures that show up
  as CORS errors are usually rate-limit responses (they carry no CORS header): transient.

## Decisions and why (don't re-litigate without new evidence)

- **Location is a guess, and the app says so.** Posts carry no location. Cyan = country from
  the handle's country domain or a regional language tag; amber = guessed from language (85%
  of guesses land on big cities by metro size). Language is read from the post's tag and
  checked against the text, because the tag often reflects the device.
- **Translation = Opus-MT, CPU (WASM), q8**: five dedicated models (Japanese, Romance,
  German, Korean, Chinese) plus a shared many-languages model, about 700 MB. NLLB-200 was
  dropped (0.9–1.25 GB, intermittent out-of-memory on load); the large Turkish model outputs
  garbage. Translations are checked for hallucination (length ratio, repeats) and fall back to
  the original text.
- **Efficiency (agreed by a 3-reviewer panel):** trail dots are a merged mesh, so they use few
  sides and rebuild every 2 s; the ring repaints only on change; nothing queues or rebuilds
  while the page is hidden; the stream pauses after a minute hidden; a watchdog replaces a
  silent socket; pixel ratio is capped at 1.5 with a low-power GPU preference; no
  backdrop-filter on cards.
- **Screensaver vs interactive:** screensaver mode is look-only and drops back after 2 min
  without input. Burn-in care: the always-on text drifts a pixel at a time.
  prefers-reduced-motion turns off the nod and drift.
- **The sun** = globe.gl's directional light moved to the sub-solar point each minute (kept
  after comparing screenshots). An open question for Charlie: a softer specular rim when the
  sun is behind the globe (`world.globeMaterial()` shininess or specular).
- **Language focus:** click a ring label in interactive mode (a real click, not a drag) to
  follow one language. Esc, the same label, ×, or screensaver mode clears it. Never saved.

## Hard-won gotchas

- JavaScript `\b` is ASCII-only; use Unicode letter lookarounds for non-English words.
- A post placed by handle gets a new `item.loc` without a language: always use `item.lang`.
- The feed is pinned to the bottom by `#feed::before { margin-top:auto }` (a hidden first
  child breaks the older first-child trick).
- Ring clicks go through hit-testing on `#globe`, because the ring canvas is
  `pointer-events:none`; a stale press is cleared after 1 s, on window pointerup, or on blur.
- OrbitControls: never set `controls.enabled = false`, because it stops the camera aiming at
  the globe. Block input with CSS `pointer-events` instead.
- macOS: the System Settings preview is a full-size live view reporting `isPreview=false`,
  so only the newest saver view runs the page (serial numbers). macOS 26 reports the saver
  window as occluded, so the saver turns off WebKit's occlusion detection (private API,
  guarded). If it goes blank again, look for "window occluded 1" in the WebKit log.
  legacyScreenSaver keeps running after dismissal, so the page is torn down on stop and on
  `com.apple.screensaver.willstop`. `killall ScreenSaverEngine` confuses macOS until a
  lock and unlock.
- macOS: a target="_blank" link arrives in decidePolicyFor with targetFrame nil; window.open
  arrives in createWebViewWith. Both share one allowlist and open exactly one tab.
- Windows: .bat files must be CRLF (see .gitattributes). The WebView2 SDK is fetched by
  `build.bat` and checked against a pinned SHA-256 into the ignored `windows/deps/`. Never
  disable the WebView2 controls; the screensaver runs on the primary monitor and blanks the rest.
- Windows GitHub sign-in from a background shell can't show a window: use
  `git -c credential.guiPrompt=false -c credential.gitHubAuthModes=device push` in a terminal
  he can see.
- Windows release download: `windows\build.bat release` builds and writes
  `dist/Murmuration-<version>-windows.zip` (the .scr, windows/INSTALL.txt, LICENSE, NOTICE and the
  WebView2 SDK license, which must ship with the binary). `dist/` is git-ignored; attach the zip
  to a GitHub release instead of committing it. Builds are unsigned, so SmartScreen warns.
- Mac release download: `mac/build.sh release` signs with Developer ID, then `mac/package.sh`
  builds `dist/Murmuration-<version>-mac.pkg` (app → /Applications, saver → /Library/Screen
  Savers, not relocatable, LICENSE shown), signs it with the Developer ID Installer identity,
  notarizes with the `notary` notarytool keychain profile, staples it, and prints its SHA-256.
  Needs `MURMURATION_SIGN="Developer ID Application: Charles Faulkner (FP95WKYC93)"` and
  `MURMURATION_INSTALLER_SIGN="Developer ID Installer: Charles Faulkner (FP95WKYC93)"`.
  Files written from a Claude session carry a `com.apple.provenance` tag that can't be
  removed; pkgutil lists it as `._` entries, but they unpack back into tags, not loose files.
- Testing the Windows app headlessly: set
  `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS=--remote-debugging-port=9333`, run
  `Murmuration.exe /a`, and drive it over the Chrome DevTools Protocol (Runtime.evaluate,
  Page.captureScreenshot, Emulation.setEmulatedMedia).

## Where things are (as of 2026-12-02)

- GitHub `main` at 615ab82: PR 1 (macOS), PR 2 (explore hint + quiet touches), PR 3
  (language focus), then the pre-release security fixes and big-city placement. All feature
  branches merged and deleted. Nothing is pending on the PC.
- Mac working copy: `/Volumes/[2 TB]/claude/Murmuration` (an external drive; pull before
  starting). PC working copy: `D:\Projects\murmuration`.
- Installed on the PC: the Windows screensaver at
  `%LOCALAPPDATA%\Programs\Murmuration\Murmuration.scr`, copied from a build made before the
  security and city commits (so it's out of date; rebuild and copy it on his go). Its data is in
  `%LOCALAPPDATA%\Murmuration`. The previous screensaver was `C:\WINDOWS\boinc.scr`, if he
  wants it back.
- The PC browser-pane preview served `web/` with `python -m http.server 8765 --directory
  murmuration/web` (a PC-only config, not in the repo).

## Open items (ask Charlie before starting any)

- An app icon for both platforms.
- Signed downloads and a GitHub Releases page: Windows needs a bought code-signing
  certificate. Mac: he has a paid account (Developer ID Application cert on the Mac);
  `mac/build.sh release` is ready once the Developer ID Installer cert and the `notary`
  profile exist.
- `windows/version.h` should read `APP.version` like `mac/build.sh` does.
- Softer globe rim highlight: undecided.
- Refresh the installed Windows screensaver to the current build (needs the PC and his go).
