# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::AdditionalLoyaltyForSpellsCast do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Loyal Walker {1}{R}\nLegendary Planeswalker — Test\n" \
      "~ enters with an additional loyalty counter on him for each instant and sorcery spell you've cast this turn.\n" \
      "+1: Draw a card.\n" \
      "Loyalty: 2\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  def walker = Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Loyal Walker", owner: p1))

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters with only its printed loyalty when no spell was cast" do
    expect(walker.loyalty).to eq(2)
  end

  it "adds a counter for each instant cast this turn" do
    bolt = Card("Lightning Bolt", owner: p1)
    p1.hand.add(bolt)
    game.tick!
    p1.add_mana(red: 1)
    p1.cast(card: bolt) { |a| a.pay_mana(red: 1); a.targeting(p2) }
    game.stack.resolve!
    game.settle!

    expect(walker.loyalty).to eq(3)
  end
end
