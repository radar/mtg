# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Choose up to one target artifact or creature card in your graveyard. You get {E}{E}. Then you may pay an amount of {E} equal to that card's mana value. If you do, return it from your graveyard to the battlefield." do
  include_context "two player game"

  let(:text) do
    "Parsed Odd Awakening {W}\nSorcery\n" \
      "Choose up to one target artifact or creature card in your graveyard. You get {E}{E}. " \
      "Then you may pay an amount of {E} equal to that card's mana value. If you do, return it from your graveyard to the battlefield.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedOddAwakening)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    p1.add_counter("energy", amount: 1)
  end

  def cast_with(*targets)
    spell = Card("Parsed Odd Awakening")
    p1.hand.add(spell)
    p1.add_mana(white: 1)
    p1.cast(card: spell) do |a|
      a.pay_mana(white: 1)
      a.targeting(*targets)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gains energy and returns the card when the energy is paid" do
    bear = Card("Grizzly Bears").tap { p1.graveyard.add(_1) }
    cast_with(bear)
    game.resolve_choice!
    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
    expect(p1.energy).to eq(1)
    expect(bear.zone).not_to be_graveyard
  end

  it "keeps the card in the graveyard when the payment is declined" do
    bear = Card("Grizzly Bears").tap { p1.graveyard.add(_1) }
    cast_with(bear)
    game.skip_choice!
    expect(bear.zone).to be_graveyard
    expect(p1.energy).to eq(3)
  end
end
