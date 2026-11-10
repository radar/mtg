# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed '{T}, Blight 1: Discard a card. If you do, draw a card.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Glutton {1}{B}\nCreature — Goblin\n{T}, Blight 1: Discard a card. If you do, draw a card.\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:glutton) { ResolvePermanent("Parsed Glutton", owner: p1) }

  def activate
    p1.activate_ability(ability: glutton.activated_abilities.first) { _1.pay_blight(glutton) }
    game.stack.resolve!
    game.settle!
  end

  it "draws a card after discarding one" do
    hand_size = p1.hand.count
    activate
    expect(game.choices).not_to be_empty
    game.resolve_choice!(card: p1.hand.first)
    game.settle!

    expect(p1.graveyard.count).to eq(1)
    expect(p1.hand.count).to eq(hand_size)
  end

  it "does not draw when the discard is skipped" do
    hand_size = p1.hand.count
    activate
    game.skip_choice!
    game.settle!

    expect(p1.hand.count).to eq(hand_size)
  end
end
