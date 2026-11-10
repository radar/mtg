# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::CopyGraveyardCreaturesAsInsects do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Swarm Walker {1}{B}{G}\nLegendary Planeswalker — Grist\n" \
      "−6: For each creature card in your graveyard, create a token that's a copy of it, except it's a 1/1 black and green Insect.\n" \
      "Loyalty: 6\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Swarm Walker", owner: p1)) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes a 1/1 black and green Insect copy for each creature card in the graveyard" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    p1.graveyard.add(Card("Walking Corpse", owner: p1))
    p1.graveyard.add(Card("Lightning Bolt", owner: p1))
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    game.stack.resolve!
    game.settle!

    tokens = p1.creatures.select(&:token?)
    expect(tokens.size).to eq(2)
    expect(tokens.map(&:power)).to all(eq(1))
    expect(tokens.map(&:toughness)).to all(eq(1))
    expect(tokens.map(&:colors)).to all(contain_exactly(:black, :green))
    expect(tokens.map { _1.types.map(&:to_s) }).to all(include("Insect"))
  end
end
