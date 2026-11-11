# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Return two target creature cards that share a creature type from your graveyard to your hand." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Unburial {1}{B}
      Sorcery
      Return two target creature cards that share a creature type from your graveyard to your hand.
    TEXT
  end
  let(:card) { Card("Parsed Unburial", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }
  let(:other_bears) { Card("Grizzly Bears", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    p1.hand.add(card)
    go_to_main_phase!
    p1.add_mana(black: 2)
    [bears, other_bears].each { p1.graveyard.add(_1) }
  end

  def cast_targeting(*targets)
    p1.cast(card:) do |a|
      a.targeting(*targets)
      a.pay_mana(black: 1, generic: { black: 1 })
    end
    game.stack.resolve!
    game.settle!
  end

  it "returns two cards that share a type" do
    cast_targeting(bears, other_bears)

    expect(p1.hand.cards).to include(bears, other_bears)
  end

  it "rejects two cards with no creature type in common" do
    elf = Card("Llanowar Elves", owner: p1)
    p1.graveyard.add(elf)

    expect { cast_targeting(bears, elf) }.to raise_error(Magic::Actions::Cast::InvalidTarget)
  end
end
