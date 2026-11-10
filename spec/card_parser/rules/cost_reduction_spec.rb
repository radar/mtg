# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::CostReduction do
  it "parses reductions for all spells, one type, a non-type, or two types" do
    expect(described_class.parse("Spells you cast cost {1} less to cast.")).to eq(described_class.new([], 1))
    expect(described_class.parse("Creature spells you cast cost {2} less to cast.")).to eq(described_class.new(["creature"], 2))
    expect(described_class.parse("Instant and sorcery spells you cast cost {1} less to cast.")).to eq(described_class.new(%w[instant sorcery], 1))
  end

  it "renders a ManaCostAdjustment for the matching spells" do
    source = described_class.new(%w[instant sorcery], 1).class_source("CostReduction")
    expect(source).to include("class CostReduction < Abilities::Static::ManaCostAdjustment", "adjustment: { generic: -1 }",
                              '(card.controller || card.owner) == source.controller && (card.type?("Instant") || card.type?("Sorcery"))')
    expect(described_class.new(["noncreature"], 1).class_source("X")).to include('!card.type?("Creature")')
    expect(described_class.new([], 1).class_source("X")).to include("== source.controller && (true)")
  end

  it "reduces by the source's power for 'where X is ~'s power'" do
    rule = described_class.parse("Aura and Equipment spells you cast cost {X} less to cast, where X is ~'s power.")
    expect(rule).to eq(described_class.new(%w[aura equipment], :power))
    expect(rule.class_source("CostReduction")).to include("def adjustment = { generic: -source.power }")
    expect(described_class.parse("Spells you cast cost {X} less to cast.")).to be_nil
  end

  it "limits a reduction to colorless spells with a minimum mana value" do
    rule = described_class.parse("Colorless spells you cast with mana value 7 or greater cost {1} less to cast.")
    expect(rule).to eq(described_class.new(["colorless"], 1, false, 7))
    expect(rule.class_source("CostReduction")).to include("(card.colorless?) && card.mana_value >= 7")
  end

  it "ignores other lines" do
    expect(described_class.parse("Spells your opponents cast cost {1} more to cast.")).to be_nil
  end
end
