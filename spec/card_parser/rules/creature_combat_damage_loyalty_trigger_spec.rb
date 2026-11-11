# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever a creature you control deals combat damage to a player, put a loyalty counter on ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Cunning Kaito {1}{U}{U}\nLegendary Planeswalker — Kaito\n" \
      "Whenever a creature you control deals combat damage to a player, put a loyalty counter on ~.\n" \
      "−2: Create a 2/1 blue Ninja creature token.\nLoyalty: 3\n"
  end

  before { load_card(text) }

  let!(:kaito) { ResolvePermanent("Parsed Cunning Kaito", owner: p1) }

  def attack_with(attacker)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds a loyalty for each of your creatures that deals combat damage to a player" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    attack_with(bears)
    go_to_combat_damage!
    game.settle!

    expect(p2.life).to eq(18)
    expect(kaito.loyalty).to eq(4)
  end

  it "does not trigger when the attacker is blocked" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    blocker = ResolvePermanent("Grizzly Bears", owner: p2)
    attack_with(bears)
    current_turn.declare_blocker(blocker, attacker: bears)
    go_to_combat_damage!
    game.settle!

    expect(kaito.loyalty).to eq(3)
  end

  it "ignores the opponent's creatures" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    game.notify!(Magic::Events::CombatDamageDealt.new(source: theirs, target: p1, damage: 2))
    game.settle!
    expect(kaito.loyalty).to eq(3)
  end
end
