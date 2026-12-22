# A map of disasters

## Why

The Earthquakes widget shows one kind. This one shows what's happening in the world: fires, storms, floods, volcanoes, tsunamis, tornadoes and earthquakes. Earthquakes stays as it is.

## Goals

- One symbol and one calm colour for each kind. The more serious ones are bigger, and orange or red.
- It moves like the other widgets: markers appear from west to east, storms spin, fires flicker, and a ring glides from one of the worst to the next while the words change. It waits while the pointer is over the widget.
- Point at an event to read about it, click it for its page. Point at a kind in the key to see only those.
- Each kind can be turned off in the options.
- A source that's down doesn't take the others with it. A small note says what's missing.

## Non-goals

- Warning you. The data can be late.
- Droughts: they last for months and cover whole regions.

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
