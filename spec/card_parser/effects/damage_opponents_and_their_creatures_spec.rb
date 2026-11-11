# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed '~ deals X damage to each opponent and each creature they control.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Immolation {3}{R}{R}\nSorcery\n" \
      "As an additional cost to cast ~, blight X. X can't be greater than the greatest toughness among creatures you control.\n" \
      "~ deals X damage to each opponent and each creature they control.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Courser Of Kruphix", owner: p1) } # 2/4

  it "deals the blighted X to each opponent and their creatures, not to yours" do
    theirs = ResolvePermanent("Courser Of Kruphix", owner: p2)
    card = Card("Parsed Immolation", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(red: 5)
    p1.cast(card:) { _1.pay_mana(generic: { red: 3 }, red: 2).pay_blight_x(mine, 3) }
    game.stack.resolve!
    game.settle!

    expect(p2.life).to eq(17)
    expect(theirs.damage).to eq(3)
    expect(p1.life).to eq(20)
    expect(mine.damage).to eq(0)
  end
end
