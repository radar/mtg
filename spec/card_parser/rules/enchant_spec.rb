# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::Enchant do
  it "parses what the aura can enchant" do
    expect(described_class.parse("Enchant creature")).to eq(described_class.new("Creature", false))
    expect(described_class.parse("Enchant land")).to eq(described_class.new("Land", false))
    expect(described_class.parse("Enchant creature you control")).to eq(described_class.new("Creature", true))
  end

  it "renders player, permanent, planeswalker and artifact-or-creature auras" do
    expect(described_class.parse("Enchant player").body_source).to include("enchant :player", "game.players")
    expect(described_class.parse("Enchant permanent").body_source).to include("enchant :permanent", "battlefield.permanents")
    expect(described_class.parse("Enchant planeswalker").body_source).to include('enchant "Planeswalker"', "battlefield.planeswalkers")
    expect(described_class.parse("Enchant artifact or creature").body_source).to include("battlefield.artifacts + battlefield.creatures")
  end

  it "generates a working Aura that enchants a player" do
    text = "Parsed Player Curse {1}{B}\nEnchantment — Aura Curse\nEnchant player\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "ignores other lines" do
    expect(described_class.parse("Enchanted creature gets +1/+1.")).to be_nil
  end

  it "renders the enchant restriction and target choices" do
    source = described_class.new("Land", false).body_source
    expect(source).to include('enchant "Land"', "battlefield.lands")
  end
end
