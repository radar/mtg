# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::Equip do
  it "writes an energy equip cost for Equip—Pay {E}{E}" do
    text = "Test Blade {1}\nArtifact — Equipment\nEquip—Pay {E}{E}.\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("equip [Costs::PayEnergy.new(nil, amount: 2)]")
  end
end

RSpec.describe Magic::CardParser::EffectList do
  it "splits 'you gain 1 life and get {E}' into two effects" do
    text = "Test Thing {1}{W}\nCreature — Human\nWhenever another creature you control enters, you gain 1 life and get {E}.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("gain_energy 1")
  end
end
