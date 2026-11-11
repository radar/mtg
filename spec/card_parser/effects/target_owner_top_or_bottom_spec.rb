# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Target creature's owner puts it on their choice of the top or bottom of their library." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Voyage {3}{U}\nInstant\n" \
      "Target creature's owner puts it on their choice of the top or bottom of their library.\nSurveil 1.\n"
  end
  let!(:card_class) { load_card(text) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast_it
    card = Card("Parsed Voyage", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 4)
    p1.cast(card:) { _1.pay_mana(blue: 1, generic: { blue: 3 }).targeting(bears) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the owner put it on top, then you surveil 1" do
    cast_it
    choice = game.choices.first
    expect(choice.chooser).to eq(p2)

    game.resolve_choice!(position: :top)

    expect(p2.creatures).to be_empty
    expect(p2.library.cards.first.name).to eq("Grizzly Bears")
    expect(game.choices.first).to be_a(Magic::Choice::Surveil)
  end

  it "lets the owner put it on the bottom" do
    cast_it
    game.resolve_choice!(position: :bottom)

    expect(p2.library.cards.last.name).to eq("Grizzly Bears")
  end
end
