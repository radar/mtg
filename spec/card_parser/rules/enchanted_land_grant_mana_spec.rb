# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"Enchanted land has \"{T}: Add two mana of any one color.\"\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed New Horizons {2}{G}\nEnchantment — Aura\nEnchant land\n" \
      "When ~ enters, put a +1/+1 counter on target creature you control.\n" \
      "Enchanted land has \"{T}: Add two mana of any one color.\"\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:forest) { ResolvePermanent("Forest", owner: p1) }
  let!(:other_forest) { ResolvePermanent("Forest", owner: p1) }

  def enchant!(land)
    card = Card("Parsed New Horizons", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(green: 3)
    p1.cast(card:) { _1.pay_mana(generic: { green: 2 }, green: 1).targeting(land) }
    game.stack.resolve!
    game.tick!
    p1.permanents.find { _1.name == "Parsed New Horizons" }
  end

  def granted(land) = land.activated_abilities.select { _1.name.end_with?("AnyColorManaAbility") }

  it "gives only the enchanted land the ability, which adds two mana of one chosen color, until the Aura leaves" do
    aura = enchant!(forest)

    expect(granted(forest).size).to eq(1)
    expect(granted(other_forest)).to be_empty

    p1.activate_ability(ability: granted(forest).first) { _1.choose(:blue) }
    expect(p1.mana_pool[:blue]).to eq(2)

    aura.destroy!
    game.settle!

    expect(granted(forest)).to be_empty
  end
end
