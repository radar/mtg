# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::TokenThenMillDeathtouchIfBlack do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Insect Walker {1}{B}{G}\nLegendary Planeswalker — Grist\n" \
      "+1: Create a 1/1 black and green Insect creature token, then mill two cards. " \
      "Put a deathtouch counter on the token if a black card was milled this way.\n" \
      "Loyalty: 3\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Insect Walker", owner: p1)) }

  def activate!
    p1.library.add(Card("Grizzly Bears", owner: p1)) # the second milled card
    p1.library.add(top_card)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    game.stack.resolve!
    game.settle!
  end

  def insect = p1.creatures.find { _1.name == "Insect" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "when a black card is milled" do
    let(:top_card) { Card("Walking Corpse", owner: p1) }

    it "creates a 1/1 Insect, mills two, and gives it a deathtouch counter" do
      expect { activate! }.to change { p1.graveyard.count }.by(2)

      expect(insect.power).to eq(1)
      expect(insect.colors).to contain_exactly(:black, :green)
      expect(insect.counters.map(&:class)).to include(Magic::Counters::Deathtouch)
    end
  end

  context "when no black card is milled" do
    let(:top_card) { Card("Grizzly Bears", owner: p1) }

    it "leaves the Insect without a counter" do
      activate!

      expect(insect.counters.map(&:class)).not_to include(Magic::Counters::Deathtouch)
    end
  end
end
