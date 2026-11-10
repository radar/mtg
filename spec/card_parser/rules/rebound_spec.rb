# frozen_string_literal: true

require "spec_helper"

RSpec.describe "rebound keyword" do
  include_context "two player game"

  let(:text) do
    "Parsed Rebound Tonic {1}{W}\nSorcery\nYou gain 3 life.\nRebound (If you cast this spell from your hand, exile it as it resolves. At the beginning of your next upkeep, you may cast this card from exile without paying its mana cost.)\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedReboundTonic)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported and generates the rebound call" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    expect(Magic::CardGenerator.generate(Magic::CardParser.parse(text))).to match(/^\s*rebound$/)
  end

  it "exiles the spell as it resolves when cast from hand" do
    go_to_main_phase!
    card = Card("Parsed Rebound Tonic", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { white: 1 }, white: 1) }
    game.stack.resolve!
    game.settle!

    expect(p1.life).to eq(23)
    expect(game.exile.cards).to include(card)
  end
end
