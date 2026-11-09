# frozen_string_literal: true

require "spec_helper"

RSpec.describe "populate and 'a creature died this turn'" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Muster {2}{W}\nCreature — Human\n#{line}\n2/2\n"))
  end

  it "parses populate" do
    expect(source_for("When ~ enters, populate.")).to include("populate")
  end

  it "checks the turn history for an intervening-if" do
    source = source_for("At the beginning of your end step, if a creature died this turn, populate.")
    expect(source).to include("creature_died_this_turn?")
  end
end
