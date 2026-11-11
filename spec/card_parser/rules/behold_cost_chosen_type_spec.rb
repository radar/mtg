# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As an additional cost to cast ~, you may choose a creature type and behold two creatures of that type." do
  include_context "two player game"

  let(:text) do
    "Parsed Reunion Test {G}\nSorcery\n" \
      "As an additional cost to cast ~, you may choose a creature type and behold two creatures of that type.\n" \
      "You gain 1 life. If ~'s additional cost was paid, you gain 3 life.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedReunionTest)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }
  before { p1.add_mana(green: 1) }

  let(:spell) { Card("Parsed Reunion Test", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "casts normally without beholding" do
    p1.cast(card: spell) { |a| a.pay_mana(green: 1) }
    game.stack.resolve!

    expect(p1.life).to eq(21)
  end

  it "beholds two creatures of the chosen type, from the battlefield and the hand" do
    elf = ResolvePermanent("Llanowar Elves", owner: p1)
    other_elf = Card("Llanowar Elves", owner: p1)
    p1.hand.add(other_elf)

    p1.cast(card: spell) { |a| a.pay_mana(green: 1).pay_kicker(type: "Elf", cards: [elf, other_elf]) }
    expect(spell.kicker_cost.chosen_type).to eq("Elf")
    game.stack.resolve!

    expect(p1.life).to eq(24)
    expect(spell.kicker_cost).not_to be_paid
    expect(spell.kicker_cost.chosen_type).to be_nil
  end

  it "rejects creatures that are not of the chosen type" do
    elf = ResolvePermanent("Llanowar Elves", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)

    expect { p1.cast(card: spell) { |a| a.pay_mana(green: 1).pay_kicker(type: "Elf", cards: [elf, bears]) } }.to raise_error(/can't be beheld/)
  end

  it "requires exactly two creatures" do
    elf = ResolvePermanent("Llanowar Elves", owner: p1)

    expect { p1.cast(card: spell) { |a| a.pay_mana(green: 1).pay_kicker(type: "Elf", cards: [elf]) } }.to raise_error(/behold 2 creatures/)
  end
end
