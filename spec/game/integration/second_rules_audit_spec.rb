# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Second rules audit" do
  include_context "two player game"
  let(:game) do |example|
    seats = example.metadata[:multiplayer] ? [Magic::Player.new(name: "C")] : []
    Magic::Game.new(players: seats, enforce_priority: true).tap do |g|
      seats.each { |p| 14.times { p.library.add(Magic::Cards::Forest.new(game: g, owner: p)) } }
    end
  end
  before { go_to_main_phase! }

  def bear(owner = p1)
    ResolvePermanent("Grizzly Bears", owner: owner)
  end

  def pass_round
    game.remaining_players.size.times { game.pass_priority! }
  end

  def attack(creature)
    pass_round
    pass_round
    p1.declare_attacker(attacker: creature, target: p2)
    current_turn.finish_declarations!
  end

  it "A01 rejects casting from an opponent's hand" do
    bolt = Card("Lightning Bolt", owner: p2)
    p2.hand.add(bolt)
    p1.add_mana(red: 1)
    expect { p1.cast(card: bolt) { _1.auto_pay_mana.targeting(p2) } }.to raise_error(Magic::IllegalAction)
  end

  it "A02 rejects a nonland played as a land" do
    card = Card("Grizzly Bears")
    p1.hand.add(card)
    expect { p1.play_land(land: card) }.to raise_error(Magic::IllegalAction)
  end

  it "A03 requires a Bolt target before stacking it" do
    bolt = Card("Lightning Bolt")
    p1.hand.add(bolt)
    p1.add_mana(red: 1)
    expect { p1.cast(card: bolt) { _1.auto_pay_mana } }.to raise_error(StandardError) { |error|
      expect(error).to be_a(Magic::IllegalAction).or be_a(Magic::Actions::Cast::InvalidTarget)
    }
  end

  it "A04 leaves a sacrifice unpaid for an out-of-priority activation" do
    dog = ResolvePermanent("Selfless Savior", owner: p2)
    ally = bear(p2)
    expect { p2.activate_ability(ability: dog.activated_abilities.first) { _1.targeting(ally) } }
      .to raise_error(Magic::IllegalAction)
    expect(game.battlefield.include?(dog)).to be(true)
  end

  it "A05 returns mana after an incompletable payment" do
    card = Card("Grizzly Bears")
    p1.hand.add(card)
    p1.add_mana(green: 1, red: 1)
    history = current_turn.actions.dup
    expect { p1.cast(card: card) { _1.pay_mana(generic: { green: 1 }, green: 1) } }.to raise_error(Magic::Player::UnpayableMana)
    expect(p1.mana_pool[:green]).to eq(1)
    expect(current_turn.actions).to eq(history)
  end

  it "A06 expires a permission across a leave and return to exile" do
    card = Card("Grizzly Bears")
    game.exile.add(card)
    game.play_permissions.grant_free_while_exiled(card: card, player: p1)
    card.move_zone!(to: p1.hand)
    card.move_zone!(to: game.exile)
    expect(game.play_permissions.permits?(card, p1)).to be_falsey
  end

  it "A07 rechecks hexproof for a loyalty ability" do
    walker = ResolvePermanent("Liliana, Waker Of The Dead")
    creature = bear(p2)
    p1.graveyard.add(Card("Forest"))
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[1]) { _1.targeting(creature) }
    creature.grant_hexproof!
    game.tick!
    pass_round
    expect(creature.power).to eq(2)
  end

  it "A08 offers a spell copy to Counterspell" do
    Magic::CopyEffect.put_copies_on_stack!(game, receiver: Card("Lightning Bolt"), targets: [p2], controller: p1)
    expect(Card("Counterspell", owner: p2).target_choices.include?(game.stack.first)).to be(true)
  end

  it "A09 resolves a copy of an X spell" do
    target = bear
    card = Card("Gaze Of Granite")
    p1.hand.add(card)
    p1.add_mana(green: 3, black: 2)
    p1.cast(card: card, value_for_x: 2) { _1.pay_mana(x: { green: 2 }, green: 1, black: 2) }
    Magic::CopyEffect.put_copies_on_stack!(game, receiver: card, targets: [], controller: p1)
    pass_round
    expect(p1.graveyard).to include(target.card)
    expect(card.zone.stack?).to be(true)
  end

  it "A10 rejects turning a manifest face up without priority" do
    card = Card("Grizzly Bears", owner: p2)
    p2.hand.add(card)
    facedown = game.manifest!(card)
    p2.add_mana(green: 2)
    expect { p2.turn_face_up(permanent: facedown) { _1.pay_mana(generic: { green: 1 }, green: 1) } }
      .to raise_error(Magic::IllegalAction)
  end

  it "A11 removes an attacker when control changes" do
    attacker = bear
    attack(attacker)
    attacker.gain_control_until_eot!(p2)
    game.tick!
    expect(attacker.attacking?).to be_falsey
  end

  it "A12 removes attackers at the end of combat" do
    attacker = bear
    attack(attacker)
    pass_round
    current_turn.finish_declarations!
    3.times { pass_round }
    expect(current_turn.step).to eq("second_main")
    expect(attacker.attacking?).to be_falsey
  end

  it "A13 gives a damaged creature minus counters for infect" do
    source = ResolvePermanent("Flensermite")
    target = bear(p2)
    source.fight(target, 1)
    game.tick!
    expect(target.power).to eq(1)
  end

  it "A14 reports infect combat damage to a player" do
    source = ResolvePermanent("Flensermite")
    source.fight(p2, 1)
    expect(current_turn.events.grep(Magic::Events::CombatDamageDealt).size).to eq(1)
  end

  it "A15 grants no life for prevented combat damage" do
    source = bear
    source.grant_lifelink!
    target = bear(p2)
    target.add_counter(Magic::Counters::Shield)
    game.tick!
    source.fight(target, 1)
    expect(target.damage).to eq(0)
    expect(p1.life).to eq(20)
  end

  it "A16 lets unpreventable damage through a shield" do
    target = bear(p2)
    target.add_counter(Magic::Counters::Shield)
    current_turn.damage_cant_be_prevented!
    bear.fight(target, 1)
    expect(target.damage).to eq(1)
  end

  it "A17 permits concession during declarations" do
    2.times { pass_round }
    game.take_action(p2.prepare_action(Magic::Actions::Concede))
    expect(p2.lost?).to be(true)
  end

  it "A18 puts cycling on the stack before the draw" do
    card = Card("Spark Spray")
    p1.hand.add(card)
    p1.add_mana(red: 1)
    p1.cycle(card: card) { _1.pay_mana(red: 1) }
    expect(game.stack.count).to eq(1)
    expect { game.stack.counter!(game.stack.abilities.first) }.not_to change { p1.hand.count }
    expect(p1.graveyard).to include(card)
    expect(game.stack).to be_empty
  end

  it "A19 offers a playable card in shared exile" do
    card = Card("Grizzly Bears")
    game.exile.add(card)
    game.play_permissions.grant_until_end_of_turn(card: card, player: p1)
    p1.add_mana(green: 2)
    expect(p1.prepare_cast(card: card).legal?).to be(true)
    expect(game.legal_actions(p1).grep(Magic::Actions::Cast).map(&:card).include?(card)).to be(true)
  end

  it "A20 puts the monarch draw on the stack" do
    p1.become_monarch!
    current_turn.end!
    expect(game.stack.count).to eq(1)
    expect { pass_round }.to change { p1.hand.count }.by(1)
  end

  it "A21 reassigns the monarch when a nonactive player leaves", :multiplayer do
    p2.become_monarch!
    p2.lose!(conceded: true)
    expect(game.monarch == p1).to be(true)
  end

  it "A22 completes the end step with no active player and no monarch", :multiplayer do
    p1.lose!(conceded: true)
    expect { current_turn.end! }.not_to raise_error
  end

  it "A23 checks payment against an unchangeable life total" do
    p1.freeze_life_total_until_eot!
    expect(Magic::Costs::PayLife.new(bear, amount: 1).can_pay?(p1)).to be_falsey
  end

  it "A24 applies lifelink to noncombat creature damage" do
    source = bear
    source.grant_lifelink!
    source.bite!(bear(p2))
    expect(p1.life).to eq(22)
  end

  it "A25 detaches an animated Equipment without reconfigure" do
    creature = bear
    equipment = ResolvePermanent("Barrow Blade")
    equipment.attach_to!(creature)
    equipment.become_creature!(power: 2, toughness: 2)
    game.tick!
    expect(equipment.attached_to.nil?).to be(true)
  end

  it "A26 refuses a mana activation without priority or a payment" do
    forest = ResolvePermanent("Forest", owner: p2)
    expect { p2.activate_ability(ability: forest.activated_abilities.first) }
      .to raise_error(Magic::IllegalAction)
  end

  it "A27 restarts the pass sequence after a mana ability" do
    forest = ResolvePermanent("Forest", owner: p2)
    game.pass_priority!
    p2.activate_ability(ability: forest.activated_abilities.first)
    expect(game.pass_priority!).to eq(:passed)
  end

  it "A28 does not treat zero damage as a damage event" do
    source = bear
    game.add_effect(Magic::Effects::DealDamage.new(source: source, target: p2, damage: 0))
    expect(current_turn.events.grep(Magic::Events::DamageDealt).size).to eq(0)
  end

  it "A29 expires player hexproof when cleanup reopens priority" do
    card = Card("Opt")
    game.exile.add(card)
    game.play_permissions.grant_until_end_of_turn(card: card, player: p1)
    p1.gain_hexproof_until_end_of_turn!
    target = bear
    target.modify_toughness(1)
    target.modify_toughness(-2, until_eot: false)
    current_turn.end!
    current_turn.cleanup!
    expect(game.priority_player == p1).to be(true)
    expect(p1.hexproof?).to be_falsey
    expect(game.play_permissions.permits?(card, p1)).to be_falsey
  end

  it "A30 removes a phased-out attacker from combat" do
    creature = bear
    attack(creature)
    creature.phase_out!
    game.tick!
    expect(creature.attacking?).to be_falsey
  end

  it "A31 applies deathtouch to a noncombat bite" do
    source = ResolvePermanent("Selfless Savior")
    source.grant_deathtouch!
    target = bear(p2)
    source.bite!(target)
    game.tick!
    expect(game.battlefield.include?(target)).to be(false)
  end

  it "A32 distributes one lifelink source's damage as one life gain" do
    attacker = bear
    attacker.grant_lifelink!
    blockers = Array.new(2) { ResolvePermanent("Selfless Savior", owner: p2) }
    attack(attacker)
    pass_round
    blockers.each { p2.declare_blocker(blocker: _1, attacker: attacker) }
    current_turn.finish_declarations!
    pass_round
    expect(p1.life).to eq(22)
    expect(current_turn.events.grep(Magic::Events::LifeGain).size).to eq(1)
  end

  it "A33 applies a dependency across two different permanents in one check" do
    first = bear
    second = bear
    dependent = Class.new(Magic::Abilities::Static::TypeGrant) do
      type_grants Magic::Types::Artifact
      def applies_to?(target) = target == source && battlefield.lands.any?
    end
    allow(first).to receive(:static_abilities).and_return([dependent.new(source: first)])
    second.add_types(Magic::Types::Land)
    game.tick!
    expect(first.artifact?).to be(true)
  end

  it "A34 keeps Opt on the stack until the scry and draw finish" do
    card = Card("Opt")
    p1.hand.add(card)
    p1.add_mana(blue: 1)
    p1.cast(card: card) { _1.auto_pay_mana }
    pass_round
    expect(game.choices.first).to be_a(Magic::Choice::Scry)
    expect(card.zone.stack?).to be(true)
    expect { game.stack.skip_choice! }.to change { p1.hand.count }.by(1)
    expect(p1.graveyard).to include(card)
  end

  it "A35 keeps the caster as the decision maker for a borrowed Opt" do
    card = Card("Opt", owner: p2)
    game.exile.add(card)
    game.play_permissions.grant_until_end_of_turn(card: card, player: p1)
    p1.add_mana(blue: 1)
    p1.cast(card: card) { _1.auto_pay_mana }
    pass_round
    expect(game.choices.first.chooser == p1).to be(true)
    restored = Marshal.load(Marshal.dump(game))
    caster = restored.choices.first.chooser
    owner = restored.remaining_players.find { _1 != caster }
    expect { restored.stack.resolve_choice!(top: [caster.library.first]) }.to change { caster.hand.count }.by(1)
    expect(owner.graveyard.first.name).to eq("Opt")
  end

  it "A36 returns a borrowed spell to its owner's hand" do
    card = Card("Opt", owner: p2)
    game.exile.add(card)
    game.play_permissions.grant_until_end_of_turn(card: card, player: p1)
    p1.add_mana(blue: 1)
    action = p1.cast(card: card) { _1.auto_pay_mana }
    action.return_to_hand!
    expect(p2.hand.include?(card)).to be(true)
  end

  def cast_scrapshooter(recipient = p2)
    card = Card("Scrapshooter")
    p1.hand.add(card)
    p1.add_mana(green: 3)
    p1.cast(card: card) do |action|
      action.promise_gift(recipient: recipient)
      action.auto_pay_mana
    end
    pass_round
    order = game.choices.first
    if order.is_a?(Magic::Choice::OrderTriggers)
      game.stack.resolve_choice!(target: order.triggers.find { _1.is_a?(Magic::Actions::Cast::GiftTrigger) })
    end
  end

  it "A37 waits for the permanent's gift trigger to resolve before the draw" do
    cast_scrapshooter
    expect(p2.hand.count).to eq(7)
    expect { pass_round }.to change { p2.hand.count }.by(1)
  end

  it "A38 asks for Scrapshooter's target before the next priority window" do
    blade = ResolvePermanent("Barrow Blade", owner: p2)
    stone = ResolvePermanent("Stone of Erech", owner: p2)
    cast_scrapshooter
    expect(game.choices.first.choices.to_a).to contain_exactly(blade, stone)
    game.stack.resolve_choice!(target: stone)
    pass_round
    expect(p2.graveyard).to include(stone.card)
    expect(p2.hand.count).to eq(7)
    expect { pass_round }.to change { p2.hand.count }.by(1)
  end

  it "A39 does not transfer a promised gift when its recipient leaves", :multiplayer do
    card = Card("Dawn's Truce")
    p1.hand.add(card)
    p1.add_mana(white: 2)
    p1.cast(card: card) do |action|
      action.promise_gift
      action.auto_pay_mana
    end
    other = game.players.last
    expect(game.opponents(p1).first == p2).to be(true)
    p2.lose!(conceded: true)
    pass_round
    expect(other.hand.count).to eq(7)
  end

  it "A40 emits no gain event for gaining zero life" do
    p1.gain_life(0)
    expect(current_turn.events.grep(Magic::Events::LifeGain).size).to eq(0)
  end

  it "A41 phases out attached Equipment with its bearer" do
    target = bear
    equipment = ResolvePermanent("Barrow Blade")
    equipment.attach_to!(target)
    target.phase_out!
    expect(equipment.phased_out?).to be(true)
  end

  it "A42 ignores phased-out creatures when choosing Bolt targets" do
    target = bear(p2)
    target.phase_out!
    expect(Card("Lightning Bolt").target_choices.include?(target)).to be(false)
  end

  it "A43 consumes a stun counter instead of untapping outside the untap step" do
    target = bear
    target.tap!
    target.add_counter(Magic::Counters::Stun)
    target.untap!
    expect(target.tapped?).to be(true)
  end

  it "A44 emits no second tap event for an already tapped creature" do
    target = bear
    target.tap!
    game.add_effect(Magic::Effects::Tap.new(source: target, target: target))
    expect(current_turn.events.grep(Magic::Events::PermanentTapped).size).to eq(1)
  end

  it "A45 forgets nonlethal deathtouch damage after an indestructible creature survives a check" do
    target = bear(p2)
    target.grant_indestructible!
    source = bear
    source.grant_deathtouch!
    game.tick!
    source.fight(target, 1)
    game.tick!
    expect(game.battlefield.include?(target)).to be(true)
    target.lose_keyword!(Magic::Keywords::INDESTRUCTIBLE)
    game.tick!
    expect(game.battlefield.include?(target)).to be(true)
  end

  it "A46 offers a choice between regeneration and a shield" do
    target = bear
    target.add_counter(Magic::Counters::Shield)
    target.regenerate!
    p1.agent = Magic::Agent.new
    allow(p1.agent).to receive(:choose_replacement_effect).and_return(:regenerate)
    target.destroy!
    expect(p1.agent).to have_received(:choose_replacement_effect)
    expect(target.regeneration_shield?).to be_falsey
    expect(target.counters.of_type(Magic::Counters::Shield).count).to eq(1)
  end

  it "A47 exposes a loyalty activation to ability counters" do
    walker = ResolvePermanent("Liliana, Waker Of The Dead")
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities.first)
    expect(game.stack.abilities.include?(game.stack.first)).to be(true)
  end

  it "A48 does not offer the same target twice for a single-target Bolt" do
    card = Card("Lightning Bolt")
    p1.hand.add(card)
    p1.add_mana(red: 1)
    expect { p1.cast(card: card) { _1.auto_pay_mana.targeting(p2, p2) } }
      .to raise_error(Magic::Actions::Cast::InvalidTarget)
  end

  it "gives the promised card to the named opponent in multiplayer", :multiplayer do
    recipient = game.opponents(p1).find { _1 != p2 }
    cast_scrapshooter(recipient)
    expect { pass_round }.to change { recipient.hand.count }.by(1)
    expect(p2.hand.count).to eq(7)
  end

  it "leaves the original spell on the stack when its copy is countered" do
    card = Card("Lightning Bolt")
    p1.hand.add(card)
    p1.add_mana(red: 1)
    p1.cast(card: card) { _1.auto_pay_mana.targeting(p2) }
    Magic::CopyEffect.put_copies_on_stack!(game, receiver: card, targets: [p2], controller: p1)
    copy = game.stack.spells.find { _1.is_a?(Magic::Stack::SpellCopy) }
    game.stack.counter!(copy)
    expect(card.zone.stack?).to be(true)
    expect { pass_round }.to change { p2.life }.by(-3)
    expect(p1.graveyard).to include(card)
  end

  it "spends the generic pool unit together with colored mana" do
    card = Card("Grizzly Bears")
    p1.hand.add(card)
    p1.add_mana(green: 1, generic: 1)
    p1.cast(card: card) { _1.pay_mana(generic: { generic: 1 }, green: 1) }
    expect(p1.mana_pool.values.sum).to eq(0)
  end

  it "checks priority before the casting block can pay an additional cost" do
    card = Card("Lightning Bolt", owner: p2)
    p2.hand.add(card)
    p2.add_mana(red: 1)
    expect { p2.cast(card: card) { raise "premature cost payment" } }.to raise_error(Magic::IllegalAction)
  end

  it "C01 draws in an extra beginning phase after the skipped opening draw" do
    current_turn.queue_additional_beginning_phase!
    2.times { pass_round }
    current_turn.finish_declarations!
    2.times { pass_round }
    expect(current_turn.step).to eq("second_main")
    pass_round
    current_turn.upkeep!
    pass_round
    expect(current_turn.step).to eq("draw")
    expect(p1.hand.count).to eq(8)
  end

  it "C02 rechecks hexproof for ordinary spells" do
    bolt = Card("Lightning Bolt")
    p1.hand.add(bolt)
    p1.add_mana(red: 1)
    p1.cast(card: bolt) { _1.auto_pay_mana.targeting(p2) }
    p2.gain_hexproof_until_end_of_turn!
    pass_round
    expect(p2.life).to eq(20)
  end

  it "C03 gives a multiplayer starter their opening draw", :multiplayer do
    expect(game.remaining_players.count).to eq(3)
    expect(p1.hand.count).to eq(8)
  end
end
