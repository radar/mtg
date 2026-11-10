# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Search for a card with mana value up to your devotion" do
  include_context "two player game"

  let(:text) do
    "Parsed Grim Tutor {3}{B}\nCreature — Horror\nWhen ~ enters, search your library for a card with mana value " \
      "less than or equal to your devotion to black, reveal it, put it into your hand, then shuffle. You lose 3 life.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedGrimTutor)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "only offers cards within devotion and costs 3 life" do
    big = Card("Terror Of The Peaks")
    small = Card("Island")
    p1.library.add(big)
    p1.library.add(small)
    ResolvePermanent("Parsed Grim Tutor", owner: p1)
    game.settle!

    choice = game.choices.first
    expect(choice.choices).to include(small)
    expect(choice.choices).not_to include(big)
    game.resolve_choice!(target: small)
    game.settle!

    expect(p1.hand.cards).to include(small)
    expect(p1.life).to eq(17)
  end
end
