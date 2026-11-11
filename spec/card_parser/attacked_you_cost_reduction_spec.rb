# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser '~ costs {2} less to cast if a creature is attacking you.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Test Swat {2}{U}{U}\nInstant\n~ costs {2} less to cast if a creature is attacking you.\nDraw a card.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  let(:card) { Card("Test Swat", owner: p1).tap { p1.hand.add(_1) } }

  it "costs full price when nothing attacks" do
    go_to_main_phase!

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(0)
  end

  it "costs {2} less while a creature attacks you" do
    go_to_main_phase_for!(p2)
    attacker = ResolvePermanent("Grizzly Bears", owner: p2)
    skip_to_combat!
    current_turn.declare_attackers!
    p2.declare_attacker(attacker:, target: p1)
    current_turn.attackers_declared!
    game.settle!

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(-2)
  end

  it "costs full price while a creature attacks someone else" do
    go_to_main_phase!
    attacker = ResolvePermanent("Grizzly Bears", owner: p1)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
    game.settle!

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(0)
  end
end
