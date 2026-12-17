require "spec_helper"

RSpec.describe "Setup, cleanup and multiplayer turns" do
  let(:game) { Magic::Game.new(enforce_priority: true) }
  let(:p1) { player("A") }
  let(:p2) { player("B") }
  let(:p3) { player("C") }

  def player(name)
    Magic::Player.new(name: name).tap do |p|
      15.times { p.library.add(Card("Forest", owner: p)) }
    end
  end

  it "uses the chosen starter, bottoms after a mulligan and skips only the opening draw" do
    p2.agent = Magic::Agent.new
    allow(p2.agent).to receive(:mulligan?).and_return(true, false)
    duel = Magic::Game.start!(players: [p1, p2], starting_player: p2, enforce_priority: true)
    expect(duel.priority_player).to be_nil
    expect(p2.hand.count).to eq(6)
    expect(p2.library.count).to eq(9)
    duel.current_turn.untap!
    duel.current_turn.upkeep!
    2.times { duel.pass_priority! }
    expect(duel.current_turn.step).to eq("first_main")
    expect(p2.hand.count).to eq(6)
    duel.next_turn
    duel.current_turn.untap!
    duel.current_turn.upkeep!
    2.times { duel.pass_priority! }
    expect(p1.hand.count).to eq(8)
  end

  it "keeps damage until the discard choice has finished, including across a save" do
    game.add_players(p1, p2)
    game.start!(starting_player: p1)
    bear = ResolvePermanent("Grizzly Bears", owner: p1)
    bear.take_damage(1)
    p1.draw!
    game.current_turn.end!
    game.current_turn.cleanup!
    expect(bear.damage).to eq(1)
    restored = Marshal.load(Marshal.dump(game))
    restored.resolve_choice!(card: restored.players.first.hand.first)
    expect(restored.battlefield.first.damage).to eq(0)
    expect(restored.priority_player).to be_nil
  end

  it "repeats cleanup after a discard puts a draw on the stack" do
    game.add_players(p1, p2)
    game.start!(starting_player: p1)
    p1.draw!
    discarded = p1.hand.first
    draw = double(name: "Draw")
    allow(draw).to receive(:resolve!) { p1.draw! }
    allow(discarded).to receive(:move_to_graveyard!).and_wrap_original do |move|
      move.call
      game.stack.add(draw)
    end
    game.current_turn.end!
    game.current_turn.cleanup!
    game.resolve_choice!(card: discarded)
    expect(game.priority_player).to eq(p1)
    4.times { game.pass_priority! }
    expect(game.choices.last).to be_a(Magic::Choice::Discard)
    game.resolve_choice!(card: p1.hand.first)
    expect(game.priority_player).to be_nil
    expect(p1.hand.count).to eq(7)
  end

  it "opens priority after a cleanup death without triggers" do
    game.add_players(p1, p2)
    game.start!(starting_player: p1)
    bear = ResolvePermanent("Grizzly Bears", owner: p1)
    bear.modify_toughness(1)
    bear.modify_toughness(-2, until_eot: false)
    game.current_turn.end!
    game.current_turn.cleanup!
    expect(game.battlefield).not_to include(bear)
    expect(game.priority_player).to eq(p1)
    2.times { game.pass_priority! }
    expect(game.priority_player).to be_nil
  end

  it "keeps a dying replacement source for simultaneous departures" do
    game.add_players(p1, p2)
    game.start!(starting_player: p1)
    stone = ResolvePermanent("Stone of Erech", owner: p1)
    bear = ResolvePermanent("Grizzly Bears", owner: p2)
    stone.become_creature!(power: 1, toughness: 1)
    stone.take_damage(1)
    bear.take_damage(2)
    game.tick!
    expect(p1.graveyard).to include(stone.card)
    expect(game.exile).to include(bear.card)
  end

  it "continues a departed player's turn, removes owned objects and returns borrowed ones" do
    game.add_players(p1, p2, p3)
    p1.agent = Magic::Agent.new
    allow(p1.agent).to receive(:mulligan?).and_return(true, false)
    game.start!(starting_player: p1)
    expect(p1.hand.count).to eq(7)
    game.current_turn.untap!
    game.current_turn.upkeep!
    3.times { game.pass_priority! }
    expect(p1.hand.count).to eq(8)
    owned = ResolvePermanent("Grizzly Bears", owner: p1)
    borrowed = ResolvePermanent("Grizzly Bears", owner: p2)
    borrowed.gain_control_until_eot!(p1)
    borrowed.remember_until_turn_of!(:protected, p1)
    game.stack.add(Struct.new(:controller).new(p1))
    game.take_additional_turn(player: p1)
    p1.lose!
    expect(game.current_turn.active_player).to be_nil
    expect(game.players).to eq([p2, p3])
    expect(game.battlefield).not_to include(owned)
    expect(p1.hand).to be_empty
    expect(borrowed.controller).to eq(p2)
    expect(game.stack).to be_empty
    expect(game.priority_player).to eq(p2)
    2.times { game.pass_priority! }
    expect(game.current_turn.step).to eq("first_main")
    expect(game.priority_player).to eq(p2)
    expect(borrowed.state[:protected]).to be(true)
    expect(game.next_turn.active_player).to eq(p2)
    expect(borrowed.state).not_to have_key(:protected)
    expect(2.times.map { game.next_turn.active_player }).to eq([p3, p2])
  end
end

RSpec.describe "Combat priority and requirements" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }

  def pass_round
    2.times { game.pass_priority! }
  end

  def attack(*creatures)
    skip_to_combat!
    pass_round
    creatures.each { p1.declare_attacker(attacker: _1, target: p2) }
    expect(game.priority_player).to be_nil
    expect(current_turn.attacks).to be_empty
    expect(creatures.none?(&:tapped?)).to be(true)
    current_turn.finish_declarations!
    expect(game.priority_player).to eq(p1)
    pass_round
    expect(current_turn.declaration_player).to eq(p2)
  end

  it "offers priority between damage steps and remembers the step across a save" do
    ace = ResolvePermanent("Fencing Ace", owner: p1)
    attack(ace)
    current_turn.finish_declarations!
    pass_round
    expect(p2.life).to eq(19)
    restored = Marshal.load(Marshal.dump(game))
    2.times { restored.pass_priority! }
    expect(restored.players.last.life).to eq(18)
    ace.destroy!
    pass_round
    expect(p2.life).to eq(19)
    expect(current_turn.step).to eq("combat_damage")
    pass_round
    expect(current_turn.step).to eq("end_of_combat")
  end

  it "prices the final defenders together and never forces an optional attack cost" do
    opponent = Magic::Player.new(name: "C")
    game.add_player(opponent)
    a, b = Array.new(2) { ResolvePermanent("Grizzly Bears", owner: p1) }
    allow(a).to receive(:must_attack?).and_return(true)
    tax = Class.new(Magic::StaticAbility) do
      def attack_tax_for(_attacker, target) = target == controller ? 1 : 0
    end
    source = ResolvePermanent("Grizzly Bears", owner: p2)
    allow(source).to receive(:static_abilities).and_return([tax.new(source: source)])
    skip_to_combat!
    3.times { game.pass_priority! }
    p1.add_mana(green: 1)
    p1.declare_attacker(attacker: a, target: opponent)
    [a, b].each { p1.declare_attacker(attacker: _1, target: p2) }
    expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
    expect(p1.mana_pool).to eq(green: 1)
    expect(a).not_to be_tapped
    current_turn.reset_declarations!
    opponent.lose!
    expect { current_turn.finish_declarations! }.not_to raise_error
  end

  it "locks attack costs before mana abilities and reverses a failed payment" do
    forest = ResolvePermanent("Forest")
    attacker = ResolvePermanent("Grizzly Bears")
    source = ResolvePermanent("Grizzly Bears", owner: p2)
    tax = Class.new(Magic::StaticAbility) do
      def attack_tax_for(_attacker, _target) = 2
    end
    allow(source).to receive(:static_abilities).and_return([tax.new(source: source)])
    skip_to_combat!
    pass_round
    p1.declare_attacker(attacker: attacker, target: p2)
    p1.activate_ability(ability: forest.activated_abilities.first)
    expect(forest).to be_tapped
    allow(source).to receive(:static_abilities).and_return([])
    expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
    expect(forest).not_to be_tapped
    expect(p1.mana_pool[:green]).to eq(0)
    expect(attacker).not_to be_tapped
  end

  it "allows a lone attack requirement to yield to an attack restriction" do
    bear = ResolvePermanent("Grizzly Bears", owner: p1)
    allow(bear).to receive_messages(must_attack?: true, cant_attack_alone?: true)
    skip_to_combat!
    pass_round
    expect { current_turn.combat.validate_attackers!(p1) }.not_to raise_error
    ResolvePermanent("Grizzly Bears", owner: p1)
    expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalAttack)
  end

  it "allows no block against menace with one blocker and requires both when available" do
    bear = ResolvePermanent("Grizzly Bears", owner: p1)
    allow(bear).to receive_messages(must_be_blocked?: true, menace?: true)
    first = ResolvePermanent("Grizzly Bears", owner: p2)
    attack(bear)
    expect { current_turn.proposal.validate_blocks! }.not_to raise_error
    second = ResolvePermanent("Grizzly Bears", owner: p2)
    expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalBlock)
    p2.declare_blocker(blocker: first, attacker: bear)
    expect { current_turn.finish_declarations! }.to raise_error(Magic::Game::CombatPhase::IllegalBlock)
    expect(current_turn.blocking?(first)).to be(false)
    p2.declare_blocker(blocker: second, attacker: bear)
    current_turn.finish_declarations!
    expect(current_turn.blocking?(first)).to be(true)
  end

  it "lets a multi-blocker concentrate its damage and has one normal damage step" do
    a, b = Array.new(2) { ResolvePermanent("Grizzly Bears", owner: p1) }
    blocker = ResolvePermanent("Grizzly Bears", owner: p2)
    allow(blocker).to receive(:maximum_attackers_blocked).and_return(2)
    attack(a, b)
    [a, b].each { p2.declare_blocker(blocker: blocker, attacker: _1) }
    current_turn.finish_declarations!
    current_turn.assign_blocker_damage(blocker, b => 2)
    pass_round
    expect(game.battlefield).to include(a)
    expect(game.battlefield).not_to include(b)
    pass_round
    expect(current_turn.step).to eq("end_of_combat")
  end
end
