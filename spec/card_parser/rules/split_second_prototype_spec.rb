# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::Keywords do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Thing {5}\nCreature — Myr\n#{line}\n4/4\n"))
  end

  it "parses split second as a keyword" do
    expect(source_for("Split second")).to include("keywords :split_second")
  end

  it "parses prototype into the prototype DSL call" do
    expect(source_for("Prototype {3}{R} — 2/2")).to include("prototype cost: { generic: 3, red: 1 }, power: 2, toughness: 2")
  end
end
