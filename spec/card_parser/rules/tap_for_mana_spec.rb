# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::TapForMana do
  it "parses coloured mana" do
    expect(described_class.parse("{T}: Add {G}{G}{G}.")).to eq(described_class.new({ green: 3 }))
  end

  it "parses colourless mana" do
    expect(described_class.parse("{T}: Add {C}.")).to eq(described_class.new({ colorless: 1 }))
  end

  it "requires a condition for \"Activate only if\"" do
    rule = described_class.parse("{T}: Add {G}{G}{G}{G}. Activate only if you control a creature with power 4 or greater.")

    expect(rule.class_source("ManaAbility")).to include("def requirements_met? = super && (controller.creatures.any? { _1.power >= 4 })")
    expect(described_class.parse("{T}: Add {G}. Activate only if the moon is full.")).to be_nil
  end

  describe "\"for each\"" do
    include CardParserHelpers
    include_context "two player game"

    before { go_to_main_phase! }

    it "adds mana per matching permanent on the battlefield" do
      load_card(<<~TEXT)
        Test Titania {1}{G}{G}
        Creature — Elf Druid
        {T}: Add {G} for each Elf on the battlefield.
        1/1
      TEXT
      titania = ResolvePermanent("Test Titania", owner: p1)
      ResolvePermanent("Llanowar Elves", owner: p2)
      p1.activate_ability(ability: titania.activated_abilities.first)

      expect(p1.mana_pool[:green]).to eq(2)
    end
  end

  it "ignores other lines" do
    expect(described_class.parse("Flying")).to be_nil
  end

  it "renders a mana ability class" do
    expect(described_class.new({ green: 3 }).class_source("ManaAbility")).to include("add_mana(green: 3)")
  end
end
