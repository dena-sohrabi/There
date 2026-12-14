# There for Mac

Changes since [2.0.0](https://github.com/dena-sohrabi/There/releases/tag/v2.0.0) · December 13, 2026

## Unreleased · Fixes

- **Dialogs stay in the window.** New Group, Raycast sharing and error messages no longer close the menu bar window and open in a corner of the screen with buttons that ignored clicks.
- **Grouped clocks keep time.** Clocks inside a group stopped updating, including when you moved the time slider.
- **Weather is more reliable.** There remembers where each city is instead of looking up every city with Apple at each launch, which failed for longer lists. Clocks saved under an older zone name, such as Europe/Kiev, now get weather and flags too. A list change no longer cancels **Sync Weather Now** partway, and the status counts every city that's missing weather.
- **Choose °C or °F.** In **Weather…**, set Temperature to Celsius, Fahrenheit, or Automatic, which follows your Mac’s region. With weather on, rows show the city without the country, so the conditions fit.
- **The list animates.** Added, deleted, moved, regrouped and re-sorted clocks slide into place instead of jumping. A clock you just added or edited is scrolled into view and briefly highlighted. The time slider, dialogs and the empty state ease in and out, and going back from a form slides the list in from the left.
- **Clearer menus and search.** Menu Bar Clock lists “Los Angeles” or “UTC+5:45” instead of raw zone names and marks your Mac’s zone. Search merges duplicate cities, shows a spinner while Apple’s results load, and says when nothing matches. Fixed-offset zones list as their real offset: Etc/GMT+5 shows as UTC-5.
- **Smaller fixes.** The time slider no longer overlaps the last row. Clocks added while sorting manually appear in a stable order. **Share Anonymous Analytics** is now in the gear menu, so you can change it after setup. Names that are only spaces show the city.
- **Raycast:** the extension drops its internal preview setting and explains how to allow access when macOS blocks it.

## [2.1.2](https://github.com/dena-sohrabi/There/releases/tag/v2.1.2) · Choose any menu bar clock

Previously, UTC could be your only time zone in the menu until you saved another clock. You can now choose a zone independently of your list.

1. Click the gear, then **Menu Bar Clock → Choose Time Zone…**.
2. Browse the available zones, or type a city, time zone, abbreviation, or UTC offset. Use the arrow keys and Return to select a result.
3. The time appears next to the There icon. Choosing a zone this way leaves your list unchanged.

Your Mac’s zone, saved zones, and the current selection are shortcuts in the same menu. Duplicate identifiers are combined. Choose **Icon Only** to hide the time.

## [2.1.1](https://github.com/dena-sohrabi/There/releases/tag/v2.1.1) · Automatic updates

- There checks for updates in the background. By default it can download an update and install it when you quit.
- Use **Check for Updates…** in the gear menu to check immediately. Under **Automatic Updates**, you can keep checks enabled while turning automatic installation off.
- Sparkle verifies the signed update feed and the downloaded archive before extraction.
- **Already on 2.1.1?** You can get 2.1.2 from the gear menu. **On 2.1.0 or earlier?** [Download There.zip](https://github.com/dena-sohrabi/There/releases/latest/download/There.zip), quit There, replace the app in Applications, and open it once to enable future updates.

## [2.1.0](https://github.com/dena-sohrabi/There/releases/tag/v2.1.0) · Clocks, planning, and organization

### A second time in the menu bar

- Right-click a person or city and choose **Show in Menu Bar**. The icon and time stay visible when the list closes, without a GMT label taking up space.
- Pin a different clock to switch zones. Use **Remove from Menu Bar** on the selected row to return to the icon alone.
- The pinned clock continues to show the current time while you preview another hour in the list.

### Find a time to meet

- Click the clock button beside the gear. Move the slider in half-hour steps to compare times throughout the day.
- Times, offsets, sorting, and day or night badges all use the same preview instant. Digits animate as the time changes. Close the slider or dismiss the window to return to now.
- Clock formatting follows the Mac’s 12- or 24-hour preference. VoiceOver can announce a different local day for clocks across midnight.

### Groups and sorting

- Right-click a row and choose **Move to Group → New Group…**. Assign clocks to an existing group or remove them from it. Ungrouped clocks appear under **Other** while groups exist.
- **Move Up** and **Move Down** rearrange clocks within a group and switch sorting to **Manual**.
- **Sort Order** remembers **Earliest First**, **Latest First**, or **Manual** across launches. Time-based sorting uses the display name to break ties. Deleted clocks drop out of the saved order and groups.

### City search and time accuracy

- Search handles partial names and accents. Both “Zurich” and “Zürich” find the Swiss time zone. A partial search such as “Chin” can find Shanghai.
- Built-in time zones, abbreviations, and fixed offsets appear immediately. Additional place results arrive from Apple. Changing the query cancels older lookups and clears stale results.
- Exact offset matches take priority. Fixed offsets stay fixed, while named zones follow daylight saving changes. Half-hour and quarter-hour differences retain their precision, including Nepal’s UTC+5:45.
- An unrecognized zone shows a dash instead of silently displaying your own local time. Failed location lookups give you another chance to select a result.

### Optional weather

- Choose **Weather…** in the gear menu. Open-Meteo works without a key for noncommercial use. OpenWeather and WeatherAPI use your own API key, stored in Keychain.
- Saved cities can show a temperature in Celsius and a short condition. Current weather is hidden during time previews. Abbreviations and fixed offsets are skipped.
- Refresh when enabling weather, at launch, or with **Sync Weather Now**. There also schedules a refresh at 8 AM local time while running and reports locations it could not update.
- There looks up cities with Apple and sends the provider coordinates rounded to two decimal places. Contact names are excluded from the weather request.

### Optional Raycast extension

- Enable **Share Clocks with Raycast**, confirm sharing, and [install the extension separately](https://github.com/dena-sohrabi/There/tree/v2.1.2#using-there-21).
- **Search Clocks** finds people, cities, groups, and time zones. Copy the local day and time or the time zone identifier. Results refresh each minute while the command is open.
- Sharing creates a local snapshot of names, cities, groups, and zone identifiers. It omits photos and database IDs. Turning sharing off removes the snapshot.

### Window, photos, and controls

- The menu bar window uses native glass and system corners on macOS Tahoe and newer. Older supported versions retain a translucent background.
- Rows fade behind the bottom controls. A circular cutout separates day and night badges from flags and profile pictures.
- Profiles accept X and Telegram handles with or without an initial @. There validates handles and downloaded images, cancels stale requests, and reports failed imports. You can still choose a local photo in Finder.
- Photos are resized to a maximum of 256 pixels on the longest side and cached. Replacing or deleting a photo cleans up its file. If saving fails, There keeps the previous photo. Older photo references remain readable.
- A delayed flag lookup no longer overwrites a newer city choice. Save, load, and delete failures have clearer feedback.

### Startup, privacy, and background work

- **Launch at Login** uses the macOS login item service, reflects its current status, and can open System Settings when approval is needed.
- Setup validates email, prevents duplicate submissions, and reports signup errors. **Skip** remains available. Sharing anonymous usage analytics is opt-in.
- The clock list refreshes once per minute while open and stops refreshing when closed. A pinned clock keeps its own minute refresh. There reuses date formatters and responds to system time, locale, and time zone changes.
- Saved clocks load through a shared database observation. If opening or reading the database fails, you can retry.

### Compatibility and remaining reports

These builds support Intel and Apple silicon Macs running macOS 13.5 or later. The [intermittent CPU report](https://github.com/dena-sohrabi/There/issues/14) and [X profile photo report](https://github.com/dena-sohrabi/There/issues/7) remain open. This series also does not restore a [version 1 download](https://github.com/dena-sohrabi/There/issues/6).
