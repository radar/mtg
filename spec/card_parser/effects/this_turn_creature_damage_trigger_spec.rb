# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "{2}{U}, Remove a counter from ~: Whenever a creature you control deals combat damage to a player or planeswalker this turn, draw a card." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Faerie Nuisance {1}{U}
      Creature — Faerie
      {2}{U}, Remove a counter from ~: Whenever a creature you control deals combat damage to a player or planeswalker this turn, draw a card.
      2/2
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def attack_with(creature)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(creature, target: p2)
    current_turn.attackers_declared!
    current_turn.combat_damage!
    game.settle!
  end

  it "draws a card when a creature you control deals combat damage to a player this turn" do
    nuisance = ResolvePermanent("Parsed Faerie Nuisance", owner: p1)
    nuisance.add_counter(Magic::Counters::Minus1Minus1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    p1.add_mana(blue: 3)
    p1.activate_ability(ability: nuisance.activated_abilities.first) { _1.pay_mana(generic: { blue: 2 }, blue: 1) }
    game.stack.resolve!
    hand = p1.hand.cards.size

    attack_with(bears)

    expect(p1.hand.cards.size).to eq(hand + 1)
  end

  it "does nothing if the ability was not activated" do
    ResolvePermanent("Parsed Faerie Nuisance", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    hand = p1.hand.cards.size

    attack_with(bears)

    expect(p1.hand.cards.size).to eq(hand)
  end
end
