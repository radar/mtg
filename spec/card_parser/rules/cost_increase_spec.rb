# frozen_string_literal: true

require "spec_helper"

RSpec.describe "cost increases" do
  let(:source) do
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Tax {2}{W}\nEnchantment\nNoncreature spells cost {1} more to cast.\n"))
  end

  it "adds generic mana for every player's matching spells" do
    expect(source).to include("generic: 1", '!card.type?("Creature")')
    expect(source).not_to include("source.controller")
  end

  it "still reduces only your own spells" do
    reduction = Magic::CardParser::Rules::CostReduction.parse("Creature spells you cast cost {1} less to cast.")
    expect(reduction.tax).to be(false)
  end
end
