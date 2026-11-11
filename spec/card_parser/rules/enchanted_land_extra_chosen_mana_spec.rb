# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Whenever enchanted land is tapped for mana, its controller adds an additional one mana of the chosen color.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Mana Growth {1}{G}\nEnchantment — Aura\nEnchant land\nAs ~ enters, choose a color.\nWhenever enchanted land is tapped for mana, its controller adds an additional one mana of the chosen color.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedManaGrowth)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:forest) { ResolvePermanent("Forest", owner: p1) }

  def enchant(land)
    card = Card("Parsed Mana Growth", owner: p1)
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

  it "adds one mana of the chosen color when the enchanted land is tapped" do
    enchant(forest)
    forest.untap!
    p1.activate_ability(ability: forest.activated_abilities.first) { _1.choose(:green) }

    expect(p1.mana_pool[:green]).to eq(1)
    expect(p1.mana_pool[:blue]).to eq(1)
  end

  it "does nothing for other lands" do
    other = ResolvePermanent("Forest", owner: p1)
    enchant(forest)
    other.untap!
    p1.activate_ability(ability: other.activated_abilities.first) { _1.choose(:green) }

    expect(p1.mana_pool[:blue]).to eq(0)
  end
end
