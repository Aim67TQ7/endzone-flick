# Endzone Flick 2.0

Open EndzoneFlick.xcodeproj in Xcode. The EndzoneFlick scheme targets iOS and iPadOS 17 or later and embeds FlickWatch for watchOS 10 or later. FlickTV targets tvOS 17 or later. Each scheme uses the shared kick simulation, field renderer and run scoring. The iPhone and iPad app offers both Timing and Flick. Timing uses two presses. Lock horizontal aim first, then set distance to kick. Gold marks the coin. On Apple Watch tap the field and on Apple TV press Select. Watch and TV use Timing and store a local best. The Watch trophy and TV Leaderboard button open the shared standings.

Run bash test-physics.sh to exercise scoring, physics and timing. The Tests folder also contains simulator fixtures. Use a staging server for posting tests, since the shared leaderboard uses the live service. The API is deployed separately from the native app. Replacing the web game without its function would disable shared scores.

The original phone-only install script predates the embedded Watch target. Use the Xcode schemes for multi-platform builds. If changing the team or bundle ID, update the Watch companion settings and signing profiles together.
