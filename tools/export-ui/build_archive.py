#!/usr/bin/env python3
"""Create a UI-only source/resource export from the Telegram iOS repository."""
from pathlib import Path
import json, subprocess, zipfile, hashlib, os

ROOT = Path(".")
OUT = Path("dist/telegram-ios-ui-source.zip")
PREFIXES = [
    "submodules/TelegramUI/",
    "submodules/ChatListUI/",
    "submodules/SettingsUI/",
    "submodules/PeerInfoUI/",
    "submodules/TabBarUI/",
    "submodules/Display/",
    "submodules/TelegramPresentationData/",
    "submodules/PresentationDataUtils/",
    "submodules/AnimationUI/",
    "submodules/LegacyComponents/",
    "submodules/TelegramCallsUI/",
    "submodules/WallpaperBackgroundNode/",
    "submodules/ChatMessageBackground/",
    "submodules/TelegramStringFormatting/",
    "Telegram/Telegram-iOS/Resources/",
]
EXTENSIONS = {
    ".swift", ".h", ".m", ".mm", ".c", ".cc", ".cpp", ".metal",
    ".png", ".jpg", ".jpeg", ".webp", ".gif", ".pdf", ".svg",
    ".json", ".plist", ".strings", ".stringsdict", ".xcassets",
    ".colorset", ".imageset", ".dataset", ".brandassets",
    ".tgs", ".lottie", ".mov", ".mp4", ".caf", ".wav", ".mp3",
    ".ttf", ".otf", ".woff", ".woff2", ".xml", ".txt", ".md",
    ".xcconfig", ".entitlements", ".storyboard", ".xib",
}
EXACT_NAMES = {"LICENSE", "LICENSE.txt", "NOTICE", "NOTICE.txt", "COPYING", "README.md"}

def allowed(path: str) -> bool:
    if not any(path.startswith(p) for p in PREFIXES):
        return False
    parts = path.split("/")
    if any(x in {"Tests", "test", "Tests.xcodeproj"} for x in parts):
        return False
    if path.endswith("/BUILD") or path.endswith(".bzl"):
        return False
    name = parts[-1]
    return Path(name).suffix.lower() in EXTENSIONS or name in EXACT_NAMES or name.endswith(".xcassets")

tracked = subprocess.check_output(["git", "ls-files", "-z"]).decode().split("\0")
selected = sorted(p for p in tracked if p and allowed(p) and Path(p).is_file())
OUT.parent.mkdir(parents=True, exist_ok=True)

mapping = """# Telegram iOS UI source extraction

This archive contains a curated extraction of interface source code and visual resources from the repository revision recorded in SOURCE-REVISION.txt.

## Included
- Chat list, chat screens, message bubbles, composer and interaction components
- Profile, peer information, group/channel and settings UI
- Tab bar, navigation containers, transitions and display primitives
- Themes, wallpapers, message backgrounds, icons and bundled visual assets
- Animation-related Swift components and bundled animation/media resources
- Legacy UI components still referenced by current screens

## Deliberately excluded
TelegramCore, Postbox, account/database storage, MTProto/network transport, API clients, authentication/session code, server code, secrets, signing assets, provisioning profiles, and unrelated build/deployment infrastructure.

## Porting notes
The Swift files are reference implementations, not a standalone web application. Many UI components depend on Telegram data models and shared rendering primitives. Recreate the visual behavior in HTML/CSS/JS; do not import networking, persistence, authentication, or account modules. The exact Swift paths are preserved under `ios-source/` so each component can be traced to its original location.

## Suggested web port structure
- web/src/screens/ChatList
- web/src/screens/Chat
- web/src/screens/Profile
- web/src/screens/Settings
- web/src/components/MessageBubble
- web/src/components/Composer
- web/src/components/Navigation
- web/src/theme
- web/src/animation
- web/public/assets

## Licensing
This is a source-code extraction, not a relicensing. Preserve the original copyright and license notices from the upstream repository and each included dependency/resource. Review the upstream repository's current license and applicable third-party notices before redistributing or publishing a derivative. Do not assume every bundled asset has the same license.
"""
(OUT.parent / "README-UI-PORTING.md").write_text(mapping, encoding="utf-8")
rev = subprocess.check_output(["git", "rev-parse", "HEAD"]).decode().strip()
(OUT.parent / "SOURCE-REVISION.txt").write_text(
    "Repository: https://github.com/lajonlipcik-lang/TELEGRAM-CORE\n"
    f"Commit: {rev}\n"
    "Branch at export: master snapshot carried into ui-extraction-export\n"
    "Extraction scope: UI source and visual resources only; see README-UI-PORTING.md\n",
    encoding="utf-8",
)
with zipfile.ZipFile(OUT, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as z:
    z.write(OUT.parent / "README-UI-PORTING.md", "README-UI-PORTING.md")
    z.write(OUT.parent / "SOURCE-REVISION.txt", "SOURCE-REVISION.txt")
    for p in selected:
        z.write(p, "ios-source/" + p)
manifest = {
    "repository": "lajonlipcik-lang/TELEGRAM-CORE",
    "commit": rev,
    "included_files": len(selected),
    "included_prefixes": PREFIXES,
    "excluded": ["TelegramCore", "Postbox", "network transport", "authentication", "database/storage", "secrets", "signing assets", "tests"],
    "zip_bytes": OUT.stat().st_size,
    "sha256": hashlib.sha256(OUT.read_bytes()).hexdigest(),
}
(OUT.parent / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
print(json.dumps(manifest, indent=2))
