# [There](https://there.pm)

[![Swift](https://img.shields.io/badge/Swift-F54A2A?logo=swift&logoColor=white)](#) [![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=F0F0F0)](#)

A native menubar app to track friends, teammates or city time zones on macOS.

```
brew install --cask there
```

![Screen-shot of the app](https://there.pm/app@2x.jpg)

- Add photos for people from X (Twitter), Telegram or pick locally
- Add any city without knowing the time zone
- Supports raw UTC offsets
- The list refreshes once per minute while open
- Ultra-low memory
- Written in Swift UI
- macOS 13.5 or later

## Using There 2.1

Starting with 2.1.1, There checks for updates in the background and installs them when you quit. Use **Check for Updates…** in the gear menu to check right away. **Automatic Updates** lets you turn checking and installation on or off separately.

Upgrading from 2.1.0 or earlier? [Download There.zip](https://github.com/dena-sohrabi/There/releases/latest/download/There.zip), quit There, and replace the copy in Applications once to enable future updates.

- **Menu bar:** Open **Settings → Menu Bar Clock → Choose Time Zone…** to search or browse without saving a clock first. You can also pick UTC or a saved zone, or right-click a clock and choose **Show in Menu Bar**. The selected time appears beside There’s icon and stays live when you use the time slider. Choose **Icon Only** to hide the time.
- **Organize:** Right-click a clock to move it up or down within its group, create a group, or move it between groups. Moving switches to manual order. Settings remembers the last sort mode.
- **Weather:** Choose **Settings → Weather** to opt in. Apple resolves saved cities; the selected provider receives rounded city coordinates, not contact names. Raw offsets and abbreviations are skipped. [Open-Meteo](https://open-meteo.com/) needs no key for noncommercial use. [OpenWeather](https://openweathermap.org/) and [WeatherAPI](https://www.weatherapi.com/) use your own key, stored in Keychain. Conditions refresh when enabled, at launch and at 8 AM local time while There runs, or with **Sync Weather Now**. The slider hides current conditions during time previews.
- **Raycast:** Enable **Share Clocks with Raycast** in There. In the `raycast` folder, run `npm ci` and `npm run dev`, then search Raycast for **Search Clocks**. Use the extension’s **Use There Preview** preference only for the isolated preview. Search names, cities, zones and groups, or copy a local time. The extension reads a local snapshot in There’s Application Support folder (`Raycast/clocks.json`), not the database. Disabling sharing removes that snapshot.

See the [detailed changelog](CHANGELOG.md) for everything that changed since 2.0.

## Roadmap

We want to keep the app as simple as possible. But here are the things we're considering for future versions:

- [ ] Widgets
- [x] Time slider to view future/past times
- [x] Auto-update
- [ ] Apple Script API for third-party integrations i.e. Raycast

## Publishing a Mac update

1. Increment both the marketing version and the build number. Sparkle compares build numbers.
2. Export a universal Developer ID archive, notarize it, and staple the ticket. Keep the original Sparkle key in Keychain under the account `pm.there.There.sparkle`. A replacement key will not verify against installed apps.
3. Run `bash scripts/prepare-update.sh /path/to/There.app /path/to/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin /path/to/new-release-folder`. Use the stapled app. The script packages it, signs the feed and archive, and verifies both with the public key in the app.
4. Attach **both** `There.zip` and `appcast.xml` to the draft GitHub release tagged `v<marketing version>`. Publish it as the latest stable release only after both assets are attached. Editing the feed or repackaging the app invalidates the signatures.
5. Download both assets from `https://github.com/dena-sohrabi/There/releases/latest/download/` and run `swift scripts/verify-update.swift /path/to/There.app/Contents/Info.plist /path/to/download-folder`.

## Contributions

Contributions are welcome! For simple fixes or improvements feel free to open a PR with the smallest change.

For features or improvements that add scope to the app or have user facing changes, please open an issue first to discuss your proposal.

If you want to tackle any of the items in the roadmap section, please also open an issue.

## License

This project is licensed under the [MIT License](LICENSE)
