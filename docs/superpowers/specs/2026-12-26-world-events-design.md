# World events on a map

## Why

Disasters shows what goes wrong. This one shows what else happens: wars and elections, but also holidays, festivals, championships and launches.

## Goals

- 13 kinds in four groups: world and politics, celebrations, culture and tech, sport and sky. Each kind can be turned off; outbreaks start off.
- **Now** (today and tomorrow) or **the next 30 days**, switched on the widget itself.
- The ring goes from one to the next, starting with something of every kind. At most 40 at once.
- An event lights up its country. A holiday lights up every country that has it. While a new year goes around the world, midnight sweeps over the map.
- A click flies there, with two or three lines from Wikipedia. An eclipse shows its path.
- Wars are calm: muted, still, never first.
- Days that aren't confirmed say "usually late August", and never count as today.

## Non-goals

- Front lines, single concerts, local events.
- Tech conferences: the open list has cities, not places on a map.

## Sources, none of which needs an account

| Kind | From | Asked |
|---|---|---|
| Festivals, religious days, awards, fairs, summits, most competitions, eclipses, meteors | `docs/world-events.json` in this repository, with a copy in the app | Twice a day |
| Wars | Wikipedia's list of ongoing armed conflicts, its two upper tables | Once a day |
| Elections | Wikipedia's national electoral calendar | Once a day |
| Protests, other championships | Wikidata | Twice a day |
| Holidays of the coming week | Nager.Date | Twice a day |
| Outbreaks | World Health Organization | Twice a day, if turned on |
| Launches | The Space Devs | Every three hours |

Wikidata wasn't used for wars: it has many that ended years ago as ongoing.

## The list

Each row: kind, name, latitude, longitude, first day, last day, what to say when the days aren't confirmed, Wikipedia article, size 1 to 3. A `*` instead of a year is every year.
Changing the file on `main` changes it for everyone within a day. `scripts/pack-world-events.py` puts it into the app before a release.
