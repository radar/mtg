# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Living weapon, Cascade, Ascend, Annihilator and Bestow" do
  def source(text) = Magic::CardGenerator.generate(Magic::CardParser.parse(text))

  it "generates a living weapon trigger for an Equipment" do
    src = source("Test Kite {W}\nArtifact — Equipment\nLiving weapon\nEquipped creature gets +1/+1.\nEquip {2}\n")
    expect(src).to include("LivingWeaponTrigger", "def etb_triggers")
  end

  it "generates a cast trigger for cascade" do
    src = source("Test Beast {5}{G}{G}\nCreature — Dinosaur\nCascade\n6/5\n")
    expect(src).to include("def cast_triggers = [TriggeredAbility::Cascade]")
  end

  it "understands ascend without generating anything" do
    expect(Magic::CardParser::Coverage.check("Test Cat {1}{W}\nCreature — Cat\nAscend\n2/2\n")).to be_supported
  end

  it "generates annihilator and bestow" do
    expect(source("Test Titan {7}\nCreature — Eldrazi\nAnnihilator 2\n6/6\n")).to include("Keywords::Annihilator.new(2)")
    expect(source("Test Elk {2}{G}\nEnchantment Creature — Elk\nBestow {1}{G}\n2/2\n")).to include("bestow Costs::Mana.new(")
  end
end
