# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "−8: You get an emblem with \"Creatures you control get +2/+2 and have vigilance, trample, and indestructible.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Emblem Reid {3}{G}{G}\nLegendary Planeswalker — Vivien\n" \
      "−8: You get an emblem with \"Creatures you control get +2/+2 and have vigilance, trample, and indestructible.\"\n" \
      "Loyalty: 5\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Emblem Reid", owner: p1)) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "buffs your creatures, now and later, but not the opponent's, paying 8 loyalty" do
    walker.change_loyalty!(4)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    expect(walker.loyalty).to eq(1)
    game.stack.resolve!
    game.settle!

    later = ResolvePermanent("Llanowar Elves", owner: p1)
    keywords = Magic::Cards::Keywords
    expect(bears.power).to eq(4)
    expect(bears.toughness).to eq(4)
    expect(bears.keywords).to include(keywords::VIGILANCE, keywords::TRAMPLE, keywords::INDESTRUCTIBLE)
    expect(later.power).to eq(3)
    expect(theirs.power).to eq(2)
    expect(theirs.keywords).not_to include(keywords::TRAMPLE)

    walker.destroy!
    game.settle!
    expect(bears.power).to eq(4)
  end
end
