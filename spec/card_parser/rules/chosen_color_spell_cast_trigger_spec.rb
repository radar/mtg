# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"Whenever you cast a spell of the chosen color, you gain 1 life.\" (Diamond Mare)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Mare {2}\nArtifact Creature — Horse\nAs ~ enters, choose a color.\nWhenever you cast a spell of the chosen color, you gain 1 life.\n1/3\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    ResolvePermanent("Parsed Mare", owner: p1)
    game.resolve_choice!(color: :red)
  end

  it "gains 1 life when you cast a spell of the chosen color" do
    p1.add_mana(red: 1)
    p1.cast(card: Card("Shock", owner: p1)) { |a| a.pay_mana(red: 1).targeting(p2) }
    game.settle!

    expect(p1.life).to eq(21)
  end

  it "does nothing for a spell of another color" do
    p1.add_mana(green: 2)
    p1.cast(card: Card("Grizzly Bears", owner: p1)) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.settle!

    expect(p1.life).to eq(20)
  end

  it "does nothing when an opponent casts a spell of the chosen color" do
    p2.add_mana(red: 1)
    p2.cast(card: Card("Shock", owner: p2)) { |a| a.pay_mana(red: 1).targeting(p2) }
    game.settle!

    expect(p1.life).to eq(20)
  end
end
