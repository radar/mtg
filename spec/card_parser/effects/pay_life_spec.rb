# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::PayLife do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Skimmer {1}{U}\nCreature — Faerie\n" \
      "Whenever you cast a spell during an opponent's turn, you may pay 1 life. If you do, draw a card.\n1/1\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    ResolvePermanent("Parsed Skimmer", owner: p1)
    go_to_main_phase_for!(p2)
    p1.add_mana(blue: 1)
  end

  def cast_instant!
    p1.cast(card: Card("Opt", owner: p1)) { |a| a.pay_mana(blue: 1) }
    game.settle!
  end

  it "draws a card for 1 life when accepted" do
    hand = p1.hand.cards.count
    life = p1.life
    cast_instant!
    game.resolve_choice!
    game.settle!

    expect(p1.life).to eq(life - 1)
    expect(p1.hand.cards.count).to eq(hand + 1)
  end

  it "does nothing when declined" do
    life = p1.life
    cast_instant!
    game.skip_choice!
    game.settle!

    expect(p1.life).to eq(life)
  end
end
