# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'The owner of target spell or creature puts it on their choice of the top or bottom of their library.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Swat {U}\nInstant\nThe owner of target spell or creature puts it on their choice of the top or bottom of their library.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast_swat
    card = Card("Parsed Swat", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 1)
    p1.cast(card:) { |a| a.pay_mana(blue: 1).targeting(bears) }
    game.stack.resolve!
  end

  it "lets the owner put a creature on top of their library" do
    cast_swat
    game.resolve_choice!(position: :top)

    expect(game.battlefield.cards).not_to include(bears)
    expect(p2.library.first).to eq(bears.card)
  end

  it "lets the owner put a creature on the bottom of their library" do
    cast_swat
    game.resolve_choice!(position: :bottom)

    expect(game.battlefield.cards).not_to include(bears)
    expect(p2.library.to_a.last).to eq(bears.card)
  end
end
