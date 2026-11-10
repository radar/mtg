# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::GainControlBecomesVampire do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Vampire Lord {2}{B}\nLegendary Planeswalker — Sorin\n" \
      "−1: You gain 1 life.\n" \
      "−2: Gain control of target creature. It becomes a Vampire in addition to its other types. Put a lifelink " \
      "counter on it if you control a white permanent other than that creature or ~.\n" \
      "Loyalty: 6\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Vampire Lord", owner: p1)) }
  let(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def steal!
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[1]) { _1.targeting(bear) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "takes control and makes the creature a Vampire" do
    steal!

    expect(bear.controller).to eq(p1)
    expect(bear.types.map(&:to_s)).to include("Vampire")
  end

  it "adds no lifelink counter without another white permanent" do
    steal!

    expect(bear).not_to have_keyword(:lifelink)
  end

  it "adds a lifelink counter with another white permanent" do
    ResolvePermanent("Savannah Lions", owner: p1)
    steal!

    expect(bear).to have_keyword(:lifelink)
  end

  it "does not count the stolen creature itself as the white permanent" do
    white = ResolvePermanent("Savannah Lions", owner: p2)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[1]) { _1.targeting(white) }
    game.stack.resolve!
    game.settle!

    expect(white.controller).to eq(p1)
    expect(white).not_to have_keyword(:lifelink)
  end
end
