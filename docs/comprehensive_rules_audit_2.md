# Comprehensive Rules audit, second pass

**Reviewed commit** `d14575bd` on `fixes/comprehensive-rules-audit`, based on local `master` at `f18bfb67`. Rules references use [Magic Comprehensive Rules, 25 September 2026](../data/MagicCompRules%2020260925.txt). This report supplements the [first audit](comprehensive_rules_audit.md).

**Repair status, 17 December 2026.** All 48 numbered reproductions now pass on the working branch. The [integration suite](../spec/game/integration/second_rules_audit_spec.rb) runs them alongside the three original controls and four additional checks. The findings below describe the original behavior at `d14575bd`. The repair column also suggests broader coverage beyond the individual reproductions.

## Split second, ninjutsu and copy follow-up

The [integration examples](../spec/game/integration/remaining_audit_leads_spec.rb) cover all seven previously failing probes, three controls and six additional cases. The [original reproduction command](comprehensive_rules_follow_up_probes.rb) loads the same suite.

| Order | Finding and rules | Repair and verification |
|---|---|---|
| 1 | **F01–F03, F06** · 702.61a–b, 702.29a, 702.49a | A shared activation check blocks cycling, instant-speed loyalty abilities and ninjutsu while Siege Smash is pending. The legal action list excludes cycling and it becomes available again after resolution. Forest can still produce mana. |
| 2 | **F07** · 113.1c, 602.2a, 702.49a | Stack queries now include ninjutsu. Sublime Epiphany counters Kaito’s ability. Both Kaito and the returned attacker remain in hand. |
| 3 | **F05** · 109.5, 707.10 | A spell copy has its own controller and owner. After saving and restoring a copied Opt, the copier makes the first scry decision and draws, then the original caster resolves their own Opt. |
| 4 | **F04** · 115.7d–f, 707.10c | The copy keeps its target slots, modes and division. The engine checks the complete selection before placing the copy on the stack and announcing targets. The tests cover swaps, duplicate rejection, an unchanged illegal target, separate choices for Twinning Staff copies, a modal spell, divided damage and automated choices. |

For a single replacement, pass `target:` and the zero-based `index:` (default 0) to `resolve_choice!`. For a simultaneous change, pass the complete `targets:` array. Declining the initial offer retains the original targets on every copy. After accepting, skipping a decision keeps the current copy’s targets and advances to the next copy.

```sh
bundle exec rspec spec/deck_validator_spec.rb spec/game/integration/{second_rules_audit,audit_follow_up,remaining_audit_leads,simultaneous_rules,trigger_targets_rules,commander_rules,rules_boundaries}_spec.rb --seed 529
```

## Simultaneous events, combat and multiplayer priority

The [17 examples](../spec/game/integration/simultaneous_rules_spec.rb) cover three areas from the original audit.

### Grouped departures and sacrifices (101.4, 603.10a, 704.3)

Effects using `Permanent.move_together` and grouped state-based deaths determine replacements and announce departures while the original battlefield is intact. They then commit the moves and announce entries. Tests check Poison-Tip Archer in either entry order, Stone of Erech leaving with a creature it would exile, and a departing Aura’s control of its host. The shared sacrifice choice collects decisions in turn order before moving any permanents. Rise of the Witch-king now offers its return choice after the sacrifices.

This path covers grouped battlefield departures. Separate instructions still execute sequentially. A review of card code found battlefield-wide or multi-target moves still looping one permanent at a time. Extinguish All Hope, Cacophony Unleashed, Split Up, Farewell, Ugin the Spirit Dragon's −X, Season of Weaving, Ugin's Binding, The Eagles Are Coming, Calamitous Tide, Get Out, Essence Reliquary, Lake-Town Mariners and Sadistic Shell Game now use `Permanent.move_together`. The parser's generated bounce effects now emit the same call. Tests with Poison-Tip Archer cover Extinguish All Hope and Split Up. Loops that exile cards from libraries and graveyards remain sequential. Those moves cause no leaves-the-battlefield lookback.

Accursed Marauder, Voracious Fell Beast, Vile Mutilator and Season of Loss sacrificed after each player's pick. They now use `Choice::SimultaneousSacrifice`. All players choose in turn order, then the creatures leave together. Vile Mutilator repeats this for enchantments and then creatures. It previously asked Vile Mutilator's controller to choose. Winnowing sacrifices every player's creatures in one group.

When a player leaves with a decision pending, rule 800.4g passes the decision to another player. If the departed player's own cards and permanents were the only options, nothing is left to choose. `Stack#departure_choice` now drops such a decision, so Ruthless Winnower's sacrifice is not passed to someone else. A Sadistic Shell Game pick among other players' creatures still goes to a remaining opponent.

Driftgloom Coyote, Shire Shirriff, Battle at the Helvault and Kitesail Freebooter returned their "exiled until this leaves" cards with a leaves-the-battlefield trigger. Under 610.3c the return is not a trigger. When the source's controller conceded, that trigger was never put on the stack (800.4d), so the card stayed in exile. All four now use `Permanent#exile_until_leaves!`. Freebooter uses `#exile_card_from_hand_until_leaves!`, which returns the card to its owner's hand. Regressions concede with the Coyote on the battlefield and destroy the Freebooter.

Eleven cards that say "target opponent" or "two target players" affected every opponent or every player without targeting. In a multiplayer game they hit opponents nobody chose. They also ignored player hexproof. Popular Egotist, Hired Claw, Iridescent Vinelasher, Thornplate Intimidator, Thought-Stalker Warlock, Starseer Mentor, Hearthborn Battler, Enduring Tenacity, The Great Goblin and Kitesail Freebooter now return a `Choice::TargetOpponent` from `target_choice`. The opponent is chosen as the trigger goes on the stack (603.3d). Kindlespark Duo's activated ability and Gleaming Splendor's two target players use `target_choices`.

A38 also applies to card-specific triggers. Twenty cards added their targeted choice when the trigger resolved, instead of announcing the target when it went on the stack (603.3d). Sawblade Skinripper, Screaming Nemesis, Curious Colossus, Plumecreed Escort, Pitchburn Devils, Aether Revolt, Eldrazi Linebreaker, Crabomination, Skoa Embermage, Kaervek the Merciless, Bone-Pit Brute, Stratosoarer, The Lord of Pain, Ticket Booth, Volatile Stormdrake, Cracked Skull, Deceit, Surgical Suite, Hunter's Talent (level 2) and Brash Taunter now return the choice from `target_choice`. A report over all card triggers found 75 more whose `call` only asked a targeted choice. Examples are Skyclave Apparition, Phlage, Omnath, Kozilek, the Talents and the Fear cycle. These now use `target_choice` as well. Checking Oracle text found 21 more among triggers with other code around the choice, including Jackdaw Savior, Emptiness, Wistfulness and Chandra's Incinerator. Five more were cards whose DSL `enters_the_battlefield` block only asked a target: Basri's Lieutenant, Roaming Ghostlight, Pridemalkin, Daybreak Charger and Meteorite. The new `enters_the_battlefield_targeting` block returns the choice instead. Eternal Witness ("you may return target card") still asks on resolution. Terror of the Peaks also read the entering creature's power when it triggered. It now targets on placement and reads the power on resolution (608.2h). The report still lists about 20 triggers whose targeted choice sits inside other effects or loops. Examples are Echoing Assault and Thief of Existence. Each needs a card-specific change. The Rollercrusher Ride now announces its up to X targets on placement. Persistent Constrictor is done too: its "up to one target" is announced on placement, and the life loss happens on resolution even with no target. Skyclave Apparition's "up to one" target can now be left empty. Soul-Shackled Zombie checks "from a single graveyard" when its targets are announced. The report skips Sun Titan, Dualcaster Mage and Shrieking Drake, which don't target, and Curse of the Pierced Heart, which chooses on resolution without targeting. Hydroelectric Specimen now targets the spell at placement and asks "you may change the target" on resolution. Similar reports over activated abilities (602.2b) and instants and sorceries (601.2c) found none that pick a real target on resolution.

Modal triggered abilities chose their mode, and then any target, when they resolved. Under 700.2b both are chosen as the trigger goes on the stack. The new `TriggeredAbility::Modal` and `Choice::TriggerMode` ask for the mode during placement. They announce the mode's target next and leave out modes with no legal target (700.2a). [Modal trigger tests](../spec/game/integration/modal_trigger_rules_spec.rb) run with priority enforced. Nineteen cards use this path: Proud Pack-Rhino, Glamermite, Downwind Ambusher, Hivespine Wolverine, Elven Raft Steerer, Aether Channeler, Inspired Inventor, Galadriel (entry and attack), Skemfar Shadowsage, Kastral, Bejeweled Warg, Ghostly Dancers, Bill Ferny, Apothecary Stomper, Silent Hallcreeper, Gollum, Warren Warleader, Tectonic Giant and Depth Defiler. Kicked Depth Defiler announces both targets together. The parser's modal triggers generate it too. For "choose one that hasn't been chosen", the mode counts as chosen when the trigger goes on the stack, so a countered trigger still uses it up. A [Gollum test](../spec/game/integration/modal_trigger_rules_spec.rb) checks this.

Reflexive triggers ("When you do, ...") were not triggers. Their parent asked for the target while it resolved, so nobody could respond (603.12). `Game#reflexive_trigger!` now queues a `TriggeredAbility::Reflexive`. It goes on the stack at the next priority, with its target announced then. A trigger with no legal target is dropped. [Reflexive trigger tests](../spec/game/integration/reflexive_trigger_rules_spec.rb) exile Curious Forager's target in response. Twenty-five cards use it, along with the parser's TokensThenTap and Ajani effects. Exploit (Infernal Captor) uses the same path, and declining the sacrifice no longer steals a permanent. Tolarian Kraken's "tap or untap" is now decided on resolution.

Battle-Rattle Shaman now announces its target on placement and asks "you may" on resolution. Voltstorm Angel and Gorbag ("When you do, choose one") use `TriggeredAbility::ReflexiveModal`. The parser's energy-paid modal trigger now generates the same reflexive form. Only its kicked "choose both" cast trigger still chooses targets on resolution. No implemented card uses that form. Hunter's Talent's entry ability now announces both targets at placement with `Choice::TargetRoles`. It deals no damage if either target is gone.

### Competing attack requirements (508.1c–d, 701.15b–d, 702.141a)

Each distinct goader contributes one requirement to attack and one to attack another player. Each encore token remembers its assigned opponent. Declaration checks and the legal-action list use the best score available without paying optional costs. Ties are allowed. The group check accounts for creatures that cannot attack alone. A shared attacker cap now uses the highest attainable requirement scores for the available slots. A regression uses a synthetic static ability to exercise the cap.

### Trigger ordering and departures (117.4, 603.3b, 800.4a, 800.4d, 800.4j)

The active player’s original seat anchors both passes of trigger ordering. Tests cover a concession during a saved ordering decision, a required target disappearing, a trigger joining the next batch and a player leaving after passing. Tracking passes by player prevents a departed player’s pass from denying another player a response. Variant support remains a separate scope decision.

## Standard and Commander

The following changes extend the original reproductions. Standard is the default. Brawl and shared team turns are outside the requested scope.

### Setup and deck checks

Use the local Oracle export for pregame validation. It records legality at the date of that export. Supply a different file to check another snapshot. Short fixtures can omit the validator. Without one, the game uses the card implementations for commander colors and does not enforce deck size, card legality or pairing restrictions.

```ruby
validator = Magic::DeckValidator.load
player.add_commander(leader)
opponent.add_commander(other_leader)
game = Magic::Game.start!(players: [player, opponent], format: :commander,
                          deck_validator: validator, enforce_priority: true)
```

- [Deck checks](../spec/deck_validator_spec.rb) cover 100.2a, 100.4a, 702.124 and 903.3–5. For standalone validation, pass English card names to `validator.errors(format: :standard, deck: names, sideboard: extras)`. For Commander include the leaders in the 100 names and supply `commanders:` separately. Game setup counts a registered commander once if the same card object is already in the library.
- [Commander play](../spec/game/integration/commander_rules_spec.rb) covers 903.6–10. Each commander has independent cast and damage totals. A countered command-zone cast counts. A cast from hand does not. Agents decide whether to return a commander via `return_commander?(game, card, destination)`. The default accepts. Graveyard and exile choices happen at the next state-based check. Hand and library returns use the replacement resolver.
- [Deflecting Swat](../spec/cards/deflecting_swat_spec.rb) uses `pay_nothing: true` when the caster controls a commander. Selecting new targets preserves the original spell or ability controller, target count and division.

### Trigger and instruction timing

- [Placement and resolution](../spec/game/integration/trigger_targets_rules_spec.rb) cover announcing multiple targets, duplicate rejection, partial resolution, redirecting a trigger, delayed trigger control and graveyard contents changing before Bojuka Bog resolves. Generated intervening conditions are checked again on resolution under 603.4.
- Tests for Commune with Evil, Through the Forest Gate, Roads Go Ever, Ever On, Vibrance, Malevolent Rumble, Arbiter of Woe, Promising Stairs and Ruthless Negotiation cover instructions that depend on finishing a choice. Gollum the Abandoned and Rooftop Percher distinguish choosing zero targets from losing all chosen targets.
- [Combat payments](../spec/game/integration/rules_boundaries_spec.rb) cover 508.1h–j and 733.1. The agent can decline reversal via `reverse_attack_mana?(game)`. The default reverses reversible activations after insufficient payment.

### Open checks

1. Exercise combinations of different target roles and generated sequences of choices. Manual probes of last known information passed. Juri, Master of the Revue used its anthem-boosted power when the anthem left with it or after it. A departed source with lifelink still gained life, and one with deathtouch still destroyed its target.
2. Entry counters use replacement hooks such as `entering_counters`. Choices made as a permanent enters used ETB triggers in 18 cards and 3 parser rules, contrary to 614.12. Opponents could respond before the choice, and the trigger could be countered. These choices now use `entry_choice`. [Entry choice tests](../spec/game/integration/entry_choice_rules_spec.rb) check that the choice is pending with an empty stack. Shock lands use `shock_life`. The [shared attack check](../spec/game/integration/simultaneous_rules_spec.rb) already enforces attacker caps against one defender (`attacker_limit_against`).
3. Check merged and melded commanders, interchangeable deck names, pregame color choices and commander costs with nonmana alternatives. The validator uses the export’s supported fields and common English deck-building exceptions. [Layer 3 text changes](../spec/game/integration/text_change_rules_spec.rb) now cover basic land types, colors and creature types.
4. The suite exercises implemented cards and shared engine paths. A passing run does not establish compliance for all Standard and Commander cards.

## Verification after repairs

- On 17 December 2026 the shared working tree passed all 13,020 examples with `bundle exec rspec --seed 529`. The focused command above passed 138 examples.
- The parser tests now check the once-per-turn attack condition and use distinct names for the generated Giants in the vivid and Ugin’s Binding examples. Reusing a constant allowed one example to inherit another card’s mana cost.
- The original examples now also check outcomes after the initial action. These include countering cycling, finishing a borrowed Opt after a save and restore, resolving both Scrapshooter triggers in the chosen order, and keeping a shield when the player chooses regeneration.

## Follow-up on the three shared engine paths

The [follow-up suite](../spec/game/integration/audit_follow_up_spec.rb) adds 16 examples. Run both sets of regressions with the following command.

```sh
bundle exec rspec spec/game/integration/{second_rules_audit,audit_follow_up}_spec.rb --seed 529
```

### Reversing partial payments (733.1)

Player actions and the game runner take an in-memory snapshot before preparing costs. A rejected proposal restores the same game objects, including zone versions, life, mana, taps, subscriptions, trigger queues and action history. The tests include retrying a failed discard payment and undoing a sacrifice that triggered Blood Artist. The engine automatically undoes reversible mana activations nested in a failed payment. It preserves irreversible library actions such as reveals and shuffles.

The snapshot covers engine state. It cannot retract messages already sent to external observers or payments a caller made independently before starting the action. Raw cost helpers should be used within the player action block or the game runner. The snapshot adds work proportional to the reachable game state.

### Dependency ordering (613.4, 613.6–8)

The engine starts from the copiable face, follows control dependencies, then evaluates name overrides, types, colors, abilities and creature stats across the battlefield. A multi-layer setting retains its affected objects. The engine recomputes dependencies after applying each effect and breaks loops in timestamp order. Creature stats progress through characteristic-defining effects, base setters, modifiers and switches. Keyword counters receive refreshed timestamps when another counter of the same kind arrives.

This covers the effect types represented by the engine. Copy choices produce concrete copiable values. The engine does not implement a general rewrite system for arbitrary card text.

### Departures during decisions (800.4a, 800.4f–h)

The stack handles both pending decisions and decisions queued after a departure. A departed payer cannot pay. A surviving object's controller selects a replacement opponent when several remain. A rule decision passes to the next remaining player. Decisions that require vanished objects are removed, and an interrupted spell can release priority. The tests include a four-seat decision that survives save and restore. Card-specific payment prompts must identify themselves through `payment_choice?` or `payment_cost`. Choices tied to objects that leave with the player use `requires_original_player?`.

## Baseline evidence and reproduction

| Run against a clean export of the reviewed commit | Examples | Passed | Failed |
|---|---:|---:|---:|
| Existing RSpec suite | 12,844 | 12,844 | 0 |
| [Manual audit probes](comprehensive_rules_audit_2_probes.rb) | 51 | 3 | 48 |

The original probes are preserved at `2afb4a8e`. The old command now loads the integration suite. Use an example ID to select a single finding.

```sh
bundle exec rspec docs/comprehensive_rules_audit_2_probes.rb
bundle exec rspec docs/comprehensive_rules_audit_2_probes.rb -e A22
bundle exec rspec
```

The clean export excluded the unrelated local parser, card and configuration edits. The examples use priority enforcement, deterministic decks and the shared two-player fixture unless marked multiplayer. They mix public player actions, passes and direct tests of engine components. For example, `fight` is the engine's combat damage helper, while `bite!` deals noncombat damage. A failure in a helper establishes what that path does. It does not imply every card reaches that path.

Three controls passed. **C01** drew in an additional beginning phase after skipping the opening draw. **C02** removed Lightning Bolt's effect when its target gained hexproof. **C03** gave the starter their draw in a three-player game. Compare C02 with A07 to see why a passing spell test does not cover loyalty abilities.

## P0 — Illegal actions, payments and priority

Paths below are relative to `lib/magic/`. The IDs match the runnable examples. Each row gives the observation and a proposed acceptance condition.

| ID and rules | Observed behavior and code | Repair and regression |
|---|---|---|
| A01 · 304.1, 601.3 | A casts B's Lightning Bolt straight from B's hand. `action.rb#in_permitted_zone?` accepts any hand. | Require the acting player's hand unless an explicit permission covers the card, player and zone. Also exercise another player's graveyard with flashback and exile with Adventure. |
| A02 · 302.1, 305.1 | `actions/play_land.rb#illegal_reason` accepts Grizzly Bears in hand. The land action calls the card's resolver without casting it. | Validate the selected face as a land before recording a land play. Keep a legal modal back-face land as a control. |
| A03, A48 · 115.1a, 115.3, 601.2c–e | Lightning Bolt enters the stack with zero targets or with the same player supplied twice. `actions/cast.rb#targeting` checks individual targets and selected card-specific limits. Skipping the method bypasses those checks. | Validate all required slots, ranges and distinctness at submission. Allow zero for an optional target and reuse across separate occurrences of the word “target” where legal. |
| A04 · 117.1b, 602.2b, 733.1 | B activates Selfless Savior while A holds priority. The action raises an error but the dog is already gone. `player.rb#activate_ability` pays before `game/turn.rb#take_action` checks priority. | Check timing before any payment. Reverse an incomplete activation, including its zone moves, events and pending triggers where the rules permit reversal. |
| A05 · 118.3, 601.2h, 733.1 | With one red and one green, assigning green to both portions of the Bears cost fails but spends the green. `costs/mana.rb#finalize!` debits successive buckets. | Validate the entire chosen payment against one pool before spending. Cover restricted units, additional costs and failed casts leaving action history unchanged. |
| A23 · 119.4b, 119.8 | `costs/pay_life.rb#can_pay?` accepts a positive payment when the player's life total is frozen. `player.rb#lose_life` then suppresses the loss. | Share a life-payment check across costs and alternative payments. Zero remains payable. |
| A10 · 116.1, 116.2b, 116.3 | B turns a manifested creature face up while A has priority. `actions/turn_face_up.rb` opts out of the priority check. | Separate “requires priority” from “uses the stack”. Apply the same review to Suspend and unlocking Rooms. |
| A26, A27 · 117.1d, 117.3c, 117.4, 605.3a | B can tap a Forest for mana while A holds priority and nobody is paying. If A passes first, B taps the Forest and passes, the phase ends immediately. `game.rb#priority_reason` and `#priority_action_taken!` both exempt mana abilities. | Permit priority or a genuine payment window. Restart consecutive passes after a voluntary activation. Preserve immediate resolution and avoid granting priority during payment. |
| A17 · 104.3a | The declaration guard in `game/turn.rb#take_action` rejects concession. `actions/concede.rb` also implements `perform!` while the dispatcher calls `perform`. | Process concession immediately during a proposal, choice or ordinary priority. Remove the departing player from outstanding decisions. |

## P0 — Unfinished resolution and game-stopping failures

| ID and rules | Observed behavior and code | Repair and regression |
|---|---|---|
| A34, A35 · 109.5, 112.2, 608.2c, 608.2n | Opt is already off the stack while its scry is pending. If A casts B's Opt from exile, B becomes the chooser. `stack.rb#resolve_top!` shifts the item, `cards/opt.rb` queues the choice, and `actions/cast.rb#move_after_resolving` moves the card and resets its controller. | Retain the resolving spell and its controller through the last choice. Complete scry and draw for A, then move Opt to B's graveyard exactly once. Test saving during the choice and resuming. |
| A09 · 707.10 | After casting Gaze of Granite with X equal to two, resolving its copy raises `ArgumentError` for missing `value_for_x`. `stack/spell_copy.rb` stores the receiver and targets. `copy_effect.rb#resolve!` forwards only target arguments. | Copy the choices of the stack object, including X, modes, distributions and additional-cost decisions. Check that only the copy resolves on the first round of passes. |
| A22 · 725.1–2, 800.4j | A leaves during A's turn with no monarch. In `game.rb#receive_event`, both the monarch and active player are nil. The equality check starts a draw for nil and `effects/draw_cards.rb:8` raises `NoMethodError`. | Require a real monarch before creating its trigger. Finish the turn without an active player and give the next eligible player priority. Exercise the full runner as well as direct end-step entry. |

## P1 — Zones, stack objects and triggers

| ID and rules | Observed behavior and code | Repair and regression |
|---|---|---|
| A06 · 400.7 | A free permission in `play_permissions.rb#permits?` revives after the card leaves exile for hand and is exiled again. | Store zone identity at grant time. A permission for the old object must stay expired, including when the same Ruby object returns. |
| A19 · 400.1, 406.1, 601.3 | The direct cast is legal, but `legal_actions.rb#cast_candidate_cards` scans the player's private exile and omits the card in shared game exile. | Use one shared exile for discovery, filtered by the acting player's permissions. Verify both land and spell options without exposing unauthorized face-down cards. |
| A36 · 400.3 | Returning an opponent-owned Opt via `actions/cast.rb#return_to_hand!` sends it to the caster's hand. | Enforce ownership for private-zone destinations before replacement effects inspect the proposed move. Test hand, library and graveyard independently. |
| A07, A47 · 602.2a, 606.2, 608.2b | Liliana's −3 shrinks a newly hexproof Bear from 2 power to 1. A loyalty activation is also missing from `stack.rb#abilities`, used by Sublime Epiphany. | Route `actions/activate_loyalty_ability.rb` through the shared activation target and stack classification logic. Keep the paid loyalty change even when no target remains legal. |
| A08 · 112.1a, 707.10 | Counterspell cannot see a Lightning Bolt copy because `stack.rb#spells` selects only Cast instances. | Classify copies by what they copy. Support targeting and countering the copy without moving the original card. Distinguish copies of abilities. |
| A18 · 602.2a, 702.29a–c | `actions/cycle.rb#perform` invokes the cycling effect immediately. Cycling Spark Spray leaves no stack object to respond to. | Pay and discard first, stack the ability and then place waiting triggers above it. Countering cycling should stop the draw and leave the card discarded. |
| A20, A21 · 603.3, 725.2–4 | `game.rb#receive_event` performs the monarch draw immediately. When a nonactive monarch leaves, `#player_left!` leaves the designation with the departed player. | Put both inherent monarch triggers through the trigger queue, retaining their original controller. Handle succession on departure immediately under 725.4. |
| A37, A39 · 702.174a–b, 702.174e, 702.174j | Scrapshooter's gift already drew a card when the creature resolved. `actions/cast.rb#promise_gift` stores only a flag. `#give_gift!` picks the first opponent at resolution. In a three-player game the next opponent draws after the original first opponent leaves. | Let the caster choose the opponent during casting and retain that choice. A39 uses the engine's default first opponent because the API cannot name one. Do not reassign the gift. Use an entry trigger for permanents and the start of resolution for instants and sorceries. |
| A38 · 601.2c, 603.3d, 608.2b | With two legal artifacts, Scrapshooter's separate destruction trigger reaches the response window with no target choice pending. `cards/scrapshooter.rb#call` asks only on resolution. | Move selection to trigger placement and recheck on resolution. Keep this trigger separate from the gift draw. Test both stacking orders. |

## P1 — Damage, prevention and event counts

The shared damage code should first determine the damage remaining after prevention, then process its results and publish events under 120.4. Keep each source and recipient available throughout. These cases currently take different paths through `effect.rb#deal_damage_to_target!`, `effects/deal_damage.rb`, `effects/deal_combat_damage.rb` and `game/combat_phase.rb#deal_damage`.

| ID and rules | Observed behavior | Repair and regression |
|---|---|---|
| A13, A14 · 120.3b, 120.3d, 702.90b–c | One damage from Flensermite leaves a Bear at 2 power. Hitting a player adds poison but produces zero combat damage events. | Use −1/−1 counters for creatures, poison for players and preserve the damage event in both cases. Test noncombat infect separately. |
| A15, A16 · 122.1c, 615.6, 615.12 | A shield prevents one damage but the lifelink controller still goes to 21. With prevention forbidden the shield still stops the damage. | Use actual damage for lifelink, deathtouch and triggers. For unpreventable damage, remove the shield and deal the damage. |
| A24, A31 · 120.3f, 702.2b, 702.15b | A lifelink Bear biting another Bear gains no life. A 1-power source with deathtouch bites a 2/2 and it survives the check. | Apply damage results to noncombat sources too. Confirm that a prevented bite causes neither life gain nor destruction. |
| A32 · 119.9, 510.2, 702.15e | A lifelink Bear dealing one damage to each of two blockers generates two life gain events. Its controller's total of 22 is correct. | Group simultaneous life gain by source. One source hitting two blockers causes one gain of two. Two distinct lifelink sources still produce two gains. |
| A28, A40 · 119.9–10, 120.8 | Zero damage and gaining zero life each emit an event. See also `player.rb#gain_life`. | Suppress zero events before they can trigger abilities. Test both effects reduced to zero and amounts that start at zero. |
| A45 · 702.2b, 702.12b, 704.5h | An indestructible 2/2 survives one deathtouch damage and a state check, then dies when indestructible is removed. `permanents/creature.rb#lethally_damaged?` retains the deathtouch flag. | Consume deathtouch history at each check, independently of marked damage. Keep lethal ordinary damage effective after indestructible is lost. |
| A46 · 122.1c, 616.1, 701.19a | With both regeneration and a shield available, `permanent.rb#destroy!` spends the shield first without consulting the chooser. | Offer applicable destruction replacements to the controller, then recompute. Verify the unused protection remains available in either order. Include umbra armor in follow-up tests. |

## P1 — Combat, phasing, attachments and cleanup

| ID and rules | Observed behavior and code | Repair and regression |
|---|---|---|
| A11, A12, A30 · 506.4, 511.3, 702.26b | `game/combat_phase.rb#attacking?` still returns true after a change of control, phasing out or transition to second main. | Remove combatants on qualifying changes and clear combat at the end of the end-of-combat step. Preserve an attacker's blocked status when its blocker leaves. |
| A41, A42 · 702.26b, 702.26g | `permanent.rb#phase_out!` changes one flag. Barrow Blade stays phased in and the phased-out creature remains among Lightning Bolt's choices. | Track indirect phasing, keep attachments linked and exclude phased-out objects from ordinary queries. Check phase-in under the correct controller. |
| A25 · 301.5c, 704.5p | A Barrow Blade made into a creature stays attached. `game/state_based_actions.rb#illegal_equipment` checks the host and protection but misses the Equipment's own type. | Detach an illegal attached creature or an object that lost its attachment subtype. Retain the reconfigure exception. |
| A29 · 514.2–3 | When a cleanup death reopens priority, player hexproof still applies. `player.rb#hexproof?` compares turn numbers while `game/turn.rb#finish_cleanup!` cleans permanents. | Expire player effects at 514.2. Check life freezes and permissions with the same duration. Effects created during cleanup priority must survive until the next cleanup. |
| A43, A44 · 122.1d, 701.26a–b | `permanent.rb#untap!` outside the untap step ignores stun. Tapping an already tapped permanent emits a second tap event. | Centralize legal state transitions, apply stun to actual untap attempts and emit events only when status changes. |
| A33 · 613.8a–b | In a synthetic test an older effect makes its source an artifact if a land exists. A later type effect makes another creature a land. The first source still lacks artifact after one check. `permanents/continuous_effects.rb#ordered_layer` evaluates one permanent at a time. | Evaluate dependencies across affected objects in the same layer. Reverse battlefield order and require the same result at the first checkpoint. Keep the existing loop and timestamp tests. |

## Scope and follow-up

The pass sampled general rules and costs (100s), characteristics and card types (200s–300s), zone moves (400s), turns and combat (500s), spells, abilities and effects (600s), keyword and state-based rules (700s), and multiplayer departure (800s). The 900s review was limited to checking for variant infrastructure. The 48 failures do not measure all implemented cards or establish a total count of bugs.

- **First-audit follow-up.** The regression suite revisits target handling for loyalty and bespoke triggers (A07, A38), suspended resolution (A34–A35), cleanup (A29), replacement choice (A46), dependencies (A33) and departures (A17, A21–A22). The follow-up sections above describe which shared engine paths have been exercised and where card-specific checks are still needed.
- The [Standard and Commander follow-up](#standard-and-commander) records subsequent work on the command zone, casting, damage and deck construction.
