# Comprehensive Rules audit, second pass

**Reviewed commit** `d14575bd` on `fixes/comprehensive-rules-audit`, based on local `master` at `f18bfb67`. Rules references use [Magic Comprehensive Rules, 25 September 2026](../data/MagicCompRules%2020260925.txt). This report supplements the [first audit](comprehensive_rules_audit.md). The second pass changes no engine behavior.

**Start with illegal actions and unfinished resolution.** The engine can play another player's cards, take costs for rejected actions, and give a decision to the wrong player. Two other failures stop play outright. Copying Gaze of Granite raises an argument error and a multiplayer end step can crash when the active player has left.

## Evidence and reproduction

| Run against a clean export of the reviewed commit | Examples | Passed | Failed |
|---|---:|---:|---:|
| Existing RSpec suite | 12,844 | 12,844 | 0 |
| [Manual audit probes](comprehensive_rules_audit_2_probes.rb) | 51 | 3 | 48 |

The counts describe checks. Several failures can be fixed together. The probes assert the desired behavior and live outside normal spec discovery. Run them on the audit branch with the project's Ruby dependencies and data available. Use the example ID to isolate one result.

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

- **First-audit follow-up.** Reopen target handling for loyalty and bespoke triggers (A07, A38), suspended resolution (A34–A35), cleanup (A29), replacement choice (A46), dependencies (A33) and departures (A17, A21–A22). The original caveats about last known information, simultaneous characteristics, interacting attack requirements and trigger ordering remain open where this pass lacks a new reproduction.
- **Source-review leads, outside the count.** Check forced changes to the number of copy targets in `choice/copy_targets.rb` against 707.10c, ability activations under split second against 702.61a, and departure during pending choices against 800.4f–h. Exercise multiple-agent decisions and save/restore at those boundaries.
- **Variant scope.** `Player#add_commander` records a commander. I found no complete command-zone, repeated-cast cost or commander-damage loss path in the reviewed shared engine. Establish the intended Commander and Brawl support before treating 903.8, 903.10a or 903.12h as ordinary-game defects. Shared team turns and other optional formats were not exercised.
- **Delivery.** Start with A22 and A09 as isolated crash fixes. Then address action validation and rollback, suspended resolution, the shared damage pipeline, and the remaining rows. Move each repaired probe into the relevant integration suite, add a legal control and rerun the full suite. Keep the original audit IDs separate from the A-series probe IDs.
