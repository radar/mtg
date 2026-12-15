# Plan: decision gaps in the agent/runner layer

`GameRunner` plays a game by asking each player's `Agent` what to do. `GameRunner#prepare!` and the
`Agent` contract leave five kinds of decision unhandled today. Any card that needs one of them can't be
played through the runner, by a bot, or by self-play fuzzing (roadmap L2). This plan covers how to close
each gap.

Related roadmap items: C2c's "still open" list and G3 (cost framework) in `docs/engine_roadmap.md`.

## The common shape: actions declare their open questions

Four of the five gaps are the same problem. An action built by `Game#legal_actions` is blank: no targets,
no modes, no X, no costs paid. `GameRunner#prepare!` fills in those blanks with a `case` statement, and
it only knows a few kinds. Every new kind of blank needs another branch in the runner.

The proposal: each action answers `#open_questions`. Each question is a small value object that says what
must be decided. The action applies the answer itself. The runner then becomes a loop:

```ruby
# GameRunner#prepare!
while (question = action.next_question)
  answer = agent.answer(game, question)   # one Agent entry point for everything
  action.answer!(question, answer)        # validates; raises Magic::IllegalAction with a reason
end
```

Question kinds (a closed set, so every agent can handle all of them):

| Kind | Shape of answer | Used for |
|---|---|---|
| `PickOne` | one option | single target, colour of mana, a mode when exactly one is needed |
| `PickMany` | `min..max` options, maybe `distinct` | multi-target slots, "up to N", sacrifice/discard N, modes |
| `Number` | integer in `min..max` | X, amount of energy/life |
| `Distribute` | `{ option => n }` summing to `total` | divided damage/counters (`distribution:`) |
| `ManaPayment` | `{ color => n }` per cost symbol, or `:auto` | mana costs |
| `YesNo` | boolean | optional additional costs (kicker, bargain, behold, gift) |
| `Order` | permutation of options | scry/surveil ordering, top/bottom splits |

Each question carries `id`, `prompt` (text), `options` (engine objects), and its constraints. Questions are asked in rule 601.2 order: modes, X and optional costs, targets,
then total cost, then cost payment.

Do this in steps, not one rewrite. Every existing `pay_*`/`targeting` method stays as the thing an
answer calls, so the ~all specs that drive actions directly keep working.

### Step 0: the seam (small)

- Add `Magic::Question` and the subclasses above (`lib/magic/questions/`). Plain data, Marshal-safe (no
  lambdas, same rule as `Choice`).
- Add `Action#open_questions` (default `[]`), `#next_question`, `#answer!(question, answer)`.
- Add `Agent#answer(game, question)`. The base class dispatches to the existing methods
  (`choose_targets`, `choose_mana_payment`) so `ScriptedAgent` and `FirstLegalAgent` keep working.
- Teach `FirstLegalAgent#answer` a default for each kind (first option, minimum count, `:auto` mana,
  `false` for `YesNo`, identity order, everything to the first option for `Distribute`).
- Move today's `prepare!` branches behind `open_questions` one by one (self-tap, self-sacrifice,
  self-exile stay automatic: they have nothing to decide). `game_runner_spec.rb` must stay green after
  each move.

Done when: `GameRunner#prepare!` has no `case` on action class; existing runner specs pass unchanged.

**Status (2026-12-14): done.** API as built is in `docs/engine_notes.md`, "Questions". Differences from the
sketch above: an action overrides the private `questions` (not `open_questions`), `apply_answer` and
`answer_errors`; rejected answers raise `Magic::InvalidAnswer` (an `IllegalAction`) and the runner lets it
out rather than re-asking; `Distribute` takes `min_each` (default 1); `Agent#answer` answers `ManaPayment`
with `:auto` (so scripted specs don't change) until gap 3 wires `choose_mana_payment`.

## Gap 1: multi-target spells and abilities

Today: `prepare_single_target!` returns early for `multi_target?` cards. 44 card files define
`multi_target?`. `Cast#targeting` already validates the answer (`multi_target`, `can_target?(target,
index)`, `distinct_targets?`, `targets_legal?`, `number_of_targets(x)`, `divided_amount`).
`ActivateAbility#targeting` has the same signature.

Plan:

1. `Cast#open_questions` emits one question per target slot. For a `multi_target?` card, one `PickOne`
   (or `PickMany` for "up to N" slots) per entry in `target_choices`. For `number_of_targets(x)`, one
   `PickMany` with `min = max = number_of_targets(x)`, asked after X. Mark `distinct` from
   `distinct_targets?`.
2. Collect slot answers, then call `targeting(*answers)` once, so the existing validation runs in one place.
   A raised `InvalidTarget` becomes the answer's error.
3. `targets_legal?(targets)` is a whole-set rule. Apply it after the last slot, and re-ask from the
   first slot on failure.
4. Divided spells (`divided_amount`): after targets, a `Distribute` question with `total =
   divided_amount`. Skip it when the existing auto-split rule applies (targets == amount).
5. Same for `ActivateAbility` and for triggered abilities that target when put on the stack (check how
   `TriggeredAbility` uses `multi_target?` and route it through the same question builder).
6. Shared builder: `Magic::Questions::TargetSlots.for(source, x:)` so Cast, ActivateAbility and triggers
   don't each re-derive slots.

Specs: one runner spec per shape: two different-type slots, "up to two", distinct targets, X targets
(Thrive-style), divided damage, a `targets_legal?` card. Use `ScriptedAgent` answers.

Done when: no `multi_target?` card is skipped by `prepare!`; a self-play fuzz run (roadmap L2) can cast them.

## Gap 2: costs that need a chosen permanent or card

Today: `Costs::Tap`, `Sacrifice`, `SacrificeAnother`, `SacrificeAny`, `Discard`, `DiscardCards`,
`ExileFromGraveyard`, `ReturnLands`, `ReturnPermanent`, `MultiTap`, `Blight`, `Forage`, `RemoveCounter`
and others each have their own `pay(...)` signature and their own `pay_*` method on `ActivateAbility`
and `Cast`. `can_pay?` arity is inconsistent (`Costs::Tap#can_pay?(_player, permanent)`). `legal_actions`
can't check affordability, so it offers unaffordable abilities.

This is roadmap G3. Plan only what the runner needs, so G3 can grow from it:

1. **One cost protocol.** Every `Costs::*` answers:
   - `question(player)` → a `Question` or `nil` (nothing to decide: self-tap, pay life, discard hand).
   - `pay_answer(player, answer)` → calls the existing `pay(...)`.
   - `can_pay?(player)` with one argument everywhere. `Costs::Tap` and friends compute candidates from
     the player instead of needing a target passed in.

   Add a shared spec that loads every class in `lib/magic/costs/` and checks it responds to these, so new
   costs can't skip the protocol.
2. **Adapter, not rewrite.** Add the three methods to the cost classes in groups (sacrifice family, discard
   family, tap family, exile/return family, counters, energy/life, mana-or-X hybrids such as
   `BlightOrMana`, `ForageOrMana`, `SacrificeOrMana`). The `pay_*` methods on actions stay and become
   thin wrappers.
3. **Action wiring.** `ActivateAbility#open_questions` and `Cast#open_questions` (additional costs) append
   each unpaid cost's question after targets (rule 601.2h order), then `finalize_costs!`.
4. **Affordability in `legal_actions`.** With uniform `can_pay?(player)`, `activatable_abilities` can
   filter on every cost, not only `SelfTap#unpayable_reason`. This removes the "legal but unaffordable"
   entries noted in `docs/engine_notes.md`.
5. **Kicker-like optional costs** (`kicker_cost`: Bargain, OptionalBehold, Gift, MultipleKickers):
   `YesNo` first, then the cost's own question when the answer is yes.

Specs: a runner spec per family (sacrifice a creature, discard a card, tap an untapped creature you
control, exile N from graveyard, remove a counter, bargain). Plus the protocol spec from item 1.

Done when: `GameRunner` can activate/cast everything in the families above with `ScriptedAgent`; the
fuzz run reports no "forgot to pay" failures.

## Gap 3: mana payment is auto-only

Today: `GameRunner` calls `Costs::Mana#auto_pay`, from mana already floating. `Agent#choose_mana_payment`
is never called. The agent must tap lands first through separate `ActivateManaAbility` actions, and X is
never set (X spells are cast with X = 0).

Plan:

1. **X first.** For a cost with `:x`, ask a `Number` question (`min 0`, `max` = mana the player could
   produce minus the rest of the cost). Set it with the existing `value_for_x` path before targets,
   because `number_of_targets(x)` and `target_fits_x?` read it.
2. **Payment question.** `ManaPayment` with the cost broken into symbols, the pool, and `:auto` as an
   accepted answer. An explicit answer goes to `Costs::Mana#pay(player:, payment:)` (the same hash shape
   specs use, `generic: { green: 1 }`). `FirstLegalAgent` answers `:auto`.
3. **Tapping as part of payment (later).** Rule 601.2g lets a player activate mana abilities while paying.
   Add an optional `tap:` list to the `ManaPayment` answer: the runner activates those mana abilities
   (through the existing `ActivateManaAbility` prepare path) and then pays. Keep the separate tap actions
   too. Without this, an agent has to take one action per land before every spell.
4. **Restricted mana and hybrid/Phyrexian.** `auto_pay_hybrid_costs` and `pay_life_for_black` already
   exist. Expose hybrid symbols as a choice in the `ManaPayment` question; Phyrexian as a `YesNo` per
   symbol. `Player#spend_restricted_mana` must still be used so `ManaRestriction#spent_on` fires.

Specs: X spell for X = 2; explicit payment choosing which colour pays generic; hybrid paid with each side;
pay-with-tap list taps exactly the named lands.

Done when: an agent can cast an X spell with X > 0, and choose its payment, through the runner.

## Gap 4: blocks are offered one pair at a time

Today: `legal_actions` emits a `DeclareBlocker` per (attacker, creature) pair. An agent declares blocks
one action at a time and passes when done. `Agent#choose_blockers` exists but is never called. Menace is
only validated when leaving the step (`CombatPhase#validate_blocks!`), so a half-finished menace block
fails late. Multi-block damage order and the defending player's side of damage division (D3 follow-up)
aren't decisions at all.

Plan:

1. **Keep the pair actions** (scripts and specs use them), and add a combined path: in the declare-blockers
   step, the runner asks the defending player one `BlockAssignment` question (a new kind:
   `{ blocker => attacker }`, each blocker at most `maximum_attackers_blocked` attackers).
2. Validate the whole assignment before applying it: per-pair `illegal_block_reason`, plus a
   whole-set check that extracts `validate_blocks!`'s menace/"can't block alone" rules into a method that
   takes a proposed assignment. On failure, return the reason and re-ask; nothing is half-applied.
3. Apply it via `Player#declare_blocker` for each pair so `Actions::DeclareBlocker` legality and events stay
   the single path.
4. Same treatment for attacks (`AttackAssignment`: `{ attacker => player/planeswalker/battle }`, with
   "must attack" from goad and "can't attack alone" checked as a set). Rules that apply to the whole
   attack can then be checked before anything is declared.
5. **Damage assignment**: after blocks, if an attacker has more than one blocker or has trample, ask the
   attacking player a `Distribute` question and pass the answer to
   `current_turn.assign_combat_damage`. `FirstLegalAgent` answers with the current default (lethal in
   declaration order).

Specs: menace attacker with one blocker is rejected as a set; two blockers on one attacker; a creature
that can block two attackers; trample damage split; goad must-attack.

Done when: a combat step is one decision per side; `choose_blockers` is either used or removed.

## Gap 5: pending `Choice` answers have ~30 different shapes

Today: 95 `Choice` classes, about 30 distinct `resolve!` keyword signatures (`target:`, `targets:`,
`creature_type:`, `color:`, `cards:`, `payment:`, `top:/bottom:`, `pile:`, `door:`, `counters:`,
`discard:/sacrifice:`, ...). `GameRunner` calls `agent.resolve_choice` and passes the returned hash
straight to `game.resolve_choice!`. Only `ScriptedAgent` can answer. `Choice#prompt`, `#modes`,
`#payment_cost`, `<keyword>_choices`, `upto` and `amount` exist for arena's UI but aren't a contract.

Plan:

1. Each `Choice` declares `#questions`: a list of `[keyword, Question]` pairs using the kinds above.
   `resolve!` gets the answers as keywords, unchanged. Examples:
   - `resolve!(target:)` → `[[:target, PickOne(choices)]]`
   - `resolve!(targets:)` with `upto` → `[[:targets, PickMany(choices, 0..upto)]]`
   - `resolve!(top: [], bottom: [])` → one `Order` question with a split point, mapped to both keywords
   - `resolve!(payment: nil)` ("you may pay") → `YesNo`, then the payment from `payment_cost`
   - `resolve!(creature_type:)` / `color:` / `door:` / `pile:` → `PickOne` over the fixed set
2. Provide defaults in base classes so most subclasses need nothing: `Choice::Targeted` → `PickOne`/
   `PickMany` from `choices` and `choice_amount`; the `<keyword>_choices` convention → one `PickOne` per
   keyword. Only odd shapes (Fact or Fiction piles, scry/surveil, discard-or-sacrifice) write their own.
3. `GameRunner#resolve_pending_choice!` asks each question through `Agent#answer` and calls
   `resolve_choice!(**answers)`. `ScriptedAgent` keeps working by also accepting a whole hash for
   `resolve_choice` (back-compat).
4. **Coverage spec**: iterate every `Choice` subclass and check `questions` keywords match the
   `resolve!` method's keyword parameters (`method(:resolve!).parameters`). A new choice with a new
   keyword fails this spec until it declares its question. This is what keeps agents (and arena) from
   needing a table of class names.
5. `skip_choice!` ("you may") becomes a `YesNo` or an empty `PickMany` with `min 0`, depending on the
   choice's `optional?`.

Specs: the coverage spec; a runner game whose deck includes a scry land, a "choose a creature type"
card, a "you may pay {2}" trigger and a modal-on-resolution choice, all answered by `FirstLegalAgent`.

Done when: `FirstLegalAgent` can answer every `Choice` subclass (C2c's last open item), and the fuzz
run (L2) can include cards that create choices.

## Also needed: legality before costs

**Status (2026-12-14): done** on `engine-gaps/legality-before-costs`. `Action#proposal_illegal_reason` and
`#check_proposal!` run before the cost block (`Player` helpers) and before the first question
(`GameRunner#prepare!`); `GameRunner` snapshots the game with Marshal and carries on from the copy when an
action is rejected, telling the agent through `Agent#action_rejected`. Not done here: checking each target
as it is answered (targets are still validated together by `targeting`, which gap 1 reworks), and early
checks for `UnlockDoor`, `Ninjutsu`, `Suspend` and `TurnFaceUp` (they only get the early priority check).
Details: `docs/engine_notes.md`, "Action Legality".

After a rollback the runner keeps playing the Marshal copy, and `Game#run!` returns that new `Game`
(decided 2026-12-14; specs pin it down).

How `GameRunner` recovers from a bad answer (decided 2026-12-14; implemented once this branch and
`engine-gaps/combat-questions`, Gap 4's re-ask loop in `prepare!`, are merged together). Choose by where
the rejection happened:

- **The answer's shape is rejected** (`Question#invalid_reason`): ask the same question again, up to
  `ANSWER_ATTEMPTS`. Nothing has changed yet, so this is always safe.
- **`apply_answer` or `perform` raises** (an `InvalidAnswer` wrapping an engine error, `IllegalAction`,
  `Costs::Mana::CannotPay`): roll back to the snapshot and call `Agent#action_rejected`, up to
  `max_rejections`. The game may have changed partway through.
- **The whole action is illegal** (`check_proposal!`): refuse it. Nothing was paid, so there is nothing to
  roll back.
- Don't nest the two loops (3×3 attempts). Once two-phase preparation (below) lands, engine rejections
  become safe to ask again too, and rollback is left only for failures in the final payment.

Follow-up:

- **Two-phase preparation**: record answers without changing the game, then apply every cost and payment
  at the end (rule 601.2 order). A bad answer then changes nothing, so asking again is always safe and the
  per-action Marshal snapshot is only needed for failures during the final payment. Makes Gap 4's
  re-asking and this rollback compatible, and removes the copy cost.

The original plan:

`docs/engine_notes.md` (Action Legality): `illegal_reason` runs after costs are paid, so an illegal cast
can leave mana spent or a land tapped. Any agent that isn't scripted (a bot, a fuzzer, a human through
arena) will hit this. With the question flow, check `illegal_reason` (timing, zone, controller) before the first cost
question, and check targets as they are answered. Keep the post-payment check for rules that depend on
the paid cost. Wrap the whole prepare in a snapshot (Marshal copy, as `Table` already does) so a failed
answer can roll back instead of leaving the game half-paid.

## Order and size

| Order | Work | Size | Unblocks |
|---|---|---|---|
| 1 | Step 0: `Question` seam, `Agent#answer`, runner loop | S | everything below |
| 2 | Gap 5: `Choice#questions` + coverage spec | M | `FirstLegalAgent` answers all choices; fuzzing with real decks |
| 3 | Gap 1: target slots | M | 44 multi-target cards |
| 4 | Gap 3: X and explicit mana payment | S–M | X spells; tap-and-pay in one decision |
| 5 | Gap 2: cost protocol (G3 core) | L | most activated abilities; accurate `legal_actions` |
| 6 | Gap 4: combined attack/block/damage questions | M | combat in one decision per side |
| 7 | Legality before costs, rollback | S | illegal attempts no longer leave mana spent |

Gap 5 goes before Gap 1 because choices appear in nearly every game (scry lands, ETB choices); a runner
that stalls on them can't be fuzzed with real decks. Each gap is independently shippable, and each one
lands with an `engine_notes.md` update and a `docs/engine_roadmap.md` status line (C2c / G3).

## Out of scope here

- Mulligans and game setup (roadmap H2).
- Priority shortcuts such as "pass until my main phase": a runner feature, not an engine gap.

## Follow-ups

### Gap 1 (targets)

- Audit the 44 `multi_target?` cards for "up to one" slots. Only Conduct Electricity declares
  `optional_target_slot?`; the rest ask optional slots as required.
- Spells that divide damage or counters don't reach the `Distribute` question; only abilities do. The
  branch is based on `ff3ed2aa`, where `Cast#targeting` takes no `distribution:`. Check again after
  rebasing on master.
- `FirstLegalAgent` answers a `Distribute` with no `default` by putting everything on the first option,
  which breaks `min_each`. Give Gap 1's `Distribute` questions a `default` (Gap 4 added that argument).

### Gap 2 (costs)

- Alternative costs (flashback, Force of Will style, the Flares, energy) aren't asked as questions,
  because `legal_actions` never builds those casts.
- There is no `GameRunner` + `ScriptedAgent` spec per cost family; the specs call `answer!` directly.
- There is no self-play fuzz run (L2) over the new cost families.

### Gap 3 (mana)

- `legal_actions` only offers spells that floating mana can pay for (`Cast#can_perform?` checks the
  pool). Count untapped mana sources so the tap list is useful.
- There is no spec for X on a non-mana activated ability (none exists today).
- The cost parser has no general Phyrexian symbol; only pay-life-for-{B} (K'rrik, `phyrexian_black`) is
  asked.

### Gap 4 (combat)

- A creature blocking several attackers can't choose how to divide its damage; the engine default
  applies.
- Goad is "attacks each combat if able", without "attacks a player other than the goader".
- Battles can't be chosen as attack targets.
- Goad and the "alone" rules are tested by stubbing, not with real cards.

### Gap 5 (choices)

- Four choices have no questions: `Choice::MoveToBattlefield` (abstract), `BilboThiefInTheNight::CastChoice`
  (the cost depends on the chosen spell), and `DisruptorFlute::NameChoice` and `Necromentia::NameChoice`
  (no list of card names to offer).
- Optional keywords of unknown kind aren't asked, so `resolve!` uses its defaults: Rhys `remove:`, Sanar
  `exiles:`, Rootweaver `for_you:`, Desolation of Smaug `mana:`.

### Legality before costs

- Check each target as it is answered.
- Give `UnlockDoor`, `Ninjutsu`, `Suspend` and `TurnFaceUp` a full early legality check; today they only
  get the priority check.
- Implement the bad-answer recovery rule (ask again on a shape error, roll back on an engine error) when
  Gap 4 and this branch are merged.
- Two-phase preparation: answers record and don't change the game; costs are paid at the end. This removes
  the per-action Marshal copy for the normal case.
