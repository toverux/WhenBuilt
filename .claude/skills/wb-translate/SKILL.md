---
name: wb-translate
description: Translate the mod's `T` strings into its language tables in `mod/Localization/`. Use when a `T` string is added, reworded or removed, when adding a language, or when `bun tools/strings.ts --check` fails.
---

# Translating the mod's strings

Every change to a `T(5948020000xx, "English")` string reaches every language table of `mod/Localization/` in the same change: a string added or reworded is translated, a string removed is removed.
`bun tools/strings.ts` owns the tables' shape; the translator fills only their Translation column.

## 1. The strings owed

```
bun tools/strings.ts <Language>
```

Run it for each language already in `mod/Localization/`, or for the one being added (a name the game ships under `Local/`: `French`, `Schinese`, ...).
It adds new strings with an empty Translation, clears the translation of a string whose English changed, and drops removed ones.
Every row with an empty Translation is owed.

## 2. The game's terms

The game's strings are one table per language, `ID,Text,Translation,...`: unpack each with `python3 art/fpk.py "<game>/Local/<Language>.fpk" extract <dir> ""` into `<dir>/CurrentLanguage/Game.csv`.

- A mod string identical to a game string takes the game's id instead, `T(<game id>, "English")`: the game translates it in every language, and `strings.ts` leaves it out of the tables. Search the Text column for each new string's exact text first.
- Where a string points the player at something the game names (a building, a resource, a policy, a panel's row), the translation uses the game's term in that language, as the game writes it: find the term's row by its English Text, and read its Translation.

## 3. One translator per language

One agent per language, default model, in parallel, the briefing in the prompt:

- Where each string shows: an infopanel row's name, its rollover text, a hint line (`<left_click> Toggle`), a notification; how narrow a row name is.
- The `<...>` tags, verbatim, and what each shows (step 4's rule).
- The table's voice and terms: the agent reads the whole table first.
- The game's terms from step 2, and two sections of [`languages.md`](languages.md) pasted whole: Every language, and the language's own.
- Idiomatic prose, never word-for-word English; the `humanizer` skill over the longer strings.
- Edit the Translation column only, of the owed rows only.
- Report: the choices worth a second look.

Done when `bun tools/strings.ts --check` passes and a script, not an eye, passes every new translation:

- it holds the source's `<...>` tags byte for byte, as many of each, `<em>`/`</em>` pairs included;
- no character a **Banned** line of [`languages.md`](languages.md) lists, under Every language or its own;
- outside tags, no straight ' or ", no three dots, no em dash, en dash or spaced hyphen;
- French: U+00A0 before : ; ? ! and inside « », never a plain space or none.

## 4. Cross-review

Every new translation is read again by a second model and argued to agreement.
With the `codex` CLI installed (`codex --version` answers), the reviewer is Codex: [`codex-review.md`](codex-review.md) has the model probe, the commands and Codex's known turns; probe the model before dispatching.
Without it, the reviewer is a fresh agent per language, briefed as in step 3.
One moderator agent per language, in parallel, each with its own scratch directory: it judges each finding on the merits, applies what is right, disputes the rest with reasons, and resumes the same reviewer until no disagreement is open.

Done when each moderator reports no open disagreement and step 3's checks still pass.

## 5. See it in the game

The game reads a table only at startup, in the game's language.
For a new language, and wherever a translation is longer than its English in a row name or a hint line: set the game to that language, restart, open a configured site's panel, and look at `bash tools/game.sh shot <name> panel`.
Set the game back to English after.
