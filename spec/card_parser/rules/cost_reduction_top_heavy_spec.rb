# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Each creature spell you cast with toughness greater than its power costs {1} less to cast.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Besieged {2}{G}\nCreature — Elf\nEach creature spell you cast with toughness greater than its power costs {1} less to cast.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBesieged)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Besieged", owner: p1)
  end

  def cast(name, &)
    card = Card(name, owner: p1)
    p1.hand.add(card)
    p1.cast(card:, &)
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes a creature with toughness greater than power cost {1} less" do
    p1.add_mana(white: 2)
    cast("Loxodon Wayfarer") { |a| a.pay_mana(generic: { white: 1 }, white: 1) }

    expect(p1.creatures.map(&:name)).to include("Loxodon Wayfarer")
  end

  it "does not reduce a creature whose toughness is not greater than its power" do
    p1.add_mana(green: 1)

    expect { cast("Grizzly Bears") { |a| a.pay_mana(green: 1) } }.to raise_error(StandardError)
  end
end
