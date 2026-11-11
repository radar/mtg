# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "−8: Create X 2/2 white Cat creature tokens, where X is your life total." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Pride Caller {1}{W}{W}\nLegendary Planeswalker — Ajani\n" \
      "+1: Put a +1/+1 counter on up to one target creature.\n" \
      "−3: Target creature gains flying and double strike until end of turn.\n" \
      "−8: Create X 2/2 white Cat creature tokens, where X is your life total.\nLoyalty: 4\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Pride Caller", owner: p1)) }

  def cats = p1.creatures.select { _1.name == "Cat" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates a Cat for each point of life, paying 8 loyalty" do
    walker.change_loyalty!(6)
    p1.lose_life(15)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[2])
    expect(walker.loyalty).to eq(2)
    game.stack.resolve!
    game.settle!

    expect(cats.size).to eq(5)
    expect(cats.first.power).to eq(2)
  end
end
