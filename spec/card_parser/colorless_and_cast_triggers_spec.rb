# frozen_string_literal: true

require "spec_helper"

RSpec.describe "colorless references and combined cast triggers" do
  def source_for(*lines)
    text = "Test Thing {5}\nCreature — Eldrazi\n#{lines.join("\n")}\n4/4\n"
    Magic::CardGenerator.generate(Magic::CardParser.parse(text))
  end

  it "counts colorless permanents you control" do
    expect(source_for("When you cast ~, you gain 1 life for each colorless permanent you control."))
      .to include("controller.permanents.count(&:colorless?)")
  end

  it "triggers on another colorless creature entering" do
    source = source_for("Whenever another colorless creature you control enters, ~ deals 1 damage to each opponent.")
    expect(source).to include("event.permanent.colorless?")
  end

  it "buffs other colorless creatures you control" do
    expect(source_for("Other colorless creatures you control get +1/+1."))
      .to include("source.controller.creatures.select(&:colorless?) - [source]")
  end

  it "puts counters on each colorless creature you control" do
    expect(source_for("Whenever ~ attacks, put a +1/+1 counter on each colorless creature you control."))
      .to include(".select(&:colorless?)")
  end

  it "splits 'When you cast ~ and whenever ~ attacks' into a cast trigger and an attack trigger" do
    source = source_for("When you cast ~ and whenever ~ attacks, put a +1/+1 counter on each colorless creature you control.")
    expect(source).to include("cast_triggers")
    expect(source).to include("FinalAttackersDeclared")
  end

  it "splits 'When you cast ~ and when ~ dies' into a cast trigger and a death trigger" do
    source = source_for('When you cast ~ and when ~ dies, create a 0/1 colorless Eldrazi Spawn creature token with "Sacrifice this token: Add {C}."')
    expect(source).to include("cast_triggers")
    expect(source).to include("death_triggers")
  end
end
