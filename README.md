# MenuHelper

[![Swift 5.9](https://img.shields.io/badge/Swift-5.9-ED523F.svg?style=flat)](https://swift.org/)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-✓-orange)](https://developer.apple.com/xcode/swiftui/)
[![macOS 14](https://img.shields.io/badge/macOS12-Compatible-green)](https://www.apple.com/macos/monterey/)
[![@Kyle-Ye](https://img.shields.io/badge/contact-%40Kyle--Ye-yellow.svg?style=flat)](https://twitter.com/KyleSwifter)

MenuHelper is a Finder Extension App to improve your efficiency.

It presents a customizable menu to open selected folders or files with the applications you add.

## Built-in Finder Actions

MenuHelper can copy selected paths or file names, reveal parent directories, create files, and change the target of a single selected symbolic link. Changing a symbolic link uses the standard file chooser, shows the old and new target before confirmation, and reports whether the change succeeded.

Open in herdr opens each selected folder, or the folder containing a selected file, as a [herdr](https://herdr.dev) workspace. It focuses the existing workspace when herdr already shows that Git checkout, then brings the terminal app chosen in General settings to the front. herdr must already be running; otherwise MenuHelperAgent shows herdr's error.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="MenuHelper/Assets.xcassets/icon.imageset/icon_dark@2x.png">
  <img alt="MenuHelper" src="MenuHelper/Assets.xcassets/icon.imageset/icon_light@2x.png" width="256">
</picture>

## Structure

### MenuHelper

The main UI of the configuration app. Built with SwiftUI.

### MenuHelperExtension

The Finder Sync extension code of MenuHelper.

### MenuHelperAgent

A launch agent embedded in `MenuHelper.app/Contents/Helpers/`. It runs outside the App Sandbox and performs actions the sandboxed extension requests over XPC. MenuHelper registers it at launch; it can be turned off under System Settings › General › Login Items & Extensions.

### MenuHelperUITests

The UI Test code for MenuHelper

## Download

### Direct download on Github release

https://github.com/Kyle-Ye/MenuHelper/releases/

### Mac App Store Release

[![Download on Mac App Store](https://developer.apple.com/app-store/marketing/guidelines/images/badge-download-on-the-mac-app-store.svg "Download on Mac App Store")](https://apps.apple.com/us/app/menuhelper/id1609383899)

### Join Beta on TestFlight

[Join beta on TestFlight](https://testflight.apple.com/join/rubUwjFo)

> Mac App Store℠ and TestFlight® are trademarks of Apple Inc., registered in the U.S. and other countries.

## Report Issue

For developer side issue, please report issue on [MenuHelper repo](https://github.com/Kyle-Ye/MenuHelper)

For user side issue, please report issue on [MenuHelperApp repo](https://github.com/Kyle-Ye/MenuHelperApp)

## Other similar projects:

- https://github.com/lexrus/SwiftyMenu 
- https://github.com/Ji4n1ng/OpenInTerminal

> Special thanks to SwiftyMenu for inspiring me to build the project 🥰.

## License

FSL-1.1-MIT

See License.txt for details.
