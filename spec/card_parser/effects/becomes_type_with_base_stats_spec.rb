# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{G/W}: ~ becomes a Kithkin Scout with base power and toughness 2/3.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Kithkin Figure {G/W}\nCreature — Kithkin\n{G/W}: ~ becomes a Kithkin Scout with base power and toughness 2/3.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedKithkinFigure)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:figure) { ResolvePermanent("Parsed Kithkin Figure", owner: p1) }

  def activate
    p1.add_mana(green: 1)
    p1.activate_ability(ability: figure.activated_abilities.first) { _1.pay_mana(green: 1) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "starts as a 1/1" do
    expect([figure.power, figure.toughness]).to eq([1, 1])
  end

  it "becomes a 2/3 Kithkin Scout" do
    activate

    expect([figure.power, figure.toughness]).to eq([2, 3])
    expect(figure.types).to include(Magic::Types::Creatures["Scout"], Magic::Types::Creatures["Kithkin"])
  end

  it "lasts past end of turn" do
    activate
    current_turn.end!
    current_turn.cleanup!

    expect([figure.power, figure.toughness]).to eq([2, 3])
  end
end
