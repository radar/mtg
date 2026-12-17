# frozen_string_literal: true

require "spec_helper"

RSpec.describe "each player sacrifices a nontoken creature" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Marauder {2}{B}\nCreature — Human\n#{line}\n2/2\n"))
  end

  it "includes the controller and filters tokens" do
    source = source_for("When ~ enters, each player sacrifices a nontoken creature of their choice.")
    expect(source).to include("players: game.turn_order")
    expect(source).to include(".nontoken")
  end

  it "still limits 'each opponent' to opponents" do
    source = source_for("When ~ enters, each opponent sacrifices a creature of their choice.")
    expect(source).to include("players: game.opponents(controller)")
    expect(source).not_to include(".nontoken")
  end
end
