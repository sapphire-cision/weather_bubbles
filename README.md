# Weather Bubbles

An iOS prototype that shows the forecast along a route at the time you would reach each point, for a drive or a hike. It runs as a standalone app and as an iMessage extension, so two people can pick a departure time together in a Messages thread.

<img src="docs/screenshot.png" alt="Weather Bubbles plan screen: a route from Navarro to Mendocino Headlands with rain bubbles along it, a red route band, and a suggested later departure" width="320">

## What it does

- Asks Apple Maps for a route between two preset places, then samples about eight points along it, spaced by travel time.
- Fetches an hourly forecast for every point in one Open-Meteo request (no API key) and reads each point's conditions at your arrival time there.
- Draws a bubble per point: a sky symbol, a water level that rises with rain chance, a rim colored by wetness, and a wind badge when wind reaches 25 km/h.
- Groups the route into dry, fog, showers, and rain stretches and summarizes them in one line ("Dry the whole way", or the times a wet stretch starts and ends).
- Scores every departure in 15-minute steps over the next 36 hours, shows the scores as a strip under a slider, and suggests the best window. Dragging the slider needs no new fetch.
- In Messages, sends the plan as a live card. The whole plan travels in the message URL, so there is no server, and replies update the same card.

## Requirements

- macOS with Xcode 26 or later (the code calls an iOS 26 MapKit API behind an availability check). Last built with Xcode 27.2.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) to generate the Xcode project: `brew install xcodegen`.
- An iPhone simulator. The deployment target is iOS 17; the app has been run on an iOS 27.2 simulator.
- Network access for Apple Maps routing and Open-Meteo.

## Build and run

The Xcode project is generated from `project.yml` and is not committed, so `project.yml` is the only spec and there is no generated file to merge.

```sh
xcodegen generate
open WeatherBubbles.xcodeproj
```

Pick the `WeatherBubbles` scheme and an iPhone simulator, then run. The app opens on a demo route from Navarro to Mendocino Headlands in Mendocino County, California. Launch arguments `-messagesPreview` (shows the Messages card and drawer at their real sizes inside the app) and `-useBestTime` (starts on the suggested departure) help with screenshots.

To try the extension, run the app once, open Messages in the simulator, and pick Weather Bubbles from the apps menu.

Simulator builds need no signing team. For a device, set `DEVELOPMENT_TEAM` in `project.yml` to your Apple team ID and change the `dev.weatherbubbles` bundle IDs to a prefix you own (also the extension ID in `UITests/MessagesFlowTests.swift`), then run `xcodegen generate` again.

## Tests

Core logic, no simulator needed:

```sh
cd Packages/BubbleCore
swift test
```

UI tests drive the app and the Messages app in a simulator and need network:

```sh
xcodegen generate
xcodebuild test -project WeatherBubbles.xcodeproj -scheme WeatherBubbles \
  -destination 'platform=iOS Simulator,name=<an installed iPhone simulator>'
```

`DemoWalkthroughTests.testRainScrub` is a demo-recording script and skips itself unless `TEST_RUNNER_DEMO_SCRUB=from,to` is set.

## Architecture

```
App/                     host app; runs the plan screen standalone
MessagesExtension/       MSMessagesAppViewController: transcript card, compact and expanded drawers, send
Packages/BubbleCore/
  Sources/BubbleCore/    platform-neutral logic, unit tested
    Geo, Route           coordinates, haversine distance, time-spaced route sampling
    Forecast, OpenMeteo  hourly conditions, interpolation between hours, the Open-Meteo client
    Sky, Segments        sky category per bubble, wetness stretches along the route
    Scoring, Trip        per-point and per-trip scores, score curve over departures, best window
    Plan                 the shared plan and its URL encoding for MSMessage
  Sources/BubbleUI/      SwiftUI views and the observable PlanModel, shared by app and extension
UITests/                 simulator walkthrough and Messages extension checks
project.yml              XcodeGen spec for the app, extension, and UI test targets
```

`PlanModel` asks MapKit for the route, samples it with `RouteSampler`, fetches forecasts with `OpenMeteoClient`, and builds a `Trip`. Everything after that, including bubbles at a new departure time, the score curve, and the best window, is computed from the `Trip` without another request. Missing forecast fields stay nil: a bubble with no forecast is drawn as a dashed "?", and a departure with any unscored point gets no score.

## Known limits

- A prototype, run only in the iOS simulator so far.
- Places come from a fixed list of six presets in Mendocino County; there is no search.
- Sampling assumes constant speed along the route, because MapKit returns only a total travel time.
- The scoring weights are a first guess and have not been tuned or evaluated with users.
- Forecast horizon is three days of Open-Meteo data, and departures are limited to the next 36 hours.
- UI automation can confirm the extension is listed in Messages and launches, but in the iOS 27.2 simulator the drawer does not appear under XCUITest, so the drawer and send flow were checked by hand.
- The app does not display weather data attribution in its UI (see below).

## Data and license

Weather data comes from [Open-Meteo](https://open-meteo.com/), whose data is licensed under CC BY 4.0 and whose free API is for non-commercial use. Routing and map tiles come from Apple MapKit, and icons are Apple SF Symbols drawn by the system. The screenshot contains Apple Maps imagery.

Code is under the MIT License; see [LICENSE](LICENSE).
