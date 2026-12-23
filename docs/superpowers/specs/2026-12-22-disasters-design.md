# A map of disasters

## Why

The Earthquakes widget shows one kind. This one shows what's happening in the world: fires, storms, floods, volcanoes, tsunamis, tornadoes and earthquakes. Earthquakes stays as it is.

## Goals

- One symbol and one calm colour for each kind. The more serious ones are bigger, and orange or red.
- It moves like the other widgets: markers appear from west to east, storms spin, fires flicker, and a ring glides from one of the worst to the next while the words change. It waits while the pointer is over the widget.
- Point at an event to read about it, click it to fly there. Point at a kind in the key to see only those.
- Each kind can be turned off in the options.
- A source that's down doesn't take the others with it. A small note says what's missing.

## Non-goals

- Warning you. The data can be late.

## Sources, none of which needs an account

| Kind | From | Covers |
|---|---|---|
| Fires, storms, floods, serious volcanoes | GDACS, `xml/rss.xml` | The world |
| Other active volcanoes | NASA EONET | The world |
| Tsunamis | tsunami.gov, both centres | The Pacific, the Caribbean, North America |
| Tornadoes | api.weather.gov, tornado warnings | The US |
| Earthquakes from magnitude 5 | USGS | The world |

About 200 fires burn on any day. The worst fifteen are shown, at least five degrees apart.
EONET keeps old eruptions open for years, so only volcanoes reported in the past 30 days count: at most ten, four degrees apart.
EONET's own fires were left out: they were all in the US, and most were planned burns.

## Approaches

1. **A new widget** (picked).
2. More kinds in Earthquakes: that changes it for people who like it as it is.
3. A widget for each kind: most would show an empty map.

## Up close

A click on an event flies to it; a click beside it, or "World", flies back. A small button opens the event's page.

- The dotted map gives way to coastlines and borders, from Natural Earth at 1:50 million, simplified to about 2 km: 106 KB in the app.
- A storm shows where its winds pass 60, 90 and 120 km/h, its track, and where it's expected (dotted). A fire, a flood and a tornado warning show the ground they cover. The rest have no outline.
- One camera places everything, so markers, coasts and outlines move as one.

Kept light:

- Nothing is unpacked or drawn before someone zooms in. Then only what's in view, once, away from the main thread. During the flight it's only moved and scaled.
- An outline is asked for when its event is opened, and kept for a while.
- GDACS' list (about 700 KB) is only fetched again when it has changed.

## Droughts and solar storms

- **Droughts** come from GDACS with the ground they cover. They're off by default, and never count as urgent: they last for months. GDACS marks each ten days as over, so those updated in the past 30 days are shown.
- **Solar storms** have no place on the map. A small sun in the corner says what's going on, or that a storm is likely in the next three days. On a quiet day there's nothing. From NOAA's space weather scales, about 1 KB.
