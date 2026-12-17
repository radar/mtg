# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Commander rules 903.6–10" do
  let(:game) { Magic::Game.new(format: :commander) }
  let(:p1) { Magic::Player.new }
  let(:p2) { Magic::Player.new }
  let(:leader) { p1.commander }

  before do
    game.add_players(p1, p2)
    [p1, p2].each do |player|
      player.add_commander(Card("Lathril, Blade Of The Elves", owner: player))
      player.library.add(player.commander)
      14.times { player.library.add(Card("Forest", owner: player)) }
    end
    game.start!(starting_player: p1, shuffle: false)
    game.current_turn.untap!
    game.current_turn.upkeep!
    game.current_turn.draw!
  end

  def cast_leader
    p1.add_mana(green: 3, black: 1)
    p1.cast(card: leader) { _1.pay_mana(green: 1, black: 1, generic: { green: 2 }) }
    game.stack.resolve!
    game.battlefield.creatures.first
  end

  it "removes commanders before the opening draw and starts at 40" do
    expect(game.command_zone.to_a).to contain_exactly(leader, p2.commander)
    expect(p1.library.count).to eq(7)
    expect(p1.hand.count).to eq(7)
    expect([p1.life, p2.starting_life]).to eq([40, 40])
  end

  it "charges only for previous casts of this card from the command zone" do
    cast_leader.destroy!
    game.check_state_based_actions!
    expect(leader.zone).to equal(game.command_zone)
    expect(Magic::Actions::Cast.new(game: game, player: p1, card: leader).mana_cost.balance[:generic]).to eq(4)
    expect(p2.commander_tax(p2.commander)).to eq(0)
  end

  it "lets the owner decline once per graveyard or exile entry" do
    p1.agent = Magic::Agent.new
    expect(p1.agent).to receive(:return_commander?).twice.and_return(false, true)
    cast_leader.destroy!
    2.times { game.check_state_based_actions! }
    expect(leader.zone).to equal(p1.graveyard)
    leader.move_zone!(to: game.exile)
    game.check_state_based_actions!
    expect(leader.zone).to equal(game.command_zone)
  end

  it "replaces a return to hand immediately" do
    cast_leader.return_to_hand
    expect(leader.zone).to equal(game.command_zone)
    expect(p1.hand).not_to include(leader)
  end

  it "can decline a hand replacement and cast from hand without increasing the tax" do
    p1.agent = Magic::Agent.new
    expect(p1.agent).to receive(:return_commander?).with(game, leader, p1.hand).and_return(false)
    cast_leader.return_to_hand
    expect(leader.zone).to equal(p1.hand)
    cast_leader.destroy!
    expect(p1.commander_tax(leader)).to eq(2)
  end

  it "replaces a library move before the commander enters the library" do
    leader.move_zone!(to: game.exile)
    leader.move_zone!(to: p1.library)
    expect(leader.zone).to equal(game.command_zone)
    expect(p1.library).not_to include(leader)
  end

  it "requires both the nonmana alternative and the commander tax" do
    cast_leader.destroy!
    game.check_state_based_actions!
    allow(leader).to receive(:alternative_cost).and_return(Magic::Costs::SacrificeCreatureAlternativeCost.new(color: :green))
    bear = ResolvePermanent("Grizzly Bears")
    p1.add_mana(green: 2)
    expect do
      p1.cast_as(:alternative, card: leader) { _1.pay_mana(generic: { green: 2 }) }
    end.to raise_error(ArgumentError, /unpaid/)
    p1.cast_as(:alternative, card: leader) { _1.pay_cost(bear).pay_mana(generic: { green: 2 }) }
    expect(bear.card.zone).to equal(p1.graveyard)
    expect(p1.mana_pool[:green]).to eq(0)
  end

  it "charges the tax even after a counter and supports a paid recast" do
    p1.add_mana(green: 3, black: 1)
    spell = p1.cast(card: leader) { _1.pay_mana(green: 1, black: 1, generic: { green: 2 }) }
    game.stack.counter!(spell)
    game.check_state_based_actions!
    expect(leader.zone).to equal(game.command_zone)
    p1.add_mana(green: 5, black: 1)
    p1.cast(card: leader) { _1.pay_mana(green: 1, black: 1, generic: { green: 4 }) }
    expect(p1.commander_tax(leader)).to eq(4)
    expect(leader.mana_value).to eq(4)
  end

  it "keeps ordinary battlefield abilities inactive in the command zone" do
    expect(game.command_zone.by_name(leader.name)).to include(leader)
    expect(game.event_listeners).not_to include(leader)
  end

  it "keeps commander status through control changes and excludes tokens sharing the same card" do
    source = cast_leader
    source.controller = p2
    copy = Magic::Permanent.token_copy(game: game, card: leader, owner: p1)
    expect(p1.controls_commander?).to be(false)
    expect(p2.controls_commander?).to be(true)
    Magic::Effects::DealCombatDamage.new(source: copy, target: p2, damage: 3).resolve!
    expect(p2.commander_damage[leader]).to eq(0)
    Magic::Effects::DealCombatDamage.new(source: source, target: p1, damage: 3).resolve!
    expect(p1.commander_damage[leader]).to eq(3)
  end

  it "attributes merged damage to a commander underneath and splits a hand replacement" do
    bear = ResolvePermanent("Grizzly Bears")
    leader.move_to_hand!
    bear.merge_under!(leader)
    expect(bear).to be_commander
    Magic::Effects::DealCombatDamage.new(source: bear, target: p2, damage: 2).resolve!
    expect(p2.commander_damage[leader]).to eq(2)
    bear.return_to_hand
    expect(leader.zone).to equal(game.command_zone)
    expect(bear.card.zone).to equal(p1.hand)
  end

  it "recognizes either member of a meld pair and separates them on death" do
    other = Card("Grizzly Bears")
    leader.move_zone!(to: game.exile)
    other.move_zone!(to: game.exile)
    expect(Magic::Permanent.meld(other, leader)).to be_nil
    allow(other).to receive(:meld_partner).and_return(leader.name)
    allow(leader).to receive(:meld_partner).and_return(other.name)
    allow(other).to receive(:meld_face).and_return(Card("Large Bear"))
    combined = Magic::Permanent.meld(other, leader)
    expect(combined.name).to eq("Large Bear")
    expect(combined).to be_commander
    combined.destroy!
    game.check_state_based_actions!
    expect(leader.zone).to equal(game.command_zone)
    expect(other.zone).to equal(p1.graveyard)
  end

  it "counts only combat damage from the same commander and checks loss at 21" do
    source = cast_leader
    Magic::Effects::DealDamage.new(source: source, target: p2, damage: 1).resolve!
    [20, 1].each do |damage|
      expect(p2).not_to be_lost
      Magic::Effects::DealCombatDamage.new(source: source, target: p2, damage: damage).resolve!
      game.check_state_based_actions!
    end
    expect(p2.life).to eq(18)
    expect(p2).to be_lost
  end
end
