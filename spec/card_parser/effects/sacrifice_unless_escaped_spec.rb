# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"When ~ enters, sacrifice it unless it escaped\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Escaper {R}{R}\nCreature — Elemental\nWhen ~ enters, sacrifice it unless it escaped.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEscaper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "sacrifices it when cast normally" do
    go_to_main_phase!
    card = Card("Parsed Escaper", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 2)
    p1.cast(card:) { |a| a.pay_mana(red: 2) }
    game.stack.resolve!
    game.settle!
    game.stack.resolve! until game.stack.empty?

    expect(p1.creatures.map(&:name)).not_to include("Parsed Escaper")
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Escaper")
  end
end
