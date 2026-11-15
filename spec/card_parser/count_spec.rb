# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Count do
  it "counts your permanents with a named collection for card types" do
    expect(described_class.parse("Equipment you control")).to eq("controller.equipment.count")
    expect(described_class.parse("creature you control")).to eq("controller.creatures.count")
    expect(described_class.parse("artifact you control")).to eq("controller.artifacts.count")
  end

  it "counts other types with by_type" do
    expect(described_class.parse("Elf you control")).to eq('controller.permanents.by_type("Elf").count')
  end

  it "counts Gates, the one land subtype the parser knows" do
    expect(described_class.parse("Gate you control")).to eq('controller.permanents.by_type("Gate").count')
  end

  it "leaves out whatever `this` names for \"other\"" do
    expect(described_class.parse("other Elf you control")).to eq('controller.permanents.by_type("Elf").except(source).count')
    expect(described_class.parse("other creature you control", this: "actor")).to eq("controller.creatures.except(actor).count")
  end

  it "counts cards in your hand and graveyard" do
    expect(described_class.parse("card in your hand")).to eq("controller.hand.count")
    expect(described_class.parse("card in your graveyard")).to eq("controller.graveyard.cards.count")
    expect(described_class.parse("creature card in your graveyard")).to eq("controller.graveyard.creatures.count")
    expect(described_class.parse("Elf card in your graveyard")).to eq('controller.graveyard.by_type("Elf").count')
  end

  it "reads \"the number of\" and plural cards" do
    expect(described_class.parse("the number of creature cards in your graveyard")).to eq("controller.graveyard.creatures.count")
    expect(described_class.parse("the number of creatures you control")).to eq("controller.creatures.count")
  end

  it "counts the counters on the object itself" do
    expect(described_class.parse("the number of counters on ~", this: "actor")).to eq("actor.counters.count")
  end

  it "counts counters of one type on the object itself" do
    expect(described_class.parse("+1/+1 counter on ~")).to eq("source.counters.of_type(Counters::Plus1Plus1).count")
    expect(described_class.parse("oil counter on it", this: "actor")).to eq("actor.counters.of_type(Counters::Oil).count")
  end

  it "counts opponents rather than assuming one" do
    expect(described_class.parse("opponent you have")).to eq("game.opponents(controller).count")
    expect(described_class.parse("the number of opponents you have")).to eq("game.opponents(controller).count")
  end

  it "doesn't count what it doesn't know" do
    expect(described_class.parse("experience counter you have")).to be_nil
    expect(described_class.parse("card in target player's graveyard")).to be_nil
  end
end
