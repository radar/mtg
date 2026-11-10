# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile target nonland permanent. You may cast that card for as long as it remains exiled ..." do
  include_context "two player game"

  let(:text) do
    "Parsed Appropriation {2}{W}{B}\nInstant\n" \
      "Exile target nonland permanent. You may cast that card for as long as it remains exiled, and you may spend colorless mana as though it were mana of any color to cast that spell.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedAppropriation)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Appropriation", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the permanent and lets its caster cast it from exile with any mana" do
    p1.hand.add(card)
    p1.add_mana(white: 1, black: 1, colorless: 2)
    p1.cast(card:) do |action|
      action.targeting(bears)
      action.pay_mana(generic: { colorless: 2 }, white: 1, black: 1)
    end
    game.stack.resolve!
    game.settle!

    exiled = game.exile.cards.find { _1.name == "Grizzly Bears" }
    expect(exiled).not_to be_nil

    go_to_main_phase!
    p1.add_mana(colorless: 2)
    p1.cast(card: exiled) { |action| action.pay_mana(generic: { colorless: 1 }, colorless: 1) }
    game.stack.resolve!
    game.settle!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end
end
