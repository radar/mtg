# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Enchanted land is the chosen color.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Dye Growth {1}{G}\nEnchantment — Aura\nEnchant land\nAs ~ enters, choose a color.\nEnchanted land is the chosen color.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDyeGrowth)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:forest) { ResolvePermanent("Forest", owner: p1) }

  def enchant(land)
    card = Card("Parsed Dye Growth", owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 2)
    p1.cast(card:) { _1.pay_mana(generic: { green: 1 }, green: 1).targeting(land) }
    game.stack.resolve!
    game.resolve_choice!(color: :blue)
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes the enchanted land the chosen color" do
    enchant(forest)

    expect(forest.colors).to eq([:blue])
  end

  it "leaves other lands alone" do
    other = ResolvePermanent("Forest", owner: p1)
    enchant(forest)

    expect(other.colors).to be_empty
  end
end
