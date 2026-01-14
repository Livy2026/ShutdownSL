# ShutdownSL

A macOS menu bar app that automatically closes specified applications when connecting to certain WiFi networks.

![App Icon](ShutdownSL/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128.png)

## Features

- Monitor WiFi connections in real-time
- Create rules to automatically close apps when connected to specific WiFi
- Support multiple rules (different WiFi networks can trigger closing different apps)
- Menu bar icon with quick access to settings
- System notifications when apps are closed
- Continuous monitoring - apps opened after connecting to target WiFi will also be closed

## Requirements

- macOS 13.0 (Ventura) or later

## Installation

1. Download the latest `ShutdownSL.dmg` from [Releases](../../releases)
2. Open the DMG file
3. Drag `ShutdownSL.app` to your Applications folder
4. On first launch, right-click the app and select "Open" (required for unsigned apps)

## Usage

### Add a Rule

1. Click the ShutdownSL icon in the menu bar or Dock
2. Click the `+` button to add a new rule
3. Enter the WiFi network name (SSID)
4. Select the apps you want to close when connected to this WiFi
5. Enable the rule with the toggle switch

### Menu Bar

- Click the menu bar icon to see:
  - Current monitoring status
  - Current WiFi connection
  - Number of active rules
  - Toggle to enable/disable monitoring
  - Quick access to Settings

### How It Works

1. The app monitors your WiFi connection every 5 seconds
2. When connected to a WiFi that matches a rule, it automatically closes the specified apps
3. If an app cannot be closed gracefully, it will be force-terminated
4. You'll receive a notification if an app fails to close

## Building from Source

1. Clone this repository
2. Open the project folder in Terminal
3. Run:
   ```bash
   xcodebuild -project ShutdownSL.xcodeproj -scheme ShutdownSL -configuration Release build
   ```
4. The built app will be in `~/Library/Developer/Xcode/DerivedData/ShutdownSL-*/Build/Products/Release/`

## Privacy

- The app requires Location permission to detect WiFi network names (macOS requirement)
- No data is collected or sent anywhere
- All settings are stored locally on your Mac

## License

MIT License

## Author

Created with Claude Code
