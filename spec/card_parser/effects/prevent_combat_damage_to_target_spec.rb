# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Put a +1/+1 counter on target creature. It gains flying until end of turn. Prevent all combat damage that would be dealt to it this turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Fleeting Flight {W}\nInstant\n" \
      "Put a +1/+1 counter on target creature. It gains flying until end of turn. " \
      "Prevent all combat damage that would be dealt to it this turn.\n"
  end

  before do
    load_card(text) unless Magic::Cards.const_defined?(:ParsedFleetingFlight)
    go_to_main_phase!
  end

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:angel) { ResolvePermanent("Serra Angel", owner: p2) }

  def cast!(target)
    card = Card("Parsed Fleeting Flight", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(white: 1)
    p1.cast(card:) { _1.pay_mana(white: 1).targeting(target) }
    game.stack.resolve!
    game.settle!
  end

  def attack_blocked_by_angel!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(bear, target: p2)
    game.settle!
    current_turn.attackers_declared!
    current_turn.declare_blocker(angel, attacker: bear)
    current_turn.combat_damage!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds a counter, grants flying and prevents combat damage to it" do
    cast!(bear)

    expect(bear.power).to eq(3)
    expect(bear.flying?).to be(true)

    attack_blocked_by_angel!

    expect(bear.damage).to eq(0)
    expect(p1.creatures).to include(bear)
    expect(angel.damage).to eq(3)
  end

  it "doesn't protect a creature it didn't target" do
    cast!(angel)
    attack_blocked_by_angel!

    expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "ends with the turn" do
    cast!(bear)
    game.next_turn

    expect(bear.combat_damage_to_prevented_this_turn?).to be(false)
  end
end
