# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{1}{G/W}{G/W}: If ~ is a Scout, it becomes a Kithkin Soldier with base power and toughness 4/5.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Kithkin Leveler {G/W}\nCreature — Kithkin\n{G/W}: ~ becomes a Kithkin Scout with base power and toughness 2/3.\n{1}{G/W}{G/W}: If ~ is a Scout, it becomes a Kithkin Soldier with base power and toughness 4/5.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedKithkinLeveler)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:leveler) { ResolvePermanent("Parsed Kithkin Leveler", owner: p1) }

  def activate(index, mana)
    p1.add_mana(green: mana)
    p1.activate_ability(ability: leveler.activated_abilities[index]) do |a|
      mana == 1 ? a.pay_mana(green: 1) : a.pay_mana(generic: { green: 1 }, green: 2)
    end
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "does nothing when it is not a Scout" do
    activate(1, 3)

    expect([leveler.power, leveler.toughness]).to eq([1, 1])
  end

  it "becomes a 4/5 Kithkin Soldier when it is a Scout" do
    activate(0, 1)
    activate(1, 3)

    expect([leveler.power, leveler.toughness]).to eq([4, 5])
    expect(leveler.types).to include(Magic::Types::Creatures["Soldier"])
    expect(leveler.types).not_to include(Magic::Types::Creatures["Scout"])
  end
end
