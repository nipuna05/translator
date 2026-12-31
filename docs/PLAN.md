# Plan and decisions

## Decisions

| Topic | Choice | Why |
| --- | --- | --- |
| Framework | Flutter | One codebase for all five targets |
| Online service | Free (MyMemory) | No key or cost. Replace by implementing `OnlineTranslator` |
| Languages | 23 | All 23 are built in for 457 words; other words come from online |
| Added words | On the device only | Works offline, no server or login |
| Text | Words and short phrases | Dictionary style, up to 200 characters |
| Meaning model | One entry per meaning, many languages | Any direction from the same data |

## Layout

- `lib/models` entry and language list
- `lib/services` local directory and online lookup
- `lib/screens` translate, add/edit word, my words

## Next steps

1. Have native speakers check the built-in words and pronunciations.
2. Grow the built-in dictionary from a licensed word list.
3. App icon and store publishing.
4. Later, if wanted: a paid translation service, shared words between users and
   voice input.
