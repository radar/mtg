# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Each opponent loses X life. You gain life equal to the life lost this way." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Exsanguinate {X}{B}{B}\nSorcery\nEach opponent loses X life. You gain life equal to the life lost this way.\n"
  end
  let!(:card_class) { load_card(text) }

  before { go_to_main_phase! }

  def cast_with_x(x)
    card = Card("Parsed Exsanguinate", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 2 + x)
    p1.cast(card:, value_for_x: x) { |a| a.pay_mana(x: { black: x }, black: 2) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "drains each opponent for X" do
    cast_with_x(3)

    expect(p2.life).to eq(17)
    expect(p1.life).to eq(23)
  end

  it "gains nothing when X is 0" do
    cast_with_x(0)

    expect(p2.life).to eq(20)
    expect(p1.life).to eq(20)
  end
end
