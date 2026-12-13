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

- **Menu bar:** Choose UTC or a saved zone under **Settings → Menu Bar Clock**, or right-click a clock and choose **Show in Menu Bar**. The selected time appears beside There’s icon and stays live when you use the time slider. Choose **Icon Only** to hide the time.
- **Organize:** Right-click a clock to move it up or down within its group, create a group, or move it between groups. Moving switches to manual order. Settings remembers the last sort mode.
- **Weather:** Choose **Settings → Weather** to opt in. Apple resolves saved cities; the selected provider receives rounded city coordinates, not contact names. Raw offsets and abbreviations are skipped. [Open-Meteo](https://open-meteo.com/) needs no key for noncommercial use. [OpenWeather](https://openweathermap.org/) and [WeatherAPI](https://www.weatherapi.com/) use your own key, stored in Keychain. Conditions refresh when enabled, at launch and at 8 AM local time while There runs, or with **Sync Weather Now**. The slider hides current conditions during time previews.
- **Raycast:** Enable **Share Clocks with Raycast** in There. In the `raycast` folder, run `npm ci` and `npm run dev`, then search Raycast for **Search Clocks**. Use the extension’s **Use There Preview** preference only for the isolated preview. Search names, cities, zones and groups, or copy a local time. The extension reads a local snapshot in There’s Application Support folder (`Raycast/clocks.json`), not the database. Disabling sharing removes that snapshot.

## Roadmap

We want to keep the app as simple as possible. But here are the things we're considering for future versions:

- [ ] Widgets
- [x] Time slider to view future/past times
- [ ] Auto-update
- [ ] Apple Script API for third-party integrations i.e. Raycast

## Contributions

Contributions are welcome! For simple fixes or improvements feel free to open a PR with the smallest change.

For features or improvements that add scope to the app or have user facing changes, please open an issue first to discuss your proposal.

If you want to tackle any of the items in the roadmap section, please also open an issue.

## License

This project is licensed under the [MIT License](LICENSE)
