# Comprehensive Rules audit and repair plan

Reviewed the working tree against [the September 25, 2026 rules](../data/MagicCompRules%2020260925.txt). Paths below are relative to `lib/magic/` unless prefixed with `spec/`. The primary path is a game with priority enforcement enabled, including GameRunner. Shortcuts such as `settle!` are useful in fixtures and aren't by themselves evidence of a violation.

The numbered findings describe the baseline. All 18 have implementation changes and regression coverage in this working tree. The table distinguishes the tested behavior from broader engine work still needed. In particular, the fixes for targets, simultaneous events and layers cover the cases below and do not establish compliance for every card.

## Implementation status

| IDs | Changes in the working tree | Remaining checks |
|---|---|---|
| 1 | Spells, modes, activated abilities and copies recheck targets. Migrated single-target triggers choose on placement, retain their controller and recheck on resolution. | Multiple equivalent targets now support partial resolution. Delayed triggers keep their creator. Review bespoke choices with distinct roles and other last known information. |
| 6 | Priority passes wait for outstanding choices. Nested automatic choices refresh characteristics without running a state-based check inside resolution. | The [follow-up](comprehensive_rules_audit_2.md#standard-and-commander) lists the corrected continuations. Generated effects and nested decisions still need coverage. |
| 7, 14, 15 | The engine selects state-based actions before applying them, collects legend decisions, preserves listeners for simultaneous deaths and checks again before stacking triggers. Empty-library attempts expire after a check. Protection detaches matching Equipment. | Grouped departures evaluate replacements and leave triggers before moving objects. Check bespoke effects that still move objects one at a time. |
| 8 | State triggers join the queue. Controllers order batches in active-player then nonactive-player order, including on extra turns. The second pass recognizes triggers responding to TriggerDoubled events. | The [multiplayer regressions](../spec/game/integration/simultaneous_rules_spec.rb) cover concessions during ordering and target selection. The fixture path without priority or agents uses deterministic order. |
| 4 | Both mana pools empty at step and phase boundaries. Retention can apply to a color or only to the units produced by an effect. | Agents can choose units of one color. The default spends restricted, ordinary and retained units in that order. |
| 5, 10 | Extra turns use a separate last-in-first-out schedule. Turn history contains only turns that have begun. Temporary permanent effects expire at the start of the specified player's turn. | A skipped seat or scheduled extra turn also expires effects tied to a departed player under 800.4m. |
| 2–3 | Both entry points use the same starter, shuffle, mulligan and opening-hand process. Priority begins in upkeep. A skipped draw goes straight to the next phase. | Standard and Commander use seven-card starts. Commander setup removes the registered commanders and sets starting life to 40. Deck validation is opt-in. |
| 9 | Cleanup waits for mandatory discards, ends temporary effects and checks state. Priority after a state change or a trigger leads to another cleanup. | Tests cover a saved discard, a draw on the stack after discard, a death without a trigger and quiet cleanup. |
| 11 | With priority enforced, the runner gathers declarations from the active player and then each defending player in their respective steps. The engine checks the entire group, charges the final attack tax and publishes combat events before granting priority. | Direct fixture calls without priority enforcement still allow incremental declarations. The priority path locks attack costs before mana abilities and can reverse those abilities on insufficient payment. Irreversible library changes prevent rollback. |
| 12 | Attack requirements allow a player to decline optional costs. Block validation searches legal groups for a better score, considering menace, capacity and restrictions on blocking alone. | Goad and encore requirements now score each defender separately. The engine handles a global attacker cap and “can’t attack alone”. Separate caps for different defenders need further work. |
| 13 | First or double strike creates a second damage step with priority between steps. The defending agent can divide a multi-blocker’s damage. | The fixture path without priority advances both steps automatically. The save test resumes after first-strike damage. |
| 16 | The resolver gathers all applicable replacements per source, filters by 616.1a–e, asks the affected player’s agent to break ties and recomputes after each application. | Effects default to ordinary. New self-replacements and entry replacements must declare their category. Card-specific entry code bypassing the resolver needs individual review. |
| 17 | Type and keyword operations recompute applicability and dependencies after each effect. Dependencies inside loops yield to timestamps. | The [second audit](comprehensive_rules_audit_2.md) covers battlefield-wide ordering for the supported layers. Arbitrary text rewrites remain outside that model. |
| 18 | Multiplayer departures remove owned objects, end recorded control effects, clear stack items and exile remaining controlled permanents. The current turn continues without an active player. Priority and later turns skip the vacant seat. A departed player’s earlier pass no longer counts toward resolving a stack item. | Test additional card-specific choices and linked effects when a player concedes during their resolution. |

### Running the changed paths

Use `Game.start!(players:, enforce_priority: true)` or add players and call the instance method. For deterministic fixtures specify `starting_player:` and `shuffle: false`. The default agent keeps its opening hand. An agent can override `mulligan?` and `bottom_cards`.

During declarations, `current_turn.declaration_player` identifies the decision maker and `game.priority_player` is empty. Submit actions through the player or runner. Call `finish_declarations!` to commit, or `reset_declarations!` to discard the current proposal. The runner treats a pass during this window as submission. Agents can override `assign_blocker_damage`, `choose_replacement_effect` and `choose_mana_units`.

The [boundary examples](../spec/game/integration/rules_boundaries_spec.rb) exercise setup, cleanup, combat and player departure. The [replacement examples](../spec/game/integration/replacement_effect_choice_order_spec.rb) and [layer examples](../spec/game/integration/continuous_effect_layers_spec.rb) cover category precedence, agent choice, reversed timestamps and a dependency loop.

Regression coverage lives in [target resolution](../spec/game/integration/resolution_targets_spec.rb), [priority checkpoints](../spec/game/integration/priority_checkpoints_spec.rb), [trigger ordering](../spec/game/integration/trigger_queue_spec.rb), [mana boundaries](../spec/game/integration/mana_boundaries_spec.rb) and [turn scheduling](../spec/game_spec.rb).

Two related fixes came out of the regression runs. A Saga with identical last two chapters now uses the chapter number to determine when to sacrifice it. Generated creature-type entry choices and Gathering Stone now ask for the creature type before stacking the look trigger, without resolving unrelated stack items. The permanent is still added to the battlefield before the answer, so effects that observe its chosen type at the moment of entry need further work.

## Verification on 16 December 2026

- The full RSpec suite passed all 12,844 examples in an isolated copy of HEAD with the 269 audit-related library and spec files overlaid.
- The shared working tree ran 12,844 examples with one failure at `spec/card_parser/effects/life_damage_draw_spec.rb:155`. The local trigger parser recognizes a once-per-turn attack trigger that this example expects to be unsupported. The isolated run excluded those independent local parser and card edits.
- `git diff --check` passed for the tracked changes.

## Reproduced behavior before repairs

In a two-player game with 12 Forests in each library, A starting, no permanents and no replacement effects, a Ruby probe observed all five results below. The probe used instance `start!`, advanced through untap and upkeep, and passed twice. It supplied Lightning Bolt directly through the cast API to isolate resolution.

| ID | Observation | Required result |
|---|---|---|
| 1 | A cast Lightning Bolt targeting B. After B gained hexproof, resolving the top item reduced B from 20 to 17. | B stays at 20. The spell has no legal targets. |
| 2 | A held priority in the initial “beginning” state. | The first ordinary priority window is upkeep. |
| 3 | After upkeep A had eight cards and priority in draw. | A enters the first main phase with seven cards. |
| 4 | One red mana added before untap was still available in draw. | It cannot survive the intervening step boundaries. Use mana produced during upkeep for the permanent regression test. |
| 5 | Scheduling an extra turn for B and then A gave B the next turn. | A takes the newest extra turn first. |

The remaining findings are from source inspection. Each entry gives a repair and a test to add. The audit samples shared engine behavior. It does not certify every card, parser rule, keyword, format or optional variant.

## P0 — Resolution and priority

### 1. Check targets again at resolution (608.2b, 702.11)

`actions/cast.rb:834–864` gives the gift and dispatches modes or the card with stored targets. `actions/activate_ability.rb:317` similarly forwards targets. `stack.rb#resolve_top!` has no common legality check. For example, `cards/lightning_bolt.rb` simply deals damage.

Record target slots, original zone identities and targeting restrictions when announcing spells and abilities. Recheck before any instructions, including gifts. If every chosen target is illegal, remove the item and use the appropriate zone destination without resolving, subject to specific rules such as bestow. Otherwise preserve slot positions, ignore illegal targets where required and perform the remaining instructions. Avoid rerunning casting costs or treating zero chosen targets as all illegal.

Test the Bolt case, a target leaving and returning, a modal spell with one surviving target, an activated ability, and an optional zero-target spell. Assert zone, events and untargeted effects as well as life totals.

### 6. Finish resolving before checking state (117.2e, 117.5, 608.2, 704.4)

`stack.rb#resolve_top!` guards its checkpoint when a choice is pending. After it returns, `game.rb:118–144` calls `receive_priority!` unconditionally, which runs state-based actions before checking for choices. Conversely, an automatic choice inside resolution can call `resolve_choice!` and run a checkpoint before the enclosing instructions finish.

Track whether resolution is still in progress, including suspended choices. Resume the same item until complete, then run one checkpoint before granting priority. Test a creature temporarily at zero toughness that recovers after a choice within the same spell. Run with automatic and agent answers through actual priority passes. It must survive both.

### 7. Perform state-based actions simultaneously and repeat before stacking triggers (704.3, 704.5j, 603.10)

`game/state_based_actions.rb#perform!` mutates the battlefield one category at a time and asks about legends last. `game.rb#check_state_based_actions!` can place triggers even when the pass changed state. Later checks can therefore observe an already altered battlefield, and successive waves of deaths can be split into separate trigger batches.

Determine applicable actions from one snapshot, gather required choices, commit one event with last known information, and repeat until stable. Only then place waiting triggers and check again. Test two creatures dying together from zero toughness and lethal damage, with each watching the other die. Separately, let a lord die and its dependent creature die on the next check. Both death triggers should be available for ordering together.

### 8. Let controllers order triggers in both passes (603.3b, 603.8, 101.4)

`game.rb:382–418,440–447,467–481` answers OrderTriggers with the first option, groups by player without distinguishing abilities triggered by other abilities triggering, and adds state triggers directly. The players array can also start with someone other than the active player on an extra turn.

Freeze the waiting batch. In active-player then nonactive-player order, collect each controller's chosen order for ordinary triggers. Repeat for triggers caused by abilities triggering. Route state triggers through the same queue with duplicate suppression. Leave deterministic choices to a default agent. Test both orders for two same-controller triggers, a second-pass trigger controlled by the active player, and a state trigger alongside an upkeep trigger.

## P1 — Turn structure and resources

### 2–3. Separate setup, skipped steps and priority (103.1, 103.3, 103.5–6, 103.8, 117.3a, 502.4, 614.10)

`game.rb:38–43,187–203` has divergent entry points. The class method advances again immediately. The instance method selects the first player, deals seven without a shuffle or mulligan round, offers opening actions and grants priority. `game/turn.rb:45–55` checks only `player.rb#skips_draw_step?` and still checkpoints a skipped draw.

Unify startup, accepting a predetermined starter and deck order for fixtures. Support shuffle, mulligan decisions and bottoming before opening actions. Start turn one once. Skip the entire draw step on the play in a duel and whenever an applicable effect skips it. Do not suppress later additional draw steps by testing only turn number.

Replace the opening expectations in `spec/game/integration/priority_spec.rb` with upkeep tests. Compare both entry points, a mulligan to six, the second player's draw, ordinary three-player first turns, and a skipped draw with neither a DrawStep event nor a priority window.

### 4. Empty mana at real boundaries (106.4, 500.5)

`player.rb:350–380` stores normal and restricted mana separately. `game/turn.rb` transitions expire neither. Add a shared end-of-step and end-of-phase hook for every player, including phases without steps. Apply retention effects before clearing balances. Test both pools across upkeep, main and combat, plus a control case where passing or resolving a spell within one step preserves mana.

### 5. Schedule extra turns newest first (500.7)

`game.rb:209–234` appends future turns and finds the first higher number. Separate scheduled turns from played history. Insert after the specified turn and number turns on entry. Preserve the normal rotation independently. Test A scheduling B then A, expecting extra A, extra B, regular B. Add another extra turn inside extra A and check trigger order and turn history.

### 9. Complete and repeat cleanup (514.1–3)

`game/turn.rb:109–112` queues a discard then immediately cleans the battlefield. `game_runner.rb:59–69` moves to the next turn once choices clear, even if a discard triggered an ability. Cleanup with no discard can miss its mandatory check entirely.

Wait for discards before removing damage and ending effects simultaneously. Check state and triggers. If actions occurred or triggers are waiting, open priority and run another cleanup after the stack empties and everyone passes. Test a discard trigger that draws a card, requiring another discard. Also test a creature dying when a temporary toughness boost expires and a quiet cleanup with no priority.

### 10. Expire “until your next turn” before untap (611.2a, 500.4)

`permanent.rb:562,1278–1286` expires protections, modifiers and remembered state on BeginningOfUpkeep. This leaves them active during untap. Expire them as the specified player's turn starts. Test an observer during untap and an intervening extra turn belonging to another player.

## P1 — Combat

### 11. Commit complete declarations before priority (508.1–2, 509.1–2)

`game/turn.rb:22–27,274–280,294–305,337–345` grants priority during declaration steps and checkpoints after individual actions. `actions/declare_attacker.rb` charges immediately and permits retargeting an existing attacker without recalculating the tax. A player can name an untaxed defender first and then change to a taxed one.

Collect declarations privately, validate the whole proposal and its costs, allow required mana abilities, then commit and process triggers before priority. Reject invalid proposals without taps or payments. Test two attackers with no instant window between them, a changed defender, and a rejected block followed by a legal retry.

### 12. Evaluate requirements across legal groups (508.1c–d, 509.1b–c)

`game/combat_phase.rb:273–305,330–334` checks individual availability. A must-be-blocked attacker with menace facing one ordinary blocker can make both zero and one block fail. A lone creature required to attack but forbidden to attack alone has the same conflict.

Enforce restrictions first and maximize satisfied requirements among legal declarations without forcing optional costs. Test both conflicts, then supply a second eligible creature and verify the maximum changes. Include an attack tax the player declines to pay.

### 13. Split damage steps and expose blocker assignment (510.1d, 510.2–4)

`game/turn.rb:387–392` runs both damage calls in one method. A checkpoint cannot let the runner pass priority or resolve responses before normal damage. `game/combat_phase.rb:372–379` automatically divides a multi-blocker's damage.

Schedule a second damage step only when first or double strike requires it. Return control to the priority loop between steps and retain first-step eligibility. Collect defender assignments before dealing simultaneous damage. Test removing a double striker between hits, a normal combat with one damage window, and a blocker assigning all damage to either of two attackers.

## P2 — Additional shared rules

| Finding and evidence | Repair and regression |
|---|---|
| **14. Empty-library loss persists** (704.5b). `player.rb:420–429` sets a flag that never clears. `game/state_based_actions.rb#make_players_lose` filters protected players before reading it. | Consume attempts on every check, including for players unable to lose. After a protected failed draw and a check, remove protection. Only a new failed draw should cause this loss. |
| **15. Protection leaves Equipment attached** (702.16d, 704.5n). `game/state_based_actions.rb#unattach_illegally_attached_equipment` checks host presence and creature type but omits protection. | Share attachment legality between attachment and state checks. Grant protection from artifacts after equipping. The Equipment stays on the battlefield unattached and its bonus ends. |
| **16. Replacement order follows enumeration** (616.1a–e). `game/replacement_effect_resolver.rb#resolve` offers all candidates and `player.rb:672` takes the first. | Filter to the first applicable rules category, let the affected chooser break ties, then recalculate. Reverse source order in a self-replacement versus ordinary replacement test. Also allow either order for two ordinary replacements. |
| **17. Layer dependencies are missing** (613.7–8). `permanents/continuous_effects.rb:11–15` explicitly relies on timestamps. | Evaluate dependencies within each layer or sublayer, recomputing after each application and using timestamp rules for loops. Test an older effect making artifacts creatures and a newer effect making lands artifacts. Lands must become creatures in either timestamp order. |
| **18. Eliminated players remain in rotation** (800.4a, 800.4j–k). `player.rb#lose!` marks and unsubscribes. `game.rb#next_active_player` rotates all seats and `#player_after` assumes the priority holder remains seated. | Implement ordered departure processing for owned objects, control effects and stack items. Skip departed seats while preserving the current turn. In a three-player game eliminate the active player with a stolen permanent and an ability pending. Check ownership, priority, stack and the next two turns. |

## Delivery and verification

1. Add failing integration examples by ID under `spec/game/integration/`. Drive timing cases through priority passes and GameRunner. Keep explicit fixture shortcuts separate from rules assertions.
2. Land 1 and 6–8 first. Require an event trace showing completed resolution, stable state, ordered triggers and the correct priority holder. Include 14–15 in the state-based action work.
3. Land 2–5 and 9–10 before 11–13. Update agents and legal-action enumeration alongside the new decision windows. Check save and restore during a pending choice and between damage steps.
4. Address 16–18 independently, rerunning the relevant replacement, continuous-effect and multiplayer examples. Run the full `bundle exec rspec` suite before merging each group. Review changed expectations against the cited rules.
5. Extend the audit with separate passes over casting costs and permissions (601–602), zone identity and copies (400, 707), keyword implementations (702), and supported variants (800–900 series). Track unsupported mechanics separately from incorrect behavior in implemented paths.

Baseline during review — 55 examples passed in the priority, trigger_queue, state_based_actions, turns and replacement_effect_choice_order integration specs. Those existing examples do not cover all cases above. The baseline predates the changes tracked above.
