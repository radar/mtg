# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'When ~ enters, if {W}{W} was spent to cast it, ...'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Catharsis {4}{W/R}{W/R}\nCreature — Elemental Incarnation\n" \
      "When ~ enters, if {W}{W} was spent to cast it, create two 1/1 green and white Kithkin creature tokens.\n4/4\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def kithkin = p1.creatures.select { _1.name == "Kithkin" }

  it "makes tokens when white mana paid" do
    card = Card("Parsed Catharsis", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(white: 6)
    p1.cast(card:) { _1.pay_mana(generic: { white: 4 }, white: 2) }
    game.stack.resolve!
    game.settle!

    expect(kithkin.count).to eq(2)
  end

  it "makes none when red mana paid" do
    card = Card("Parsed Catharsis", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(red: 6)
    p1.cast(card:) { _1.pay_mana(generic: { red: 4 }, red: 2) }
    game.stack.resolve!
    game.settle!

    expect(kithkin.count).to eq(0)
  end
end
