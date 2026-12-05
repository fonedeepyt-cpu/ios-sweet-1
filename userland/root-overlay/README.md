# Root overlay

Copied into the Metal payload (`tools/metal-build.sh payload`) and so into the root by
`tools/metal-flash-test.sh`. Undo a file by deleting it from the root image.

- `Library/Managed Preferences/mobile/com.apple.UIKit.plist` (2026-12-05): forces UIKit's status bar
  layout to `_UIStatusBarVisualProvider_Split1125` (iPhone X). At scale 2 (750 px wide) no layout
  matches and UIKit draws the "rdar://45025538" bar (`_UIStatusBarGetVisualProviderClassForScreen`
  reads `UIStatusBarVisualProviderClassName` from `_UIKitUserDefaults`; dsc 20H392, static).
  The managed-preferences path and the domain are inferences until a boot shows the bar gone.
