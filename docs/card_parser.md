# Card Parser

Split out of `CLAUDE.md`. Read this before changing anything in
`lib/magic/card_parser/`, `lib/magic/card_parser.rb` or `lib/magic/card_generator.rb`.

## Usage

```bash
printf 'Name {cost}\nType — Sub\nrules\nP/T\n' | bundle exec rake parse_card
```

writes `lib/magic/cards/<name>.rb` from plain card text (`Magic::CardParser` →
`Magic::CardGenerator`). The task forces stdin to UTF-8 so the `—` in type lines and
chapters parses under a C locale. Unrecognised rules text raises `UnsupportedCard`.

Supported card kinds: creature (also Artifact/Enchantment Creature), instant,
sorcery, enchantment, artifact (incl. legendary), legendary Planeswalker (see below), Kindred artifact/enchantment/instant/
sorcery (`type T::Kindred, T::Artifact, T::Creatures[...]`), Equipment (needs an `Equip` line),
Aura (needs an `Enchant` line), Saga (needs chapter lines), land and basic land.
Instants and sorceries need effect lines or a modal block.
A planeswalker is written with a final `Loyalty: N` line where a creature has its P/T, needs a `Legendary Planeswalker — <Subtype>` type line and at least one loyalty ability, and generates a `class X < Planeswalker` (`card_name`, `planeswalker`, `cost`, `loyalty`) like the hand-written ones, not a DSL block. `Rule::PERMANENT_KINDS` includes `:planeswalker`, so static abilities, triggers and activated abilities are accepted too (only the static-ability case is spec'd). Other type lines/subtypes
raise `UnsupportedCard`.

Mana costs may use hybrid symbols: `{G/U}` → `blue_or_green: 1`, the key
`Costs::Parsers::Mana` uses. Names with hyphens become separate words (`First-Year` →
`FirstYear`, `first_year`), like the hand-written cards and the specs' `Card()` helper.

A leading ability word on any rules line ("Vivid — ", "Landfall — ") is dropped.

Parenthesised reminder text is stripped before parsing, and the card's own name in
rules text is replaced with `~`, as is "this creature" / "this artifact" / "this
permanent" etc., which current card text uses instead of the name.

## Rules (one per rules-text pattern)

Header, type line and P/T live in `card_parser.rb`; each rules-text pattern is one
file in `lib/magic/card_parser/rules/`: a `Data.define` class that `include Rule`,
found by glob, no registration. Add a mechanic = one rule file +
`spec/card_parser/rules/<rule>_spec.rb`.

- Write rule classes as `class X < Data.define(...)`, not `X = Data.define do ... end`:
  constants in a `Data.define` block leak to the enclosing `Rules` module.
- A rule implements `.parse(line)` (instance or nil) and, for nested classes, `hook`
  (`:static_abilities`/`:activated_abilities`/`:etb_triggers`/`:ltb_triggers`/
  `:death_triggers`/`:event_handlers`/`:graveyard_abilities`), `class_base_name`, `class_source(name)` (plus
  `handled_event` for event handlers).
- A rule can instead supply `body_source` (raw Ruby for the class reopening, e.g.
  `enchant "Creature"`) or `dsl_lines` (lines for the DSL block, e.g. `equip [...]`).
- `kinds` limits a rule to some card kinds; `Rule::PERMANENT_KINDS` lists the kinds
  that become permanents.
- `.merge(rules)` combines every instance one card produced (several keyword lines,
  saga chapters, a modal block) or splits one (a static buff with both a P/T change and
  keywords becomes two static abilities).
- Several triggers on one event are fine: the generator emits
  `{ Event => [Trigger1, Trigger2] }` (`Permanent#dispatch_event_handlers` takes an
  array).

What the rules cover:

- `SpellEffect`: an instant's or sorcery's effect lines, merged into one `EffectList`.
- `Modal`: "Choose one —" plus "• <effects>" lines → a `ModeN < Mode` class per bullet
  and `modes Mode1, ...` plus `choose_modes N` ("one" 1, "two" 2, "one or both" `1..2`,
  "one or more" `1..<modes>`), which `Actions::Cast` enforces.
- `Trigger`: "<trigger>, <effects>" from its `KINDS` table, one `Kind` row per
  trigger (pattern, class name, `TriggeredAbility` base, hook, event,
  `should_perform?` condition, allowed card kinds). "When" and "Whenever" are
  interchangeable. Rows: ~ enters, ~ enters or attacks (`merge` splits it into an enters
  trigger and an attacks trigger with the same effects), ~ enters or dies (same, with a dies trigger), ~ dies, ~ leaves the
  battlefield, a/another creature [you control / an opponent controls] dies, a/another
  creature is exiled from the battlefield (`Events::LeftTheBattlefield` to exile), another
  creature you control enters, landfall, you / an opponent / a player gain(s) life
  (`Events::LifeGain`), your upkeep, beginning of combat on your turn
  (`Events::BeginningOfCombat`), your end step [`, if another creature entered the battlefield under your control this turn`], each end step [`, if you put a counter on a creature this turn`], ~ attacks, you attack
  (`event.active_player == controller && event.attacks.any?`), ~ deals combat damage
  to a player (`Events::CombatDamageDealt`), the last <type> counter is removed from ~
  (`Events::CounterRemoved`; the type must be one `Magic::Counters[]` knows), and you
  cast a <type>[ or <type>] spell (`non<type>` → `!spell.type?`), you cast a spell during an opponent's turn (`you? && !controllers_turn?`), your first main phase
  (`Events::FirstMainPhase`), ~ becomes tapped (`Events::PermanentTapped`), and the
  creature-type-qualified forms: another <Type> [or <Type>] you control dies, a <Type>
  creature you control dies, [~ or] another <Type> [or <Type>] you control enters (the
  types are any in `Magic::Types::Creatures`; `TYPE_CHECK` renders
  `event.permanent.type?("Goblin")`). A new trigger is one row. A leading ability word ("Landfall — ") is dropped. "When ~ is turned face up"
  isn't supported: the engine has no face-down permanents (morph, disguise,
  manifest).
- `Chapter`: saga chapters (`I — ...`, `II, III — ...`), merged into
  `ChapterN < Saga::ChapterAbility` classes and `def chapters`; chapters must be
  I, II, III... without gaps.
- `ActivatedAbility`: "<costs>: <effects>[ Activate only as a sorcery.]". Costs go to
  `Costs::Parser` as a `costs "..."` string (`~` → `{this}`; only mana, `{T}`,
  `Sacrifice ~`/`a creature`, `Exile ~`, `Discard a card`, `Remove N <type> counters from ~` [`and sacrifice it`,
  as a second cost; the type must be one `Magic::Counters[]` knows]); the sorcery restriction
  becomes `requirements_met? = game.can_cast_sorcery?(controller)`. and "Activate only once each turn." becomes `once_each_turn`. Mana abilities
  stay with the TapForMana rules, since "Add ..." isn't an effect.
- `StaticBuff`: "[Other] creatures you control get +N/+N[ and have <keywords>]." /
  "... have <keywords>.", and the same for "Equipped creature" (Equipment only) and
  "Enchanted creature" (Auras only) and "~" (a creature buffing itself) →
  `PowerAndToughnessModification` / `KeywordGrant` static abilities
  (`applicable_targets { ... }`, or `applies_to_target` for the attached creature). A
  line with both becomes two abilities. "... as long as <condition>" adds `conditions { }`
  from `Condition` (`lib/magic/card_parser/condition.rb`: you control a/another <type>,
  N or more <types>, no [other] <types>; it's [not] your turn; you have no cards in hand;
  you have / an opponent has N or more/less life; N or more cards in your graveyard;
  ~ is tapped/untapped/equipped/enchanted). "gets +N/+N for each <thing>" uses `Count`
  (`lib/magic/card_parser/count.rb`: "[other] <type> you control", "card in your hand",
  "[<type>] card in your graveyard") and renders `def power_modification = N * <count>`,
  recomputed with continuous effects. `TribalLord` handles
  "Other <type>s you control get +N/+N."
- `AttachedRestriction`: "Enchanted/Equipped creature can't attack [or block] / can't
  block / can't become untapped / doesn't untap during its controller's untap step /
  can't have counters put on it / its activated abilities can't be activated", clauses
  joined by "and" or commas → methods on the Attachment card (`can_attack?`,
  `prevents_untapping?`, `prevents_counters?`, ...), which `Permanent` checks.
- `CantBeCountered`: "This spell can't be countered." → `cant_be_countered`
  (`Card#can_be_countered?` false, which `Effects::CounterSpell` checks).
- `CostReduction`: "[<type>[ and <type>] / non<type>] spells you cast cost {N} less to
  cast." → a `ManaCostAdjustment` static ability.
- `BlockingRestriction`: "~ can't block." / "~ can't be blocked." → `can_block?` /
  `can_be_blocked?` returning false, which `CombatPhase#can_block?` checks.
- `EntersWithCounters`: "~ enters with N <type> counters on it." (+1/+1 on creatures,
  or any type `Magic::Counters[]` knows, e.g. time) → the
  `enters_with_counters "+1/+1", N` class macro (`Card#entering_counters`, added by
  `Permanent.enter` before the permanent enters).
- Lands: `EntersTapped` (→ `enters_tapped`), `TapForMana`, `TapForManaPerPermanent`,
  `TapForManaPerColor` ("{T}: For each color among permanents you control, add one mana
  of that color."),
  `TapForManaChoice` ("{T}: Add {W} or {U}.", "{R}, {G}, or {W}", "one mana of any
  color" → `choices ...`; "any color in your commander's color identity" →
  `def choices = controller.commander.color_identity`).
- `TokenDoubler`: "If an effect would create one or more tokens under your control, it
  creates twice that many of those tokens instead." → `ReplacementEffect::TokenDoubler`
  registered on `Effects::CreateToken` (see `AnointedProcession`).
- `CounterAmountChange`: Vorinclex's "If you would put one or more counters ... twice that many" and "If an opponent would ... half that many ... rounded down" → `ReplacementEffect::CountersYouPutDoubler` / `CountersOpponentPutHalver` (both variants merge into one `replacement_effects` method built from their `registrations`; see `VorinclexMonstrousRaider`).
- `Keywords`: a line of comma-separated keywords → `keywords :flying, ...`. Keywords
  with a value: toxic N and hexproof from <colour> go into the same `keywords` call as
  objects (`Keywords.list` takes `Keyword` instances as well as symbols); ward {N} /
  ward—pay N life → `ward generic:`/`ward life:`; protection from <colour>[ and from
  <colour>], multicolored or a card type (plural) → `protections [...]`; kicker,
  flashback and cycling with a mana cost → `kicker_cost`, `flashback Costs::Mana.new(...)`,
  `cycling`. Ward, protection, kicker, flashback and cycling each allow only one per
  card; other costs (ward—discard, kicker—sacrifice, landcycling) are unsupported.
  `Keywords.phrase` (used by pumps and static buffs) still reads only the plain keywords
  in `KNOWN` ("flying, first strike, and haste").
  Hexproof and hexproof from don't stop targeting yet (roadmap E2), so their specs only
  check that the keyword is there.
- `StaticBuff` also reads "Equipped/Enchanted creature gets +N/+N and is all creature
  types." (`merge` splits off `def grants_all_creature_types? = true` as a body).
- `Trigger` also takes an intervening "if" ("At the beginning of your upkeep, if you have 5 or less life, you gain 3 life."): `INTERVENING_IF` splits it off and `Condition.parse` renders it into `should_perform?` (`source` becomes `actor`, and a kind with no condition of its own gets `super && (...)` so the base class's check, e.g. "your upkeep", stays). It is checked when the trigger fires only, not again on resolution (rule 603.4). A condition `Condition` doesn't know leaves the line unparsed. `Condition` also reads "there are N or more <creature/land/enchantment> cards in your graveyard" and "~ has N or more <counter> counters on it".
- Counter types: `Magic::Counters[]` knows a fixed set (+1/+1, -1/-1, lore, ...), and makes a class (`Counters::Spore`) for any other single lowercase word on first use (`Counters.const_missing` too, so generated code naming `Counters::Spore` loads in a fresh process). A `+N/+N` shape it doesn't know still raises `Unknown counter type`, which the parser reads as "not supported".
- `UnlessPay` effect: "Sacrifice ~ / Tap ~ unless you pay {W}{W} / pay N life / discard a card / sacrifice a <type>." → `Choice::UnlessPay` (a `Choice::May`): resolve it with `game.resolve_choice!` (mana paid automatically, or `payment:` as for `Costs::Mana#pay`; a card or permanent for discard/sacrifice), decline with `game.skip_choice!`; declining or being unable to pay applies the penalty.
- Also: `Equip`, `Enchant`.
- `LoyaltyAbility`: a planeswalker's "+1: ...", "−3: ...", "0: ..." lines (also `-` and `–` for the minus) → one `LoyaltyAbilityN < LoyaltyAbility` per line with `def loyalty_change = N`, plus `def loyalty_abilities`. Effects render like an activated ability's (`spell_source(this: "source")`, so targets are chosen on activation). `−X` abilities aren't supported.

## Effects

One-sentence game effects are reusable classes in `lib/magic/card_parser/effects/`
(`include Effect`; `.parse(text)`, `target_choices`, `resolve_call`; `definitions`
returns Ruby for a constant the call needs, e.g. `CreateToken`'s `Token.create`
class). Current effects: damage to a target or each opponent, draw, gain/lose life,
destroy/exile/tap/untap/bounce target (`PermanentTarget`: [another] target
creature/artifact/enchantment/land/[nonland] permanent [you control / an opponent
controls]; "another" leaves out `Effect::THIS`; also "tapped" / "attacking", "artifact or
enchantment" / "artifact or creature" / "creature or enchantment" (`PermanentTarget::UNIONS`),
and "with flying" / "with mana value N or greater|less" (`PermanentTarget::WITH`, rendered
as a `.select { ... }`), which `~ deals N damage to target tapped creature` uses too), counter target [<type>/non<type>] spell
(targets `game.stack.spells`), mill, search your library for a basic land/land/creature
card (onto the battlefield [tapped] or into your hand; a `Choice::SearchLibrary` choice
point), flicker ("exile <target>, then return that card to the
battlefield under its owner's control"), discard, +1/+1 counters on a target, each
creature you control or ~, until-end-of-turn pumps and
keyword grants for ~ / a target creature / [other] creatures you control, optionally
"for each <thing>" before or after "until end of turn", counted once as it resolves
(`Pump`, with `Count.parse(text, this: Effect::THIS)`),
return target [type] card from your graveyard to your hand, put target [type or type] card
from a/your graveyard onto the battlefield under your control (`Reanimate`), each opponent
sacrifices a [type or type] (`EachOpponentSacrifices`; its `SacrificeChoice` class comes from
`definitions`; "with the greatest mana value among ... they control" limits each player's choices
to the permanents tied for the highest mana value), "[Then] discard a card at random unless you pay
{E}{E}" (`DiscardAtRandomUnlessPayEnergy`: a `Choice::PayEnergyOrDiscardAtRandom` where declining
discards; with too little energy it discards at once via `choice_prelude`), "double the number of +1/+1
counters on each creature that had a +1/+1 counter put on it this way" (`DoubleCounters`, same as "that
creature": the earlier effect's one target), search your library for a basic land / <Type> card(s) onto the battlefield
[tapped], then shuffle (`SearchLibrary`, a choice effect), put a <type> counter on ~
(`AddCounters`; named counter types only on ~), remove N <type> counters
from ~ (skipped if it has too few), sacrifice ~ / it, creature tokens ("with changeling" gives the token the `changeling` keyword), copy tokens,
scry, look at the top N cards and take a <Type>, <Type>, or <Type> card into your hand with the rest on the bottom (`LookAtTopCards`, `Choice::LookAtTopCards`), mill (`Mill`: you, each opponent, target player/opponent), mill then may return a <type>/permanent card from among them (`MillThenReturn`, `Choice::ReturnFromAmong`), discard N cards unless you discard a <type> card (`DiscardUnless`, `Choice::DiscardUnless`), "If that creature would die this turn, exile it instead" after a targeted effect (`ExileInsteadIfDies`, `Permanent#register_turn_replacement`), two-target damage "~ deals N damage to any target and M damage to any other target" (`DealDamageTwoTargets`: `multi_target?`, `distinct_targets?`, `resolve!(targets:)`; instants and sorceries only), counter target [creature/noncreature] spell [with mana value N] (`CounterSpell`), "choose up to one [other] target creature. Until end of turn, that creature has base power and toughness N/M [and gains all creature types]" (`BaseStatsUntilEndOfTurn`; `up_to_one?` makes its `TargetChoice` skippable and never auto-resolved), surveil (`Surveil`, a `Choice::Surveil`, like scry), untap (`Untap`: target, ~, "each other <Type> you control"), blight (`Blight`: you
(a `Choice::Blight`, and "If you do" effects run only if a creature was there to blight), each
opponent or a target opponent; `Costs::Blight` is paid with `pay_blight(creature)`). A creature
type is also a target: "target Elf you control", "target attacking Goblin you control",
create Treasure/Food/Clue tokens (`Magic::Tokens::Treasure`/`Food`/`Clue`), surveil (`Choice::Surveil`), gain control of a target [until end of turn] (`Permanent#gain_control_until_eot!`), "If that creature is a <type>, it [also] <effect on it>" (`IfTargetIsType`), "~ / enchanted creature / equipped creature fights [up to one] target creature ..." (`Fight`), "exile [up to one] target ... until ~ leaves the battlefield" (`ExileUntilLeaves`), "~ becomes an N/N [<types>] creature [with <keywords>] until end of turn" (`BecomeCreature`), and "<target / ~ / it> becomes all colors / colorless / <colour> until end of turn" (`ChangeColors`). Also: bounce and tap a target permanent, and `Counter target [<type>/non<type>] spell [with mana value N]` (`CounterSpell`).
"another target Merfolk you control" (`PermanentTarget`). Together, `EntersWithCounters`, an upkeep "remove a time counter" and a
last-counter "sacrifice it" generate vanishing-style creatures; suspend (cards in exile)
isn't supported.

- `AddCounters` also reads "each [other] [<Type>] creature [you control / an opponent controls / each opponent controls]" (`EACH`, shared with `DoubleCounters`), "... for each <Count>" (amount `N * <count>`), and a named (not +1/+1 or -1/-1) counter on any target permanent, artifact, land, ...; `RemoveCounters` reads "Remove all <type> counters from ~"; `DoubleCounters` reads "Double the number of <type> counters on ~ / enchanted creature / each [other] creature you control."
- `TargetPlayerCantCastSpells` ("Target player can't cast spells this turn.", `limit_spells_this_turn!(0)`) and `CreaturesCantAttackThisTurn` (`current_turn.prevent_attacks!`); Orim's Chant pairs them with an "If this spell was kicked," sentence.
- `EnergyGainedTrigger` kind: "Whenever you get one or more {E}, ... that much ..." fires on `CounterAddedToPlayer` for energy; "that much" is `event.amount` via `Number.with_x`. A target chosen on resolution runs in a `Choice`, which has no `event`, so `target_choice` passes `event: event` to the choice (`Choice#event`) whenever its generated body mentions `event.`.
- `MayExileHandToDraw`: "You may exile your hand. If you do, draw N cards." A `Choice::May` (defined via `definitions`) whose `resolve!` exiles the hand and draws; `skip_choice!` declines. Works under "When you cast ~," (Herigast).
- `CounterThatSpell` + the `FreeSpellTrigger` trigger kind: "Whenever a player casts a spell, if no mana was spent to cast it, counter that spell." The kind's condition checks `mana_cost.mana_spent` (a free cast has no mana-cost object or spent nothing); the effect finds the cast on the stack via `spell` and calls `counter_spell`.
- `CounterAbilityOrColorlessSpell`: "Counter target triggered ability or colorless spell." targets `game.stack.abilities.grep(TriggeredAbility)` plus colorless spells other than itself, and renders `counter_spell` or `counter_ability` by target kind.
- `EachOpponentDiscardsOrYouDraw`: "Each opponent discards a card. For each opponent who can't, you draw a card." (one two-sentence effect): a `Choice::Discard` per opponent with cards, a draw for each with an empty hand.
- `SearchBasicLandsSplit`: "Search your library for up to two basic land cards, reveal those cards, put one onto the battlefield tapped and the other into your hand, then shuffle." is two `game.search_library` calls (the choices are asked last-search-first).
- `DoublePower` ("Until end of turn, double target creature's power and it gains first strike", Legion Leadership): `pump target, target.power, 0` plus `give_keyword`s, so the doubling reads power at resolution.
- `Rules::ChooseCreatureType` ("As ~ enters, choose a creature type.", Urza's Incubator): ETB trigger adding `Choice::ChooseCreatureTypeForPermanent`; the answer lands in `permanent.chosen_creature_type`. `Rules::CostReduction` takes "spells of the chosen type cost {N} less" (`chosen_type`), which taxes/reduces every player's spells of that type and does nothing until a type is chosen.
- `AddCounters` "each" form accepts a bare creature type without the word "creature" ("Put a +1/+1 counter on each Cat you control.", Ajani, Nacatl Pariah).
- `Rules::NonbasicLandsAre` ("Nonbasic lands are Islands.", Harbinger of the Seas): a `LandTypeSetting` static over `battlefield.lands.reject(&:basic_land?)`.
- `Rules::LimitUntapping` ("Players can't untap more than one nonbasic land during their untap steps.", Winter Moon): static `cannot_untap_during_untap_step` returning all tapped nonbasic lands but the first.
- `Rules::CastFromTop` ("You may cast [creature] spells from the top of your library.", Eladamri, Korvecdal): static `permits_casting_from_top?` for the controller's top card, with an optional card-type filter.
- `Rules::KeepUnspentMana` ("You don't lose unspent red mana as steps and phases end.", Ashling, Flame Dancer): generates nothing, because the engine never empties the mana pool.
- "Hexproof from activated and triggered abilities" (Volatile Stormdrake) is a `Keywords::HexproofFromAbilities` marker; `Card#hexproof_from_abilities?` reads it, and `Permanent#can_be_targeted_by?` enforces it (spells can still target).
- `Rules::GrantAnyColorMana` ("Eldrazi you control have \"{T}: Add one mana of any color.\"", Path of Annihilation): a `GrantActivatedAbilities` static ability that hands a `TapManaAbility` (`choices :all`) to your permanents of a type.
- Costs "Discard another card named ~" (`Costs::Discard` with a same-name predicate) and "Sacrifice a/two <basic land type>" (`Costs::Sacrifice` over lands of that subtype, Skoa, Embermage). `Costs::Sacrifice#pay` does not check the payment is among its choices, and some existing specs depend on that.
- `Rules::GraveyardReplacement` also takes "If a card or token would be put into your graveyard from anywhere, exile it instead." (Necrodominance): replaces `MoveCardZone` and `MovePermanentZone` into the controller's graveyard with an exile.
- `Rules::OtherCreaturesBaseStats` ("Other creatures have base power and toughness 2/2 and are Bears in addition to their other types.", Kudo): a `CharacteristicSetting` plus a `TypeGrant`, both over every other creature on the battlefield. A rule that generates several classes for one hook overrides `hook_names(name)` so the hook's `def` lists them all.
- `Rules::GrantDredge` ("Land cards in your graveyard have dredge 2.", The Necrobloom): a `StaticAbility` whose `dredge_amount(card, player)` answers N for your graveyard cards of the type; the engine's dredge replacement does the rest.
- `Rules::TokenEvolve` ("Creature tokens you control have evolve.", Propagator Drone): one `EnteredTheBattlefield` trigger on the granting permanent that adds a +1/+1 counter to every creature token you control the entering creature out-sizes (each token's own evolve, collapsed), re-checked on resolution.
- `Condition::ENERGY_PAID` ("you've paid or lost four or more {E} this turn", Izzet Generatorium): `game.current_turn.energy_paid_by_player(controller) >= N`, usable after "Activate only if" or an intervening "if".
- `Rules::EnergyBonus` ("If you would get one or more {E}, you get that many plus one {E} instead.", Izzet Generatorium): an inline `ReplacementEffect::CounterAmountChange` on `Effects::AddCounterToPlayer` for energy, written in `body_source` like `TokenDoubler`.
- `DealDamage` also has untargeted recipients (`UNTARGETED`): each opponent, you, each player, each creature, each creature and each player, each creature and planeswalker your opponents control (Ral and the Implicit Maze I).
- "It" / "that creature" ("Untap it.", "It gains haste until end of turn.") is
  `PermanentTarget::PRONOUN`: the effect's `earlier_target?` is true and it acts on
  `target`, the target of an earlier effect in the same ability. `EffectList.parse`
  rejects one with no targeted effect before it; in a multi-target spell it uses the
  `targets[i]` of the last targeted effect before it; in a trigger it runs inside that
  effect's `TargetChoice`. Tap, untap, pumps and `AddCounters` also take "enchanted
  creature" / "equipped creature" (`PermanentTarget::ATTACHED`, `Effect::THIS.attached_to`) --
  `AddCounters` didn't thread `PermanentTarget::REFERENCE` (so didn't support pronoun or
  attached targets) until it needed "Tap target creature. Put a stun counter on it."
  `AddCounters` also no longer requires the counter type to be `+1/+1`/`-1/-1` for a
  target (only `~`/self used to accept other types, e.g. "Put a quest counter on ~.") --
  any type `Magic::Counters` knows can go on a target too (e.g. a stun counter).
- An effect refers to its own card/permanent as `Effect::THIS`, which `EffectList`
  expands per context (`self` in a spell, `source` in an activated ability, `card` in a
  mode, `actor` in a trigger or inside a Choice). Never write `self`/`actor`/`source` in
  an effect directly.
- Effect code runs inside a card, a `Mode`, an `ActivatedAbility`, a
  `TriggeredAbility`, a `Saga::ChapterAbility` or a `Choice`, all of which have
  `trigger_effect`, `controller`, `game` and `battlefield`; use only those
  (`game.opponents(controller)`, not `opponents`).
- Emit the `Magic::EffectShortcuts` (`deal_damage 3, to: target`, `draw_card`, `create_token(token: ...)`,
  `lose_life player, 2`, ...; see `lib/magic/effect_shortcuts.rb`) rather than a raw
  `trigger_effect(:name, ...)` wherever one exists.
- `resolve_call` may be several lines (a `do ... end` block); `EffectList` indents them.

## EffectList

`ConditionalEffect` (`lib/magic/card_parser/conditional_effect.rb`, not an `Effects::` class) wraps "[Then] if there is a <Type> card in your graveyard, <effects>": the effects must be plain (no choice or target) and render inside an `if` on the graveyard. `EffectList.parse_sentence` tries it first. `Effects::ConniveTarget` is "Target creature you control connives X" (renders `connive(target, amount: X)`; X from `, where X is ...`, which now knows `Count::CREATURES_DIED_THIS_TURN`; Spymaster's Vault). "Escape—{cost}, Exile N other cards from your graveyard." (`Keywords::ESCAPE`, comma inside the one keyword like Ward) renders the `escape cost, exile: N` DSL macro (`escape_cost`, `escape_exile_valid?`); escape costs that exile "cards with four or more card types" (Nethergoyf) stay hand-written. `Effects::SacrificeSelf` also takes "sacrifice it unless it escaped" (`unless_escaped`, renders `unless __this__.card.escaped?`; Phlage). It also takes "[Then] if you control <…>, <effects>" (`CONTROL`), using `Condition.parse` for the condition (Horrific Assault's "If you control an Eldrazi, you gain 3 life.").

Turns effect text into Ruby: the whole text as one effect if that parses (`CopyTokens`
spans two sentences), else each sentence, and a sentence that isn't one effect as a
whole is split into clauses on ", then" and ", and you" ("exile it, then return it"
stays one effect; "draw a card, then discard a card" is two). A
"you may <effect>" sentence becomes an `OptionalEffect` (also tried with an implied
"You"), and following "If you do, <effect>" / "When you do, <effect>" sentences join it;
"If you don't, <effect>" runs when it is declined (`OptionalEffect#if_you_dont`). Every
clause of an "If you do" sentence stays conditional ("you draw a card and lose 1 life").
An "If this spell was kicked, <effects>." sentence (`~` too, since "this spell" becomes
`~`) becomes a `KickedEffect`: its effects render inside `if kicker_cost.paid? ... end`
(`card.kicker_cost` in a mode). It works only on instants, sorceries and modes; a
triggered or activated ability raises `UnsupportedCard`. Kicked effects can't target
(targets are chosen on casting), and a kicked effect that makes a choice (scry, "you
may") must come last, or the effects after it would run before the choice resolved.
"If this spell was kicked, <effects> instead" / "…, instead <effects>" replaces the effect before it: `EffectList.kicked_instead` builds a `KickedEffect` whose `otherwise` is the replaced effect, rendered as `if kicker_cost.paid? ... else ... end`. The replacement can't have its own target, but "that creature" / "it" refers to the replaced effect's, and a bare "it deals N damage instead" reuses its recipients (`SAME_RECIPIENTS`). Choices in both branches, or a replacement with a target of its own ("instead destroy target creature"), raise `UnsupportedCard`. Other "… instead" conditions (bargained, gift promised, cast from a graveyard, "if it's a Human", threshold, "choose both instead") aren't supported.

Rendering (`render`) walks the effects to the first *choice point* (an
`OptionalEffect`, a choice effect with `choice_base`/`choice_class_name`/`choice_args`
such as `Scry`, or, where the target isn't already in scope, a targeted effect) and
emits a Choice class holding everything from there on, rendering the rest recursively
inside it, so choices nest (`MayChoice` > `TargetChoice`, `ScryChoice` >
`TargetChoice`).

- `MayChoice < Magic::Choice::May` runs the optional effects on `resolve!` (accept =
  `game.resolve_choice!`) and the effects after them in `finish`, called on accept and
  from `decline!` (`game.skip_choice!`). Effects after an optional effect that itself
  makes a choice raise (they'd run before it resolved).
- A choice effect with nothing after it uses its `choice_base` directly.
- `TargetChoice < Magic::Choice::Targeted` is added with `game.add_choice`, which
  auto-resolves a lone legal target and needs `choice_amount`.
- `spell_source(this:)` renders an instant/sorcery (`"self"`), mode (`"card"`) or
  activated ability (`"source"`): the target is chosen on cast, so `target_choices` +
  `resolve!(target:)`, and a targeted effect after a choice point raises. Several
  targeted effects make it `multi_target?` with one list of choices per target and
  `resolve!(targets:)`, each effect's `target` rewritten to its `targets[i]`
  (`ActivatedAbility#valid_targets?` checks each target against its own list).
- "up to one target ..." (`PermanentTarget` `up_to`, an effect's `optional_target?`) is
  only supported in triggered abilities (`spell_source` raises). Its `TargetChoice` has
  `choice_amount = 0..1` (so `Stack#add_choice` doesn't pick a lone target for you),
  and effects after it run in `finish`, from `resolve!`, from `decline!`
  (`game.skip_choice!`) or straight away when there is nothing to target.
- `trigger_source(entry:)` renders a triggered/chapter ability's `call`/`resolve!`. Each
  targeted effect is its own choice, nested in turn (`TargetChoice`, `TargetChoice2`,
  ...). Unless its only target is its first effect, it starts with
  `return if <targets>.none? || ...`: an ability missing a legal target does nothing.
- `Rules::ActivatedAbility::COST`'s "remove a counter" alternative accepts an omitted
  counter type ("Remove a counter from ~", not "Remove a -1/-1 counter from ~") and
  defaults it to `-1/-1` — the only cards phrased this way already established their
  one counter type via "This creature enters with N -1/-1 counters on it.", so there's
  nothing to be ambiguous with. It also accepts a hybrid mana symbol (`{R/W}`) as a cost
  component, not just a single generic/color character — `lib/magic/costs/parser.rb`
  (the runtime `costs "..."` string parser) needed the matching fix, since its own mana
  gate only matched a *single* character between braces.
- Every `Effect` matching `PermanentTarget::PATTERN` needs its own `optional_target?`
  (usually `PermanentTarget.optional?(match)`, stashed at parse time) to get the
  `0..1`/skippable treatment above for "up to one target ...": the base `Effect#
  optional_target?` defaults to `false`, so an effect that builds its targets from the
  match but forgets to override it silently generates a *mandatory* `choice_amount = 1`
  instead. `AddCounters` and `Bounce` both had this gap (fixed) — with exactly one legal
  target, `Stack#add_choice`'s lone-target auto-resolve then picks it for the player
  instead of leaving "up to one" genuinely optional. Check any other `Effect` that
  matches `PermanentTarget::PATTERN` (`rg optional_target? lib/magic/card_parser/effects/`
  to see which ones already have it) before assuming a new one is fine.

## Testing

- Specs that eval generated cards use `spec/card_parser/card_parser_helpers.rb`
  (`generate`, `load_card`; evals at `TOPLEVEL_BINDING`, since `module Magic` inside a
  helper method would nest under the helper).
- String-only specs of generated code miss runtime errors (`battlefield.artifacts`
  didn't exist until a modal spec cast one), so give each new effect or rule an
  in-game spec in `spec/card_parser/generated_*_spec.rb`.
- Returning a card to the battlefield from another zone: `Permanent.put_onto_battlefield` moves the
  card itself too (out of exile, graveyard, ...), unless the entry was replaced or it's
  a token/copy, so generated code just calls `Permanent.put_onto_battlefield` (`Effects::Flicker`).
- `lib/magic/cards/opt.rb` is parser output: after changing `EffectList`, regenerate it
  and diff.
- To check a pattern against real behaviour, generate an existing hand-written card
  into `lib/magic/cards/`, run its spec, then restore the original. Cards checked this
  way: Temple of Mystery, Jungle Hollow, Dismal Backwater, Mind Stone, Enchantress's
  Presence, Phyrexian Arena, Beast Whisperer, Firebrand Archer, Kessig Flamebreather,
  Glorious Anthem, Titanic Growth, Short Sword, Swiftfoot Boots, Setessan Training,
  Cancel, Lorescale Coatl, Herald of the Pantheon, Rampant Growth (its spec names the
  hand-written choice class; the rest passes).
  Soulherder is covered by
  `spec/card_parser/generated_soulherder_spec.rb` instead: its hand-written spec names
  its own choice classes and expects a lone target to be offered rather than chosen
  automatically (`game.add_choice`). Generate from the card's exact text (cost, P/T):
  a mismatch there fails the card's spec for reasons unrelated to the parser.

**Modal enters trigger**: "When ~ enters, choose one —" plus "• ..." bullets is the `Modal` rule with `trigger: true` (a creature/permanent, hook `:etb_triggers`). Each bullet becomes a `TriggeredAbility::EnterTheBattlefield` subclass built from `EffectList#trigger_source` (so a mode may itself target), and the `EntersTrigger` queues a `ModeChoice` (`game.resolve_choice!(mode: index)`) that runs the chosen one. Only "choose one" is supported there.

**Vivid / "X" amounts**: `EffectList.parse` rewrites "..., where X is <count>" and "draw cards / gain life equal to <count>" (`WHERE_X`, `EQUAL_TO`) by parsing the sentence with `Number.with_x(<Ruby for the count>)`, so an amount of "X" in any effect (`Number.parse("X")`) becomes that Ruby expression (e.g. `controller.colors_among_permanents` for "the number of colors among permanents you control", `Count::COLORS_AMONG`). Works for draw, gain/lose life, damage and token amounts; an effect whose amount is a regex `[+-]\d+` (pump) doesn't take X yet.

`SelfCostReduction`: "~ costs {N} less to cast for each <Count>" (Vivid: "color among permanents you control") or "... if <Condition>" -> `def self_mana_cost_adjustment` returning `{ generic: -> { ... } }` (read by `Actions::Cast` when it builds the cost; `controller = self.controller || owner` because a card in hand has none). Unlike `CostReduction`, it reduces the card's own cost only.

`CharacteristicPower`: a `*/N` card ("~'s power is equal to <Count>") -> base power 0 plus a `PowerAndToughnessModification` static ability adding the count (`CardParser::PT` accepts `*` as the power; a `*` with no such rule raises `UnsupportedCard`). `ExtraLandDrop`: "You may play an additional land on each of your turns." -> `additional_lands_per_turn 1`.

**Double-faced cards**: the input is the front face's text, a `----` line, then the back face's text (its header has no mana cost, and may be followed by `Color Indicator: Black`). `CardParser.parse` returns the front `Result` with `#back_face` (a second `Result`) and `#color_indicator`. Each face is parsed on its own; a legendary face's rules may call it by its first name ("transform Trystan"). `CardGenerator` writes the back face's class first (with `color_indicator`), then the front with `back_face BackConst`, both in one file (creature faces only). New rules: `PayToTransform` ("At the beginning of your first main phase, you may pay {B}. If you do, transform ~." -> `TriggeredAbility::PayToTransform` with `pay black: 1`), and the trigger kinds "Whenever ~ transforms into ~" (`Events::PermanentTransformed`) and "Whenever ~ enters or transforms into ~" (an enters trigger plus a transformed one). Also "exile a <Type> card from your graveyard" (`Effects::ExileFromGraveyard`, a choice with a guard, usually after "you may"). `spec/card_parser/generated_double_faced_spec.rb` shows a full Trystan.

More rules for the ECL double-faced cards: `ReturnFromGraveyard` takes "up to one target <Type> card"; `CopyBlightedCreature` ("create a tapped and attacking token that's a copy of the blighted creature, except it has 'At the beginning of the end step, sacrifice this token.'", only after a blight choice, which hands it `args[:target]`); `TapForManaXOfChoice` ("{T}: Add X {G} or X {W}, where X is the number of other creatures you control"); `RestrictedManaTrigger` (Ashling: "Whenever ~ transforms into ~ and at the beginning of your first main phase, add two mana of any one color. Spend this mana only to cast spells with mana value 4 or greater", split into two triggers by `merge`); `GrantConvoke` ("Creature spells you cast have convoke", a static `grants_convoke?`); `StaticBuff` knows "each other nontoken creature you control"; `persist` and `wither` are keywords. Either face's first name ("transform Eirdu") stands for `~` in a double-faced card's rules. Five of the seven ECL DFCs (Grub, Brigid, Ashling, Eirdu, Trystan) now generate; `spec/card_parser/generated_double_faced_cards_spec.rb` plays them.

**Mobilize and Flurry (TDM)**: `Mobilize N` / `Mobilize X, where X is <count>` is not a keyword: `Rules::Trigger.parse` rewrites the line to "Whenever ~ mobilizes, create N tapped and attacking 1/1 red Warrior creature tokens. Sacrifice them at the beginning of the next end step.", a `MobilizeTrigger` row (fires like `AttacksTrigger`, so a card may also have a plain "Whenever ~ attacks" trigger). The effect is `Effects::MobilizeTokens`: `create_token ... enters_tapped: true, attacking: true`, then each token gets `register_turn_trigger(Events::BeginningOfEndStep, SacrificeTokenTrigger)`. `Effects::CreateToken` (engine) takes an optional `attack_target:` for an `attacking: true` token (Mobilize passes what the mobilizing creature attacks; the default `nil` leaves the target to be chosen, as for Falconer Adept, whose specs depend on that). `Count.parse` accepts a leading "the number of " and plural "cards in your graveyard". Flurry is a `FlurryTrigger` row ("Whenever you cast your second spell each turn", `you? && second_spell_this_turn?`, the latter on `TriggeredAbility::SpellCast`: counts `Turn#spells_cast` by that player, which already includes the spell just cast). Specs: `spec/card_parser/generated_mobilize_and_flurry_spec.rb`. Not yet generated: twobrid mana (`{2/R}`, Reigning Victor), "attacking tokens you control have deathtouch", "this creature or another creature you control dies", "You may attach ~ to it" (Cori-Steel Cutter), "exile the top card ... you may play that card" (Equilibrium Adept), a mana ability with "Activate only once each turn" (Jeskai Devotee), "damage equal to the number of creatures you control" as an activated effect (Stadium Headliner), "can't be sacrificed" / "can't cast spells during your turn" statics (Zurgo, Voice of Victory), Taigam's suspend-copy.

All seven ECL double-faced cards now generate. The last two needed: Sygg -- `GrantDamageTrigger` ("target creature gains 'Whenever ~ deals combat damage to a player or planeswalker, <effects>' until end of turn": a `register_turn_trigger` on the creature) and `ProtectionFromEachColor` ("... until your next turn"); Oko -- planeswalker double-faced cards (the generator writes both faces as `Planeswalker` classes, with `color_indicator`/`back_face` in the header), `GainAllCreatureTypes`, `Pump` "until your next turn" (`modify_power_toughness_until_turn_of!`), "Mill ... You may put a permanent card from among them into your hand" and `ChosenTypeEmblem` ("Choose a creature type. You get an emblem with 'Creatures you control of the chosen type get +N/+N and have <keywords>.'", via `Choice::EmblemForChosenType`). "Up to one target" is now allowed on a loyalty/activated ability (`resolve!(target: nil)`, returning early without a target).

**Renew (TDM)**: `Rules::Renew` reads "Renew — {cost}, Exile this card from your graveyard: <effects> Activate only as a sorcery." (the ability word is dropped first, so the rule matches `{cost}, Exile ~ from your graveyard:`). New hook `:graveyard_abilities`: a `GraveyardAbility < Magic::ActivatedAbility` class (`costs "{cost}, Exile {this}"`, `activate_from_graveyard_as_sorcery`, effects rendered like a spell's) and `def graveyard_abilities = [GraveyardAbility.new(source: self)]` (instances, unlike `activated_abilities`, which are classes). Engine side: `Card#graveyard_abilities` (default `[]`), `ActivatedAbility.activate_from_graveyard_as_sorcery`, `Game#legal_actions` offers them for cards in the player's graveyard. `AddCounters` now takes several kinds in one sentence ("two +1/+1 counters and a reach counter", "a flying counter, a deathtouch counter, and a lifelink counter"; `counters` is a list of `[amount, type]`); reach/trample/deathtouch keyword counters exist (`Counters::Reach` etc., `Counters[]` knows them); `CLAUSE` also splits "... and put ..." ("Tap target creature ... and put a stun counter on it"); `DoubleCounters` reads "on that creature / it" (an earlier target); `Count` reads "the number of <thing>" and plural "land cards in your graveyard"; `EQUAL_TO` also covers "mill cards equal to <count>".

**Harmonize (TDM)**: the `Keywords` rule reads "Harmonize {cost}" (X allowed) into `harmonize Costs::Mana.new(...)` (`Card.harmonize` defines `harmonize_cost`). `Actions::Cast::Harmonize.new(card:)` (`player.cast_as(:harmonize, card:)`) casts from the graveyard for that cost and exiles the spell afterwards (also if countered); `Cast#harmonize_tap(creature)` taps an untapped creature to reduce the generic cost by its power (no more than the generic left; call before paying mana, like `convoke`). `Game#legal_actions` offers it for graveyard cards with a `harmonize_cost`. `Effects::GrantHarmonize` ("target instant or sorcery card in your graveyard gains harmonize until end of turn. Its harmonize cost is equal to its mana cost.", Songcrafter Mage) calls `Card#grant_harmonize_until_end_of_turn!`; `Card#harmonize_cost` is nil unless the card has the macro or was granted it this turn. Specs: `spec/card_parser/generated_renew_spec.rb`, the harmonize block in `generated_keywords_spec.rb`.

**Endure (TDM)**: `Effects::Endure` ("~ / it / that creature endures N", N may be X from ", where X is the number of counters on ~": `Count` reads "counters on ~") is a `Choice::Endure < Choice::May`: `game.resolve_choice!` puts N +1/+1 counters, `game.skip_choice!` makes an N/N white Spirit token (`Choice::Endure::SpiritToken`, size via `base_power:`); a creature that has left the battlefield gets the token either way. "That creature" is `event.permanent` (Rules::Trigger rewrites "it endures" to it for "another nontoken creature you control enters", the new `NontokenCreatureEntersTrigger`); "another nontoken creature you control dies" is a `CREATURE_DIES` row; "a <Type> you control enters" is a `TribalEntersTrigger` row. Effects after an endure only run when counters were chosen, so none are supported. "you may pay {M}. If you do, ..." is `Effects::PayMana` (`Choice::PayMana`, `may_choice?` makes the choice itself the "may"; added only if affordable); `CardParser.new` also lets a legendary "Name, Title" card call itself by its first name. Spec: `spec/card_parser/generated_endure_spec.rb`.

**Life / damage / draw batch (FDN)**: specs in `spec/card_parser/effects/life_damage_draw_spec.rb`, cards in `spec/cards/`. Trigger rows: "a [colour] creature you control attacks" (`Events::CreatureAttacked`, once per attacker), "one or more creatures you control attack", "you draw your second card each turn", "you / an opponent draw(s) a card", "each player's draw step", "an opponent casts a [colour [or colour]] [type [or type]] spell", "you put one or more <counter> counters on ~", "a creature you control with <keyword> deals combat damage to a player", "a source you control deals noncombat damage to an opponent". "This ability triggers only once each turn." switches the base to `TriggeredAbility::OncePerTurn` (only for events carrying `event.permanent`). In an effect, **"that player"** is `TriggeredAbility#that_player` (`event.player`, else `event.target`), and in a trigger on a damage event **"that many"** is `event.damage` (`DAMAGE_KINDS`); in a combat-damage trigger "on it" means `~` and "that player controls" means "an opponent controls" (two-player). `EffectList::FOR_EACH` rewrites "draw a card / gain N life for each <count>" to X (new `Count`s: "different mana value among nonland permanents you control", "attacking creature" = `event.attacks` of yours). New `Condition`: "you attacked this turn", "it/~ has a <type> counter on it". New effects: `RevealHandDiscard` (Duress/Pilfer; `Choice::DiscardFromRevealedHand`), `DiscardUnlessCondition`, `DamageIfExactLife`, `Bite` with a leading counter (Felling Blow), `DamageEqualToPower` ("It deals damage equal to its power", after a sacrifice cost), `Wheel`, `DiscardHand`, `PoisonCounters`, `LoseLifeUnless` ("that player loses N life unless they discard a card [or sacrifice a nonland permanent]"; `Choice::LoseLifeUnless`, one per player), `ExileAttachedEquipment` (a choice at resolution, candidates fixed up front), `BecomeCreatureType` (`Modifications::SetCreatureTypes`, replaces creature types). New rules: `DamageDoubler` (`ReplacementEffect::CreatureDamageDoubler`/`OpponentDamageDoubler`), `NoMaximumHandSize` (defines `no_maximum_hand_size?`, which `Player#maximum_hand_size` reads; the cleanup step adds one `Choice::Discard` per card over seven, so a spec that ends a turn with a big hand calls `resolve_cleanup_discards!`), "can't be blocked by <Type>s", "Activate only if <condition>." (`requirements_met?`) and "Activate only once." (`activate_only_once`, per permanent), `enters_with_counters ..., if_cast_from_hand: true`.

Gotchas from this batch: (1) a generated `event_handlers` is `super.merge({...}) { concat }` now: `def event_handlers = {...}` on a card with prowess/ward silently dropped those keyword triggers, and `add_event_handler` has to write to `@event_handlers`, not call the (possibly overridden) reader. Cards generated before this change keep the old form; regenerate one if its keyword trigger matters. (2) `ActivateAbility#verify_requirements!` (called by `Player#activate_ability` before self-tap/sacrifice costs are paid) is why an "Activate only if" ability counts a source it then sacrifices; other restrictions are still re-checked in `illegal_reason` afterwards. (3) `Game#start!` clears turn 1's event log after the opening draws. (4) `Stack#resolve_choice!` shifts the choice before calling `resolve!`, so a spec that expects `resolve!` to raise on a bad answer should call it on the choice object (`game.choices.last.resolve!(...)`) or the choice is gone. (5) Raw `[*zone.cards].each { zone.remove(_1) }` to empty a hand in a spec; `.to_a.each` iterates the live array and skips cards.

**FDN ETB/dies bucket additions**: `Condition` reads "you attacked this turn" (raid) and "an opponent lost life this turn" (from the turn's event log). `Effects::SearchLibrary` takes "a card", "an instant or sorcery card", "... with mana value N [or greater/less]" and "..., reveal it, then shuffle and put that card on top" (`to_zone: :top`, `Choice::SearchLibrary` shuffles first), and "with mana value less than or equal to your devotion to <colour>" (Grim Servant; `controller.devotion`). Battle cry is a parseable keyword (`:battle_cry`); the engine trigger is `TriggeredAbility::BattleCry`, added by `Permanent#dispatch_event_handlers` on `CreatureAttacked` (one trigger per instance, so "gains battle cry" stacks; Reckless Pyrosurfer). Trigger kind `CreatureOrArtifactToGraveyardTrigger` ("another creature or artifact you control is put into a graveyard from the battlefield", Marionette Apprentice; `Events::LeftTheBattlefield` with `event.to.graveyard?`). `Effects::CreateTokenPair`: "Create a A token with K and a B token with L." (Wurmcoil Larva); two `CreateToken`s, the second's constant suffixed with its first keyword when both share subtypes. `EffectList` rewrites "gain/lose N life for each <count>" (`LIFE_FOR_EACH`), "you may pay {X}. When you do, ..." (`PAY_X`: `Effects::PayX`, `Choice::PayX`, `resolve_choice!(x: n)`; the later "X" is the choice's `x`) and "each opponent discards a card and loses N life" (`DISCARD_AND_LOSE`, which repeats the subject). `Count` knows "the greatest power among other creatures you control" and "its power"; `Condition.singular` knows "Gate" (the one land subtype). `Rules::EntersWithCounters` takes ", where X is <count>" and emits an `entering_counters` method instead of the macro. `Rules::AdditionalCost`: "As an additional cost to cast ~, sacrifice a creature/artifact/land/enchantment" or "discard a card" (`Costs::Sacrifice`/`Costs::Discard`; pay with `pay_sacrifice`/`pay_discard`). A trigger's "that creature" in "put a counter on that creature" is rewritten to "the entering creature" (`event.permanent`) for the creature-enters kinds. Multi-target triggers: an effect with `max_targets` (`CountersOnUpToTargets`) gets a `choice_amount = 0..N` choice and `resolve!(targets:)` (`optional_target_choice`); a lone legal target is not auto-picked. Static-ability hook for forced tapped entry: `forces_creature_to_enter_tapped?(card, player)` (`Permanent.enter`). A trigger kind whose pronoun is the event's creature must not nest the effect inside another choice, since `event` isn't in scope there.

**Behold (TDM)**: `Rules::BeholdCost` reads "As an additional cost to cast this spell, behold a <Type> [or pay {M}]" into `additional_costs` (`Costs::Behold`, pay with `pay_behold(card_or_permanent)` or `pay_behold(generic: {...})`), and "..., you may behold a <Type>" / "You may cast this spell as though it had flash if you behold a <Type> as an additional cost to cast it" into `kicker_cost` (`Costs::OptionalBehold`, `grants_flash: true` for the flash form; pay with `pay_kicker(card_or_permanent)`). "If a <Type> was beheld, ..." is read as "if this spell was kicked" (`KICKED`), i.e. `kicker_cost.paid?`; `Cast` calls `reset!` on an `OptionalBehold` after resolving or countering, since a card's `kicker_cost` outlives the cast. "You may behold a <Type>. If you do, ..." on a trigger is `Effects::Behold` (`Choice::Behold`, added only if something can be beheld; `resolve_choice!(beheld:)`). Also new: `BecomeTypeInAddition` ("Until end of turn, ~ becomes a Dragon in addition to its other types and gains flying"), `Bite` ("Target creature you control deals damage equal to its power to target creature [or planeswalker]", `Creature#bite!`) and "target attacking or blocking creature". Not done: "behold ... and exile it" (Champion-style) and counter-unless-pays ("Dispelling Exhale"). Specs: `spec/card_parser/generated_behold_spec.rb`.

**Token shapes batch (FDN)**: specs in `spec/card_parser/effects/token_shapes_spec.rb` and `token_bucket_effects_spec.rb`, cards in `spec/cards/`. `Effects::CreateToken` now reads "a tapped ..." (`enters_tapped: true`), "for each <count>" and "a number of ... equal to <count>" (an amount that is Ruby from `Count`), "named <Name>" (the token's own name stays as written: `CardParser#own_name_to_tilde` protects text after "token(s) named", and the token constant comes from the name), "<Name>, a legendary 8/8 ... token" (`legendary_creature_type`), "They gain haste until end of turn" (`haste_until_eot`) and `with "This token can't block."` (`def can_block?(_) = false`). A leading "Create" may be lower case: with `where X is ...` the text reaches `Effect.parse` as one sentence. New `Count`s: "other creatures you control named ~", "the amount of life you gained this turn", "the mana value of that spell" (`event.spell`). `CopyTargetToken` also copies `~` and reads ", except it has haste and "At the beginning of the end step, sacrifice this token."". `Pump` accepts the duration first ("Until end of turn, creatures you control get +1/+1 and gain haste."). Other new effects: `SacrificePermanent` (a "you may sacrifice another creature. If you do, ..." `may_choice?` effect, `Choice::SacrificePermanent`, `resolve_choice!(sacrifice: permanent)`; it reads a bare "Sacrifice another creature." the same way, so use it only after "you may"), `RevealUntil` ("Reveal cards from the top ... until you reveal a creature card. Put that card into your hand and the rest on the bottom ... random order"; `EffectList::MAY_MULTI_SENTENCE` lets "you may <two-sentence effect>" be optional), `MillEachPlayerForTokens` and `DamageThenTokensForExcess` (both read the spell's X: an effect with `uses_x?` makes the spell's `resolve!` take `value_for_x: 0`), `TokensThenTap` (a reflexive "When you do, tap target ..." whose target is chosen on resolution, so the spell is castable with no target), `ReturnDyingCreature` (Valkyrie's Call: `event.permanent.card` back with a counter, a keyword and a type, permanently), `CopyGraveyardCreatureAsType` (Abyssal Harvester; "put there this turn" reads `Events::CardEnteredZone` in the turn log), `ExileTopPlayThisTurn` (`EffectList::EXILE_TOP_PLAY` rewrites "exile the top card of your library. You may play that card this turn." to one sentence; `game.play_permissions.grant_until_end_of_turn`). `EffectList` now keeps every "If you do" clause after a `may_choice?` effect (`may_open`; before, only the first), and `CLAUSE` splits "... and exile the top ...". Trigger rows: "a nontoken creature you control dies", "another nontoken creature dies", "a nontoken, non-<Type> creature you control dies", "~ or another nontoken <Type> you control enters", "you gain life for the first time during each of your turns". `Rules::DeckBuildingNote` swallows "A deck can have any number of cards named ~.". Ward may now cost mana and life together ("Ward—{3}, Pay 3 life": `ward generic: 3, life: 3`; `Choice::Ward` is answered with `payment:` and `pay_life: true`, and anything short of both counters the spell). Gotchas: a copy of a card that has its own enters trigger fires it (a token copy of Arahbo makes a Cat), so specs that count tokens should count by name; a spell with a pending `Choice` (Opt's scry) blocks `settle!` for later triggers; `Card()` needs "Of"/"The" capitalised ("Revenge Of The Rats").

**Graveyard recursion batch (FDN)**: specs in `spec/card_parser/effects/{return_cards,exile_from_graveyards,grant_flashback,grant_cast_from_graveyard,shuffle_graveyard_into_library,reveal_top_put_onto_battlefield}_spec.rb`, `spec/card_parser/{graveyard_conditions,graveyard_triggers}_spec.rb`, `spec/card_parser/rules/graveyard_replacement_spec.rb`; cards in `spec/cards/`.
- `Effects::ReturnCards` is the general "Return/Put [up to N | all | another] target <[non-<Type>] [<Subtype>] [<card type(s)>]> card(s) [with mana value N or less / less than or equal to ~'s power] from [your | a | all] graveyard(s) to your hand / the battlefield [under your control]" (+ "If it's a Zombie card, draw a card"). It steps aside for `ReturnFromGraveyard`/`Reanimate`, which keep their shapes. "Up to N" (N > 1) resolves with `targets` (a trigger's choice is `0..N`; a *spell* takes them through `targeting(a, b)`: `EffectList#spell_source` now allows an `optional_target?` effect with `max_targets > 1`, and renders `resolve!(targets:)`). "another" is `_1 != THIS.card`, so only for a trigger on a permanent. "To the battlefield" is under the owner's control unless the text says "under your control". `ReturnCards.parse_filter` is reused by `GrantCastFromGraveyard`.
- `ExileFromGraveyards` ("up to one target card from a graveyard", "target player's graveyard", "any number of target players' graveyards" (optional, `max_targets: 2`; a mode or spell with an optional multi-target effect resolves with `resolve!(targets:)`, `spell_up_to` now also allows modes), "up to two target cards from a single graveyard. If at least one creature card was exiled this way, each opponent loses 2 life and you gain 2 life"); a whole graveyard is exiled with `[*zone.cards].each`, never `.to_a.each` (the live array skips cards). `ShuffleGraveyardIntoLibrary`, `GrantFlashback` (`Card#grant_flashback_until_end_of_turn!`; `Card#flashback_cost_now` is the card's own `flashback` cost or the granted one, which `Cast` and `Game#legal_actions` use), `GrantCastFromGraveyard` ("You may cast target Zombie creature card from your graveyard this turn": `game.play_permissions.grant_until_end_of_turn(card:, player:, from_graveyard: true)`, which `Action#in_permitted_zone?` reads), `RevealTopPutOntoBattlefield` (Genesis Wave, `Choice::PutOntoBattlefieldFromAmong`) and `SearchLibrary` "... put that card into your graveyard" (`to_zone: :graveyard`).
- **X in a spell**: an effect with `uses_x?` makes `spell_source` render `resolve!(value_for_x: 0)` (which `Cast#resolve!` passes); the effect's Ruby then uses `value_for_x`. Only `RevealTopPutOntoBattlefield` does so far; the general `Number.parse("X")` outside `where X is ...` is still unsupported ("Draw X cards").
- `Count`/`Condition` read "instant and/or sorcery cards in your graveyard" (`Count::INSTANT_OR_SORCERY`), "you've gained N or more life this turn" (the turn's `LifeGain` events), "you control a creature with power N or greater". `StaticBuff` reads a leading "As long as <condition>, <buff>." `BlockingRestriction` reads "can't be blocked as long as <condition>" and "can't be blocked by creatures with power N or less". `SelfCostReduction` reads "Affinity for <Type>s".
- **Graveyard triggers**: an effect that responds to `works_from_graveyard?` (`ReturnThisFromGraveyard`: "return ~ from your graveyard to the battlefield", "put ~ from your graveyard on top of your library") makes `Rules::Trigger#class_source` emit `def self.works_from_graveyard? = true` and a `should_perform?` starting `actor.zone&.graveyard?` (so it fires only from there; `actor` is the Card). New trigger row: "a Gate you control enters".
- **Replacement effects on going to a graveyard** (`Rules::GraveyardReplacement`): "If an instant or sorcery card would be put into a graveyard from anywhere, exile it instead" is a battlefield `replacement_effects` on `Effects::MoveCardZone`. "If ~ would be put into a graveyard from anywhere, reveal ~ and shuffle it into its owner's library instead" is both a battlefield replacement on `MovePermanentZone` and, new, a `Card#zone_replacement_effects` (hand, library, graveyard, exile, the stack). Cards defining it are registered in `Game#zone_replacement_cards` when built, and `Game::ReplacementEffectSources` adds them (scanning every card in every zone per effect made the suite 160 times slower). `Effects::ShuffleIntoLibrary` does the move; `Permanent#put_into_graveyard!` no longer moves a card a replacement already put in the library. `Library#mill` now returns the top card *without removing it* (the caller moves it), so a replacement sees the milled card in the library. "Protection from everything" is `Protection.new(condition: ->(_) { true })`.
- `Rules::MustAttack` ("~ attacks each combat if able" -> `must_attack?`): `CombatPhase#validate_attackers!` raises `IllegalAttack` when leaving declare attackers (`Turn#attackers_declared!`, `advance_step!`) if an untapped, non-summoning-sick creature that can attack isn't attacking. `GameRunner`'s `FirstLegalAgent` doesn't know to declare it, so a self-play game with such a creature can raise.
- Smaller: `TapTarget` reads "Tap ~" (and `Rules::ActivatedAbility` turns "Tap it" into it when an ability that starts with ~ targets nothing); "Sacrifice another creature" is a cost (`Costs::SacrificeAnother`, raises `SourceSacrificed` if you pay with the source); "put a +1/+1 counter on it" in a "Whenever ~ attacks" trigger means ~.
- Spec gotchas: a cast X spell needs `p1.cast(card:, value_for_x: n)` (the `cast_and_resolve` helper has no `value_for_x`) and `pay_mana(green: 3, x: { green: n })`; `Card("Driver Of The Dead")` needs every word capitalised, "Sun Blessed Healer" for the hyphen; a creature that dies is a `Permanent`, so check `permanent.card.zone`; `go_to_main_phase!` draws, so library order set before it shifts by one.
- `Rules::CostedManaAbility` also reads whole-phrase restrictions (`PHRASE_RESTRICTIONS`): "{T}: Add {C}. Spend this mana only to cast a colorless spell or to activate an ability." (Sage of the Unknowable) gets `mana_restriction = ManaRestriction::ColorlessSpellOrAbility.new`. A bare `{T}` cost is no longer skipped when a restriction is present.
- `Rules::GrantConvoke` takes an optional zone: "Noncreature spells you cast from exile have convoke." (Party Thrasher) adds `card.zone&.exile?` to `grants_convoke?`, ANDed with the type test.
- `Effects::CopyCastSpell` ("Copy it. You may choose new targets for the copy." in a "Whenever you cast ..." trigger, Echoes of Eternity): copies the spell just cast (`spell`/`event.targets` from `TriggeredAbility::SpellCast`). A permanent spell becomes `Permanent.token_copy`; anything else goes through `CopyEffect.resolve_with_choice!`. Specs: call `game.settle!` then `game.stack.resolve!` after the cast.
- `Rules::ExtraTriggerForColorless` ("If a triggered ability of a colorless spell you control or another colorless permanent you control triggers, that ability triggers an additional time.") generates a `TriggeredAbilityDoubler` with both `doubles_trigger_for?` (permanents, never the source) and `doubles_spell_trigger_for?` (a spell's own cast triggers).
- `Effects::DrawCards` reads "Its controller draws two cards." after an exile/destroy of a permanent (Argent Dais): `earlier_target?`, resolved as `draw_cards(n, player: target.controller)`. A `Permanent` keeps `controller` after it leaves the battlefield, so this works after `exile_target`.
- `Rules::Madness` ("Madness {1}{R}" / "Madness—Pay six {C}.", Emrakul, the World Anew) defines `madness_cost` (a mana hash). `Card#discard!` then exiles the card and raises `Choice::Madness`; in a spec `game.resolve_choice!` casts it (after `add_mana`), `game.skip_choice!` sends it to the graveyard.
- `Keywords.protections` also reads "spells" (`Protection.from_spells`) and "permanents that were cast this turn" (a condition on `card.cast_this_turn?`), so "protection from spells and from permanents that were cast this turn" parses (Emrakul, the World Anew).
- `Effects::GainControlOfAllCreatures` ("Gain control of all creatures target player controls.", Emrakul, the World Anew) targets a player (`game.players`) and sets `controller` on each of their creatures. Pair it with "When you cast this spell, ..." for the cast trigger.
- `Effects::CreateTokenWithDiesToken` ("Create a 3/3 blue Fish creature token with "When this token dies, create a 6/6 ... token with '...'"", Reef Worm) nests: `inner` is a `CreateToken` or another `CreateTokenWithDiesToken` (single quotes are turned into double quotes before the recursive parse). Each token gets `death_triggers` plus a `DiesTrigger` that creates the next one.
- `Effects::DamageEqualToEarlierCardManaValue` ("~ deals damage equal to that card's mana value to up to one target creature or planeswalker.", Pyretic Rebirth) is the second target of a multi-target spell and reads `targets[0]` (the graveyard card). It is not flagged `optional_target?` (that would forbid a second target); instead `Cast#multi_target` accepts fewer targets than lists, so `action.targeting(card)` alone skips the damage. In specs pass targets as separate args (`action.targeting(a, b)`), since `cast_and_resolve(targeting: [a, b])` nests the array.
- `Effects::OwnerPutsIntoLibrary` ("The owner of target nonland permanent puts it into their library second from the top or on the bottom.", Deem Inferior) adds a `LibraryPositionChoice` whose `chooser` is the permanent's owner (not the caster); answer with `game.resolve_choice!(position: :second)` or `:bottom`.
- `Effects::TokenThenCounterOnCreature` ("Create a 2/1 white Cat Warrior creature token, then put a vigilance counter on a creature you control.", Ajani Fells the Godsire) creates the token, then adds a `CounterChoice` over the controller's creatures (token included). With one creature the stack auto-resolves it, so `game.choices` is empty. `Counters["vigilance"]` was missing from the `Counters.[]` map and is now mapped.
- `PermanentTarget::PATTERN` accepts a `with ...` filter after the controller as well as before it ("Exile target creature an opponent controls with power 3 or greater.", Ajani Fells the Godsire). Both positions use the same `qualifier` group name (Ruby returns the one that matched).
- `Effects::ExileTopHalfOfLibrary` ("Target opponent exiles the top half of their library, rounded up.", Ulamog, the Defiler) exiles `(count + 1) / 2` cards from the top with `card.exile!`.
- `EntersWithCounters` accepts "a number of +1/+1 counters on it equal to <count>" (Ulamog, the Defiler), via `Count.parse`; `Count` gained "the greatest mana value among cards in exile" (`game.exile.cards`, every player's exile).
- `Effects::PayAnyLife` + `Effects::DrawForLifePaid` parse "you may pay any amount of life. If you do, draw that many cards." (Necrodominance). `PayAnyLife` is a `may_choice?` effect whose `Choice::PayAnyLifeThen` loses the chosen life (`game.resolve_choice!(amount: n)`, clamped to 0..life; `skip_choice!` pays 0) and exposes `life_paid` to the effects after it, which guard on `life_paid.positive?`.
- `Effects::FreezeLifeAndProtectPermanents` parses "Until end of turn, your life total can't change, and permanents you control gain hexproof and indestructible." (Flare of Fortitude): `controller.freeze_life_total_until_eot!` plus `give_keyword` on each permanent the controller has at resolution.
- `Rules::Trigger` strips "When you cast ~, if {C} was/wasn't spent to cast it, " (`MANA_SPENT`) into a `CastTrigger` condition on `CastThisSpell#spent(color)` (`spent(:colorless) >= 1`; "wasn't" negates it). Drowner of Truth.
- `Effects::OpponentPutsFromHand` parses "Target opponent may put a creature card from their hand onto the battlefield." (Wumpus Aberration): a target-opponent effect that adds a `Choice::PutFromHandOntoBattlefield` the opponent answers (`resolve_choice!(targets: card)` or `skip_choice!`); no choice is added when their hand has no card of that type.
- `Effects::GainLifeDrawForSacrificedPower` parses "If you do, you gain X life and draw X cards, where X is that creature's power" (Disciple of Freyalise). It follows `Effects::SacrificePermanent` and runs inside the generated `SacrificeChoice#resolve!`, reading `sacrificed` (new `Choice::SacrificePermanent#sacrificed`, the permanent just sacrificed; its power is still readable).
- `Effects::MillThenReturn` also parses "You may put a card with {X} in its mana cost from among them into your hand" (Rosheen, Roaring Prophet). The `Choice::ReturnFromAmong` filter is `card.cost.x.to_i.positive?`.
- `Effects::LookAtTopCards` accepts lowercase types ("an artifact or enchantment card") and "a historic card" (Monumental Henge), which expands to `Artifact`, `Legendary` and `Saga` (rule 700.6).
- `Effects::RevealTopPickRestToGraveyard` parses "Reveal the top N cards of your library. You may put a <type> card from among them into your hand. Put the rest into your graveyard." (Malevolent Rumble) into a `Choice::RevealTopThenPick` (a `Choice::May`; `decline!` still sends every revealed card to the graveyard). The three sentences are one effect, so `EffectList.parse` keeps the `PREFIX` match together before splitting the rest into sentences; later effects (the Spawn token) run inside the generated choice subclass.
- `Rules::ActivatedAbility` parses a trailing "This ability costs {4}{B} less to activate if <condition>." (Kami of Jealous Thirst) into `costs_less(generic: -4, black: -1) { <condition> }`, which wraps the ability's `costs` and calls `Costs::Mana#adjusted_by` when the block is true. The condition goes through `Condition.parse`, which gained "you've drawn three or more cards this turn" (counts `Events::CardDraw` for the controller this turn; the draw step's draw counts). It sits before "Activate only ..." in the line. "This ability costs {1} less to activate for each other artifact you control." (Etherium Pteramander) and "... for each quest counter on ~." (Quest for the Necropolis) use the same macro with a lambda amount (`generic: -> { -1 * (<count>) }`, `Count.parse(..., this: "source")`) and an always-true condition.
- `Effects::LookAtTopCards` also takes a trailing "If you didn't put a card into your hand this way, put a +1/+1 counter on ~." (Rosecot Knight): it passes `counter_on:` to `Choice::LookAtTopCards`, which adds the counter when no card is taken. `Choice::LookAtTopCards#decline!` now takes nothing and puts the rest on the bottom (so `skip_choice!` works); call `game.settle!` before asserting the counter.
- `Effects::LookAtTopLandOrCard` parses "Look at the top four cards of your library. You may put a land card from among them onto the battlefield tapped. If you don't, put a card from among them into your hand. Put the rest on the bottom of your library in a random order." (Planar Genesis). One `Choice::LookAtTopLandOrCard`: `resolve_choice!(target:)` puts a land onto the battlefield tapped and any other card into hand; `to_hand: true` takes a land into hand instead (declining the land).
- `Rules::ConditionalCreature` parses "As long as ~ has eight or more +1/+1 counters on it, it's a 0/0 creature in addition to its other types and it has annihilator 2." (Idol of False Gods). `merge` splits it into four parts sharing the condition: a `TypeGrant` of Creature, a `CharacteristicSetting` for base power/toughness, a `KeywordGrant` of `Keywords::Annihilator`, and `TriggeredAbility::Annihilator` as an `Events::CreatureAttacked` handler (it reads the granted keyword).
- `Effects::LookAtTopCardToHandOrGraveyard` parses "Look at the top card of your library. If it's a creature card, you may reveal it and put it into your hand. If you don't put the card into your hand, you may put it into your graveyard." (Territory Culler). One `Choice::LookAtTopCardToHandOrGraveyard`: `resolve_choice!(target:)` reveals the card into hand (only if it matches the type), `to_graveyard: true` puts it into the graveyard, and `skip_choice!` leaves it on top.
- `ConditionalEffect` also parses "Create a 0/1 green Plant creature token. If you control seven or more lands with different names, create a 2/2 black Zombie creature token instead." (The Necrobloom). The "If <you control ...>, <effects> instead" sentence parses with `instead: true`, and `EffectList` folds it over the plain effect before it (`replacing`), which becomes its `otherwise`: `if cond ... else ... end`. `Condition` gained "you control N or more lands with different names".
- `Effects::DealDividedDamage` parses "It deals 3 damage divided as you choose among one, two, or three targets." (Mogg Mob). Activated abilities only: the generated ability gets `divided_amount`, `max_divided_targets`, `target_choices` and `resolve!(distribution:)`, and the targets and division are chosen on activation (`targeting(a, b, distribution: { a => 1, b => 2 })`, see `Actions::DividedTargeting`). `EffectList#spell_source` special-cases an effect answering `divided?`.
- `Rules::Modal` also parses "When you cast ~, choose one. If it was kicked, choose both instead." plus `•` bullets (Depth Defiler): a `CastTrigger < TriggeredAbility::CastThisSpell` whose `Mode1..N` classes share the enters-trigger shape. `call` runs every mode at once when `spell.kicker_cost.paid?`, otherwise it queues the `ModeChoice` (`resolve_choice!(mode: index)`).
- `Effects::ExileChosenCreatureGainLife` parses the whole three-sentence text "Choose target creature with mana value N or less. If ~ was kicked, instead choose target creature. Exile the chosen creature, then its controller gains life equal to its mana value." (Expel the Unworthy). The kicker is paid before targets are chosen, so the generated `target_choices` reads `kicker_cost.paid?` to widen the legal targets. In specs pay the kicker with `pay_kicker(white: 1, generic: { white: 2 })` before `targeting`.
- `Effects::BounceWithAuras` parses "Return another target permanent you control and all Auras you control attached to it to their owner's hand." (Essence Reliquary): the Auras you control attached to the target return first, then the target. `Rules::ActivatedAbility` also accepts "Activate only during your turn." and treats it as the `it's your turn` condition in `requirements_met?`.
- `Effects::CounterThenModifiedBite` parses "Put a +1/+1 counter on target creature you control, then each modified creature you control deals damage equal to its power to target creature you don't control." (Signature Slam): two targets chosen on casting like `Effects::Bite`; the counter goes on first, so the first target can itself become modified, then every modified creature you control bites the second target.
- `Effects::DrawIfSacrificedModified` parses "If the modified creature was sacrificed, draw a card." (Lethal Throwdown), paired with `Rules::AdditionalCost` reading "sacrifice a creature or sacrifice a modified creature" as a plain creature sacrifice. `Costs::Sacrifice` records `state[:last_sacrificed_modified]` before sacrificing (counters and attachments are gone afterwards); `Card#state` now exists so spells can hold `state[:last_sacrificed]` too.
- `Effects::NextSpellImprovise` parses "The next spell you cast this turn has improvise." (Archway of Innovation) as `controller.grant_next_spell_improvise!`; the spec casts the next spell with `action.improvise(artifact)`.
- `Effects::DiscoverSpellManaValue` parses "Discover X, where X is that spell's mana value." (Monstrous Vortex): calls `Choice::Discover.perform` with the cast spell's mana value, so it only works inside a spell-cast trigger. The matching trigger Kind is `PowerSpellCastTrigger` ("Whenever you cast a creature spell with power N or greater"), which tests `spell.base_power`.
- `Rules::Trigger` rewrites "You may exert ~ as it attacks. When you do, ..." (Hydra Trainer) to "Whenever ~ attacks, you may exert ~. When you do, ...", and `Effects::Exert` ("Exert ~") calls `cannot_untap_next_turn!`. `Count` also reads "the number of counters on permanents you control".
- `Effects::TargetBecomesType` parses "It becomes an Angel in addition to its other types." (Guide of Souls): an earlier target gains the creature type permanently (`add_types(..., until_eot: false)`). With "you may pay {E}{E}{E}. When you do, ..." the trigger is a `Choice::PayEnergy` that adds the target choice once paid.
- `Rules::Modal` also parses "At the beginning of combat on your turn, [you may pay {E}{E}. When you do, ]choose one —" plus bullets (Voltstorm Angel): the `BeginningOfCombatTrigger` kind supplies the hook, event and condition, and with an energy payment `call` first adds a `PayEnergyChoice` whose `resolve!` queues the `ModeChoice`. Declining or lacking the energy skips the modes.
- `Effects::RemoveCounterFromTarget` parses "Remove a counter from another target permanent or opponent" (Etched Slith): the target is a permanent (not ~) or an opponent, and the first counter on it, of any type, is removed. `EffectList` also treats "When you do, ..." after a plain (non-optional) effect as the next sentence, so "put a +1/+1 counter on it. When you do, you may ..." parses; the combat-damage trigger rewrite turns "on it" into "on ~" for that shape.
- `Rules::Trigger` parses "Whenever you cast a colorless spell with mana value 7 or greater, you may exile ~ from your graveyard. When you do, return each nonland permanent you don't control to its owner's hand." (Ugin's Binding): the `ManaValueSpellCastTrigger` kind takes an optional `colorless` word (`spell.colors.empty?`) and, unlike other permanent kinds, is allowed on instants and sorceries. `Effects::ExileThisFromGraveyard` (`works_from_graveyard?`, so the trigger fires only while the card is in the graveyard) and `Effects::BounceEachOpponentNonland` (not targeted) are the two effects; the "When you do" sentence runs only if the "you may" was accepted. The plain `ColorlessSpellCastTrigger` kind now skips "with mana value" text.
- `Effects::ExileTopChooseOnePlayThisTurn` parses "At the beginning of your first main phase, you may discard a card. If you do, exile the top two cards of your library, then choose one of them. You may play that card this turn." (Party Thrasher): `EffectList` rewrites the sentence pair to "..., choose one of them, playable this turn" (the ", then" would split it). The cards are exiled when `Choice::PlayOneOfExiled` is built (`choice_args`), the player picks one (`resolve_choice!(target:)`), and only that one gets a `play_permissions` grant; the other stays exiled. Skipped when the library is empty.
- `Effects::ExileTopPlayUntilNextTurn` parses "Exile the top two cards of your library. You may play them until the end of your next turn." (Ral and the Implicit Maze, chapter II, also after "You may discard a card. If you do,"). `EffectList` rewrites the pair to "..., playable until the end of your next turn" and every exiled card gets `play_permissions.grant_until_end_of_next_turn`. `CreatePredefinedToken` also knows "Create a Spellgorger Weird token." (`Magic::Tokens::SpellgorgerWeird`, {2}{R} 2/2 with a noncreature-cast +1/+1 counter trigger). Spec: `spec/card_parser/effects/exile_top_play_until_next_turn_spec.rb`.
- `Rules::Modal` parses each "• ..." bullet with `Number.with_x("x_value.to_i")`, so a bare X in a modal spell's bullet is the spell's `{X}` (`Cards::Mode#x_value`, set by `Cast`). First use: "Target player creates X 0/1 colorless Eldrazi Spawn creature tokens with \"Sacrifice this token: Add {C}.\"" (Kozilek's Command). Spec: `spec/card_parser/effects/modal_x_spell_spec.rb`.
- `Effects::Scry` also parses "Target player scries X, then draws a card." (Kozilek's Command): `who` makes it a spell target (`player: target` on the choice, `Choice::Scry#chooser` honours `player:`), `draw` picks `Choice::ScryThenDraw`. Spec: `spec/card_parser/effects/scry_x_then_draw_spec.rb`.
- `Effects::ExileUpToCardsFromGraveyards` parses "Exile up to X target cards from graveyards." (Kozilek's Command): a multi-target `resolve!(targets:)`; with a bare X, `max_targets` is a Ruby expression and the mode gets `def max_targets = x_value.to_i` (enforced by `Cast::Mode`). Spec: `spec/card_parser/effects/exile_up_to_cards_from_graveyards_spec.rb`.
- `Effects::DistributeCounters` parses "Distribute N +1/+1 counters among one or two target creatures." (Throw a Line): a spell with optional multi-target `resolve!(targets:)`; counters split evenly, extras to the first targets. Spec: `spec/card_parser/effects/distribute_counters_spec.rb`.
- `PermanentTarget::WITH` accepts `X` as well as digits ("target creature with mana value X or less", Kozilek's Command); `with_filter` emits `Number.parse(...)`, so X must be bound (`Number.with_x`, e.g. inside a modal bullet). Spec: `spec/card_parser/effects/exile_creature_mana_value_x_spec.rb`.
- `Rules::AnnihilatorX` parses "~ has annihilator X, where X is <count>" (Ulamog, the Defiler): a `TriggeredAbility::Annihilator` subclass on `Events::CreatureAttacked` whose `instance_amounts` is `[<count>] + super`, with the count parsed via `Count.parse(..., this: "actor")`. X is recorded when the trigger fires.
- `Rules::ConditionalBuffAndAbility` parses "As long as <condition>, ~ gets +N/+N and has "<activated ability>"" (Fledgling Dragon). `merge` splits it into two statics sharing the `conditions { }` block: a `PowerAndToughnessModification` and a `GrantActivatedAbilities` whose `granted_abilities` is the quoted ability, generated by `ActivatedAbility#class_source`. A `GrantActivatedAbilities` subclass needs its own `attr_reader :source`.
- `Rules::KickedEntersWithCounters` parses "If ~ was kicked, it enters with two +1/+1 counters and a trample counter on it and with haste." (Voidpouncer). `merge` splits it: a card method `entering_counters` gated on `kicker_cost.paid?`, and (if "and with <keyword>") a `KeywordGrant` static with `conditions { source.kicked? }`.
- `Effects::ExileTarget` also parses "Exile target nonland permanent. You may cast that card for as long as it remains exiled, and you may spend colorless mana as though it were mana of any color to cast that spell." (Abstruse Appropriation): `EffectList::EXILE_CAST_ANY_MANA` rewrites the pair to one sentence ending ", castable while exiled with any mana", and `castable` adds `play_permissions.grant_while_exiled(any_mana: true)` unless the permanent was a token. Spec: `spec/card_parser/effects/exile_target_castable_spec.rb`.
- `Effects::MillThenReturn` also parses "Mill three cards. Then you may pay {1} and 3 life. If you do, put a card from among those cards into your hand." (Ripples of Undeath): `EffectList::MILL_PAY_RETURN` rewrites it to "..., then you may pay {1} and 3 life to return a card from among them to your hand."; a payment makes the choice `Choice::ReturnFromAmongPaying` (choosing a card pays mana and life, choosing none pays nothing). A bare "a card" (no type) is accepted. Spec: `spec/card_parser/effects/mill_pay_return_spec.rb`.
- `Rules::Exploit` parses "Exploit" (Infernal Captor): an ETB trigger that adds `Choice::Exploit` (a `SacrificePermanent` that may sacrifice the creature itself); sacrificing fires `Events::Exploited`, which the `Trigger` kind "When ~ exploits a creature, ..." listens for. Spec: `spec/card_parser/rules/exploit_spec.rb`.
- `Effects::ItsControllerSearchesBasicLand` parses "Its controller may search their library for a basic land card, put it onto the battlefield tapped, then shuffle." (Sundering Eruption): follows a "Destroy target land." sentence and passes the destroyed permanent as the search choice's actor, so the search runs in that permanent's controller's library rather than the caster's. It is skipped when that library has no basic land. Spec: `spec/card_parser/effects/its_controller_searches_basic_land_spec.rb`.
- `Effects::NonflyersCantBlock` parses "Creatures without flying can't block this turn." (Sundering Eruption): calls `Turn#prevent_nonflyers_from_blocking!`, a turn-wide flag checked in `Permanent#can_block?`, so creatures that enter later this turn are covered and flying is checked at the moment of blocking. Spec: `spec/card_parser/effects/nonflyers_cant_block_spec.rb`.
- `Effects::ManifestTopCard` parses "Manifest the top card of your library." (Guardian of the Forgotten): `Game#manifest!` on `controller.library.first`, a no-op with an empty library. Pair it with a "Whenever a modified creature you control dies" trigger (`Rules::Trigger::CREATURE_DIES`). Spec: `spec/card_parser/effects/manifest_top_card_spec.rb`.
- `Effects::AddAnyColorManaIfTargetColor` parses "If it's a green card, add one mana of any color." (Tamiyo, Inquisitive Student -3): follows a targeted effect and reads the target's colors. It is a choice effect (`Choice::AddManaOfAnyColor`, answered with `resolve_choice!(color: :red)`) with a `choice_guard`, so no choice is asked when the target is not that color. Spec: `spec/card_parser/effects/add_any_color_mana_if_target_color_spec.rb`.
- `Effects::DrawHalfLibrary` parses "Draw cards equal to half the number of cards in your library, rounded up." (Tamiyo, Inquisitive Student -7): counts the library once on resolution and draws `(count / 2.0).ceil`. Spec: `spec/card_parser/effects/draw_half_library_spec.rb`.
- `Rules::CharacteristicPower` also parses "~'s power is equal to the number of card types among cards in your graveyard and its toughness is equal to that number plus 1." (Nethergoyf): `Count` gains `Magic::CardTypes.among(controller.graveyard.cards).count`, the optional "and its toughness ... plus N" tail makes `toughness_modification` use the same count, and `CardParser::PT` accepts `*/1+*` (the base toughness is the number before the `+`). Spec: `spec/card_parser/rules/characteristic_power_card_types_spec.rb`.
- `Rules::Keywords` also parses "Escape—{2}{B}, Exile any number of other cards from your graveyard with four or more card types among them." (Nethergoyf) as `escape cost, card_types: 4`: `Card.escape` then validates the exiled cards with `Magic::CardTypes.among(cards).count >= 4`. Spec: `spec/card_parser/rules/escape_card_types_spec.rb`.
- `Rules::Keywords` parses "Kicker {G} and/or {1}{U}" (Wastescape Battlemage) as `multiple_kickers({ green: 1 }, { generic: 1, blue: 1 })` (a `Costs::MultipleKickers` `kicker_cost`), and a cast trigger's "if it was kicked with its {G} kicker, ..." becomes `spell.kicker_cost.paid_with?(green: 1)` (matched by cost, not position). Spec: `spec/card_parser/rules/multiple_kickers_spec.rb`.
- `Effects::MayPutCreatureFromHandAttacking` parses `You may put an Angel, Demon, or Dragon creature card from your hand onto the battlefield tapped and attacking that opponent.` (Kaalia of the Vast), used with the `Whenever ~ attacks an opponent` trigger kind (`AttacksOpponentTrigger`, on `Events::AttackDeclared`, only when the attack target is a player). Defines a `Choice` (`upto = 1`, `may? = true`) over the matching creature cards in hand; resolving puts the card onto the battlefield tapped and declares it an attacker of `event.attack.target`. Spec: `spec/card_parser/effects/may_put_creature_from_hand_attacking_spec.rb`.
- `Effects::ExileTopCastFreeThisTurn` parses `Exile the top eight cards of your library. You may cast instant and sorcery spells from among them this turn without paying their mana costs.` (Ral, Monsoon Mage): exiles the top N cards and, for those of the named types, grants `game.play_permissions.grant_until_end_of_turn(free: true)`. Spec: `spec/card_parser/effects/exile_top_cast_free_this_turn_spec.rb`.
- `Effects::NoMaximumHandSizeEmblem` parses `You get an emblem with "You have no maximum hand size."` (Tamiyo, Inquisitive Student): defines a `Magic::Emblem` subclass answering `no_maximum_hand_size? = true` and adds it with `game.add_emblem`. Spec: `spec/card_parser/effects/no_maximum_hand_size_emblem_spec.rb`.
- `Effects::ShuffleTargetCardsFromGraveyard` parses "Shuffle up to three target cards from your graveyard into your library." (Tamiyo Meets the Story Circle): a multi-target effect (`resolve!(targets:)`, `max_targets`, targets drawn from `controller.graveyard.cards`) that moves each chosen card to the library and then shuffles. Spec: `spec/card_parser/effects/shuffle_target_cards_from_graveyard_spec.rb`.
- `Effects::PumpThenFight` parses "Target creature you control gets +2/+2 until end of turn. It fights up to one target creature you don't control." (Bridgeworks Battle): a two-target spell (`multi_target?`, `distinct_targets?`, `resolve!(targets:)`). The pump goes first so the fight uses the new power; the second target may be omitted (`Cast#multi_target` accepts fewer targets, and `max_targets = 2` lets `EffectList#spell_source` allow the optional target on a spell). Spec: `spec/card_parser/effects/pump_then_fight_spec.rb`.
- `Effects::DiscardAnyNumberThenInvestigate` parses "Discard any number of cards, then investigate twice for each card discarded this way." (Tamiyo Meets the Story Circle II): queues a `Choice::DiscardAnyNumber` (answer with `game.resolve_choice!(cards: [...])`, `cards: []` for none) that discards the chosen cards and has the actor create `per_card` Clues for each. It is only queued if the controller has cards in hand. Spec: `spec/card_parser/effects/discard_any_number_then_investigate_spec.rb`.
- `Effects::AttackersShrinkUntilNextTurn` parses "Until your next turn, whenever a creature attacks you or a planeswalker you control, it gets -2/-0 until end of turn." (Tamiyo Meets the Story Circle I): a delayed trigger (`game.add_delayed_trigger(... until_turn_of: controller)`) so it outlives the Saga. The effect's `definitions` emit the nested `AttackTrigger` class beside `resolve!`. Spec: `spec/card_parser/effects/attackers_shrink_until_next_turn_spec.rb`.
