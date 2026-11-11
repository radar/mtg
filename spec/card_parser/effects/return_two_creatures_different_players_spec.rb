# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Choose two target creatures controlled by different players. Return those creatures to their owners' hands.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Runaway {1}{U}\nInstant\nChoose two target creatures controlled by different players. Return those creatures to their owners' hands.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:also_mine) { ResolvePermanent("Wood Elves", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast(*targets)
    p1.add_mana(blue: 2)
    p1.cast(card: Card("Parsed Runaway", owner: p1)) do
      _1.pay_mana(blue: 1, generic: { blue: 1 })
      _1.targeting(*targets)
    end
    game.stack.resolve!
  end

  it "returns both creatures to their owners' hands" do
    cast(mine, theirs)
    expect(p1.hand.cards).to include(mine.card)
    expect(p2.hand.cards).to include(theirs.card)
  end

  it "rejects two creatures controlled by the same player" do
    expect { cast(mine, also_mine) }.to raise_error(Magic::Actions::Cast::InvalidTarget)
    expect(mine.zone).to be_battlefield
  end
end
