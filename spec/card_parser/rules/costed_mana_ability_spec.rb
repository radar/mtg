# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::CostedManaAbility do
  it "parses a filter-land ability" do
    rule = described_class.parse("{1}, {T}: Add {B}{G}.")
    expect(rule.class_source("ManaAbility"))
      .to eq("class ManaAbility < Magic::ManaAbility\n  costs \"{1}, {T}\"\n  def mana_produced = { black: 1, green: 1 }\nend\n")
  end

  it "parses a sacrifice-self cost with a choice of colours" do
    rule = described_class.parse("{T}, Sacrifice ~: Add one mana of any color.")
    expect(rule.class_source("ManaAbility"))
      .to eq("class ManaAbility < Magic::ManaAbility\n  costs \"{T}, Sacrifice {this}\"\n  choices :all\nend\n")
  end

  it "parses a mana cost alone paying for different mana" do
    expect(described_class.parse("{R}: Add {B}.").mana).to eq({ black: 1 })
    expect(described_class.parse("{2}, {T}: Add {B} or {G}.").colors).to eq(%i[black green])
  end

  it "parses a damage tail and once each turn" do
    expect(described_class.parse("{1}, {T}: Add {R}{G}. ~ deals 1 damage to you.").damage).to eq(1)
    expect(described_class.parse("{1}: Add {B}. Activate only once each turn.").once_each_turn).to be(true)
  end

  it "leaves a bare tap cost to the TapForMana rules" do
    expect(described_class.parse("{T}: Add {G}.")).to be_nil
  end

  it "parses a 'Spend this mana only to cast' restriction, including on a bare tap" do
    rule = described_class.parse("{T}: Add {G}. Spend this mana only to cast a creature spell.")
    expect(rule.class_source("ManaAbility")).to include("def mana_restriction = ManaRestriction::CreatureSpells.new")
    rule = described_class.parse("{2}, {T}: Add {R}{R}. Spend this mana only to cast an instant or sorcery spell.")
    expect(rule.restriction).to eq("InstantOrSorcerySpell")
  end

  describe "a parsed Treasure-like artifact" do
    include_context "two player game"

    before do
      unless Magic::Cards.const_defined?(:ParsedGemEngine)
        text = "Parsed Gem Engine {1}\nArtifact\n{1}, {T}: Add {B}{G}.\n"
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
    end

    let!(:engine) { ResolvePermanent("Parsed Gem Engine", owner: p1) }

    it "pays its extra cost and adds both colours" do
      p1.add_mana(red: 1)
      p1.activate_ability(ability: engine.activated_abilities.first) { |a| a.pay_mana(generic: { red: 1 }) }
      game.settle!

      expect(p1.mana_pool[:black]).to eq(1)
      expect(p1.mana_pool[:green]).to eq(1)
    end
  end
end
