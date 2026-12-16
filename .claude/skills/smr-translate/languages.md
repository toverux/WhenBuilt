# What each language does differently

The conventions a translator or a reviewer needs and would not guess from the English.

## Every language

- **Term or practice.** A term is the game's name for something the player must find: a building, a resource, a policy, a panel row. Where a string points the player at one, write it as the game writes it in that language, odd or wrong: its words and capitals bind. Everything else is practice (typography, punctuation, grammar, register, capitalization, every generic word, even one the game also uses): write what a professional translator would, whatever the game does.
- `<...>` is a tag or a variable, copied verbatim: `<left_click>`, `<right_click>`, `<newline>`, `<right>`, `<hint>`, and every lowercase or CamelCase name (`<count>`, `<display_name>`, `<DisplayName>`). Text between `<em>` and `</em>` is translated, the tags kept around it.
- Typography is the language's own: its typographic quotes, the apostrophe ’, the ellipsis …, the no-break space U+00A0. Write no straight ' or ", no three dots, and no dash (em dash, en dash, a spaced hyphen): a colon, a comma or parentheses carry the clause instead.
- **Banned**: U+202F and U+2009 → U+00A0.
- The source's punctuation is deliberate: a colon stays a colon, a final period a final period, a label without one gets none.
- Capitalize as the language does: English Title Case becomes the language's sentence case, nouns aside where the language capitalizes them; a game term keeps the game's capitals.
  A category word the game also uses (upgrade, building, construction, resource) takes the language's case mid-sentence, even where the game's own strings capitalize it, the ones shown beside it included (`o aprimoramento`, `l’amélioration`).
- A row name or a hint line stays as short as the English. Where nouns decline, none follows a number variable: build the sentence so the number ends a clause ("…: <count>").

## Brazilian

- “ ” quotes, ‘ ’ inside them. No article before a setting name in prose.

## French

- « » with U+00A0 inside; U+00A0 before : ; ? !
- A setting name in prose is bare and capitalized.

## German

- „ “ quotes; a setting name in prose is bare, capitalized as the game writes it.
- A compound is joined or hyphenated, never split by spaces.

## Polish

- „ ” quotes; a setting name in prose is capitalized when it names the control.

## Russian

- « » quotes; no dashes even where Russian would put one: "это", a colon or a comma carries the clause.
- ё in the table's own prose (счётчик, её); a game term keeps the game's spelling.
- The game log is «лог-файл игры»: the game's «Журнал событий» is the History of Events panel.

## Schinese

- 模组 for mod; “ ” quotes, 《》 for titles, …… for the ellipsis, full-width ，：；！？（）.
- Spaces around Latin words and numbers.

## Spanish

- « » quotes, “ ” inside them.
- A change happens "en la versión" of the game, not "para".

## Turkish

- “ ” quotes. A variable takes no suffix, since its last vowel is unknown: build the sentence around it.
