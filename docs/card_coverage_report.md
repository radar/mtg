# Card parser coverage report

Measured against `data/oracle-cards-20260908210154.jsonl` (34,852 cards; tokens and basic lands excluded) with `script/card_coverage.rb`, which runs `Magic::CardParser::Coverage` on every card. Re-measure with `rake card_coverage` or `bundle exec ruby script/card_coverage.rb` (about a minute).

## Headline

**22.9% of cards (7,965 of 34,852) are fully parseable.** Vanilla cards count as parseable, which inflates the figure slightly.

Cards by number of unsupported lines (the last row is 5 or more):

| Unsupported lines | Cards |
|---|---|
| 1 | 18,564 |
| 2 | 6,575 |
| 3 | 1,284 |
| 4 | 343 |
| 5+ | 121 |

Most failing cards are one line away from parsing, so fixing a mechanic that is the *only* blocker unlocks cards directly.

## How to read the tool output

- `lines`: unsupported lines in a mechanic bucket. `cards`: cards with at least one such line. `sole`: cards whose only unsupported line is in that bucket, so fixing it fully unlocks them.
- Rows overlap, because a card with gaps in several mechanics appears in each.
- Buckets are first-match regexes in `MECHANICS` (plus `EFFECTS` and `TRIGGER_EVENTS` for the two split buckets) in the script. Counts are approximate. "Other" means no regex matched; use `--mechanic "Other (no mechanic regex)" --lines` to see what is in it.
- Useful flags: `--set CODE`, `--top N`, `--lines`, `--mechanic NAME`, `--csv tmp/gaps.tsv`, `--data PATH`.
- The `--csv` file is tab separated: card, mechanic, line, reason.

Caveats found while building it:

- `lib/magic/triggered_ability.rb` uses `Forwardable` without requiring it. The script requires it itself; `lib/magic.rb` should.
- `Magic::Oracle` loads whichever `data/*.jsonl` sorts first (currently the 288-card `mh3.jsonl`), so the script reads the newest `oracle-cards-*.jsonl` directly.
- If the working tree contains half-written parser files, the checker crashes with `NameError` and the run is invalid. The script prints the top crash reasons when this happens.
- `*/*` and similar power/toughness lines show up as unsupported lines (about 260 cards). That is a parser gap, not a real mechanic.

## Largest gaps by mechanic

| Mechanic | Cards | Sole |
|---|---|---|
| Other (no mechanic regex) | 5,095 | 2,635 |
| Counters (+1/+1, proliferate, outlast, ...) | 3,095 | 1,716 |
| Token creation | 1,914 | 1,084 |
| Damage / destroy / exile / bounce | 1,877 | 1,323 |
| Attack/block triggers | 1,824 | 1,062 |
| Static anthems ("get +N/+N") | 1,529 | 894 |
| Combat keywords (Partner, Fuse, Shadow, Fear, Daybound, Exalted, Delve, Flanking, Exploit, ...) | 1,459 | 526 |
| Upkeep/draw/main/end step triggers | 1,097 | 607 |
| Attack/block restrictions | 1,078 | 644 |
| Modal spells | 922 | 404 |
| Commander/companion/draft/Un-set rules | 885 | 378 |
| Draw/discard/mill/scry/surveil | 857 | 525 |
| Prowess/magecraft/storm/cast triggers | 839 | 434 |
| Replacement effects | 787 | 436 |

Activated abilities and dies/leaves/enters triggers are split by effect:

| Activated ability | Cards | Sole |
|---|---|---|
| other effect | 703 | 384 |
| add mana | 681 | 425 |
| regenerate / prevent / protect | 463 | 321 |
| bounce / return | 406 | 255 |
| pump / P-T change | 354 | 231 |
| draw / loot / scry / surveil / mill | 310 | 176 |
| destroy / exile / sacrifice target | 287 | 197 |
| damage | 278 | 215 |
| animate (becomes a creature) | 169 | 109 |
| grant keyword | 162 | 109 |

| Trigger | Cards | Sole |
|---|---|---|
| `~ enters`, other effect | 388 | 190 |
| `~ enters`, destroy / exile / sacrifice | 354 | 216 |
| `~ enters`, draw / look / scry / surveil | 273 | 167 |
| `~ enters`, bounce / return | 200 | 132 |
| `~ enters`, damage | 159 | 99 |
| `~ enters`, search library | 88 | 62 |
| `~ enters`, pump / P-T change | 85 | 58 |
| `~ dies`, bounce / return | 86 | 39 |

## Candidate 1: "Activated: add mana" (681 cards, 425 sole)

Existing rules `TapForMana`, `TapForManaChoice`, `TapForManaPerColor`, `TapForManaXOfChoice` and `TapForManaPerPermanent` cover the bare `{T}: Add ...` forms. The 681 failures are mostly a supported mana ability with an extra cost part or a trailing sentence. They fall into a few shapes.

**Cost shapes** (the cost before the colon):

- `{M}, {T}`: about 105. Filter-land style, for example "`{1}, {T}: Add one mana of any color`".
- `{T}, Sacrifice ~` and `{M}, {T}, Sacrifice ~`: about 44.
- `Sacrifice ~` alone, or `{M}, Sacrifice ~`: about 28. Treasure and Lotus Petal style.
- `{M}, Exile ~ from your hand`: 5.
- `Sacrifice a <type>` (creature, artifact, land, ...): a few dozen across many types.
- `TapForMana` already allows `{T}, Sacrifice a creature|artifact|land|enchantment`, so wider cost parsing should extend it rather than add a new rule.

**Trailing sentences** after "Add ...":

- "Spend this mana only to cast <X>": about 60 across variants (creature spell, instant or sorcery, artifact spells, "or activate abilities of ...", "of the chosen type"). It also appears as "can't be spent to pay generic costs" and "can't be spent to cast spells from your hand".
- "`~ deals N damage to you`": 28, combined with another cost shape.
- "Activate only once each turn": 12. "Activate only if <condition>": about 9.
- Riders: "Draw a card" (6), "You gain N life" (2), "When you spend this mana to cast a Dragon creature spell, scry N" (2).

**"Add" heads that do not parse, even with no tail:**

- "two mana in any combination of colors" (12)
- "two / three mana of any one color" (19)
- "one mana of the chosen color" (20) and "{c} or one mana of the chosen color" (10)
- "X mana of any one color, where X is ~'s power" (12), "an amount of {c} equal to ~'s power" (5)
- "one mana of any color that a land an opponent controls could produce" (7)

**Granted abilities** (about 25 lines): quoted grants such as "Lands you control have "{T}: Add one mana of any color."" and "Enchanted land has ...". These depend on the grant-ability machinery, not mana parsing.

**Suggested order:**

1. Extra cost shapes (`{M}, {T}` and `Sacrifice ~`): about 170 cards.
2. A "Spend this mana only to ..." tail as a mana restriction: about 60 cards.
3. Once-per-turn and "Activate only if" tails.
4. New "Add" heads (any-one-color multiples, chosen color, power-based amounts).

## Candidate 2: "Trigger ~ enters: destroy / exile / sacrifice" (354 cards, 216 sole)

| Pattern | Lines |
|---|---|
| Plain "destroy/exile target X", target filter fails | ~86 |
| "sacrifice ~ unless you ..." | ~54 |
| Intervening "if ..." | ~35 |
| Exile until `~` leaves the battlefield (O-Ring) | ~33 |
| "you may exile/cast/search ..." | ~32 |
| Destroy/exile "all ..." | ~25 |
| Player-targeted ("each opponent/player ...") | ~17 |
| "you may <cost>. If you do / When you do ..." | ~15 |

**Plain destroy/exile target** is the largest group. `Effects::DestroyTarget` matches `Destroy #{PermanentTarget::PATTERN}`, so the failures look like gaps in that shared target filter, which would help every effect that uses it. Examples of failing target shapes (not yet checked against `PermanentTarget`):

- negated color: "nonblack creature"
- keyword qualifier: "creature with defender"
- "nonbasic land", "noncreature artifact"
- lists: "artifact, enchantment, or land"
- "up to one" and "up to two ... artifacts and/or enchantments"
- "with mana value N or less" and "mana value N or greater"
- "that was dealt damage this turn"
- "an opponent controls" combined with a qualifier

**Sacrifice ~ unless:** `Effects::UnlessPay` accepts `pay {M}`, `pay N life`, `discard a card` and `sacrifice a <type>`. The failures are variants of the cost: return a land or creature to its owner's hand, discard a creature or land card, discard a card at random, "{U} was spent to cast it", "it escaped", "an opponent was dealt damage this turn". About 10 are near-copies.

**O-Ring:** `Effects::ExileUntilLeaves` exists. Failures are the same target-filter shapes as above.

**Suggested order:**

1. Extend `PermanentTarget::PATTERN` for the shapes above, then re-measure.
2. Extend `UnlessPay` cost variants.
3. Intervening "if" and "you may <cost>. If you do" triggers.

## Other sizeable buckets to look at later

- "Other" (5,095 cards) still holds many unclassified shapes. Mine it with `--mechanic "Other (no mechanic regex)" --lines` and add regexes.
- Combat keywords (1,459 cards): many are single keywords with no rule at all (Partner 70, Fuse 44, Shadow 39, Fear 37, Daybound 37, Nightbound 36, Exalted 35, Delve 29, Horsemanship 27, Flanking 27, Exploit 25, Bushido 25). Each is a small, self-contained rule.
- Landwalk (125 cards, 76 sole): one rule covers all of them.
- Regenerate / prevent / protect activated abilities (463 cards, 321 sole).
- Planeswalker loyalty abilities (316 cards, only 35 sole): blocked mostly by their effects, not the loyalty syntax.
