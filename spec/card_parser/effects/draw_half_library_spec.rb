# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Draw cards equal to half the number of cards in your library, rounded up." do
  include_context "two player game"

  let(:text) do
    "Parsed Half Draw {1}{U}\nSorcery\nDraw cards equal to half the number of cards in your library, rounded up.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHalfDraw)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Half Draw", owner: p1) }

  def cast_it
    p1.hand.add(card)
    p1.add_mana(blue: 2)
    p1.cast(card:) { |action| action.pay_mana(generic: { blue: 1 }, blue: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "draws half the library, rounded up" do
    library_size = p1.library.count
    hand_size = p1.hand.count
    cast_it

    expect(p1.hand.count).to eq(hand_size + (library_size / 2.0).ceil)
  end

  it "rounds an odd library up" do
    p1.library.cards.pop until p1.library.count == 5
    hand_size = p1.hand.count
    cast_it

    expect(p1.hand.count).to eq(hand_size + 3)
  end
end
