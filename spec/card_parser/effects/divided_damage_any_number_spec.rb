# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "−4: ~ deals 8 damage divided as you choose among any number of target creatures and/or planeswalkers." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Flameshaper {5}{R}{R}\nLegendary Planeswalker — Chandra\n" \
      "−4: ~ deals 8 damage divided as you choose among any number of target creatures and/or planeswalkers.\n" \
      "Loyalty: 6\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Flameshaper", owner: p1)) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "divides the damage among creatures and planeswalkers, paying 4 loyalty" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    dreadmaw = ResolvePermanent("Colossal Dreadmaw", owner: p2)
    other = ResolvePermanent("Parsed Flameshaper", owner: p2)

    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0]) do
      _1.targeting(bears, dreadmaw, other, distribution: { bears => 2, dreadmaw => 3, other => 3 })
    end
    expect(walker.loyalty).to eq(2)
    game.stack.resolve!
    game.settle!

    expect(bears.zone).to be_nil
    expect(dreadmaw.damage).to eq(3)
    expect(other.loyalty).to eq(3)
  end

  it "may put all the damage on one creature" do
    dreadmaw = ResolvePermanent("Colossal Dreadmaw", owner: p2)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0]) { _1.targeting(dreadmaw) }
    game.stack.resolve!
    game.settle!

    expect(dreadmaw.zone).to be_nil
  end

  it "only offers creatures and planeswalkers" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    forest = ResolvePermanent("Forest", owner: p2)
    choices = walker.loyalty_abilities[0].target_choices
    expect(choices).to include(bears, walker)
    expect(choices).not_to include(forest, p2)
  end
end
