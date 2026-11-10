# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::EntersTappedUnlessControl do
  def source_for(condition)
    text = "Test Arena\nLand\n~ enters tapped unless #{condition}.\n{T}: Add {R}.\n"
    Magic::CardGenerator.generate(Magic::CardParser.parse(text))
  end

  it "writes enters_tapped? checking for the basic land type" do
    expect(source_for("you control a Mountain")).to include('def enters_tapped? = !(controller.permanents.by_any_type("Mountain").any?)')
  end

  {
    "you control an Island or a Swamp" => 'by_any_type("Island", "Swamp")',
    "you control a Mount or Vehicle" => 'by_any_type("Mount", "Vehicle")',
    "you control a basic land" => "controller.lands.basic_lands.any?",
    "you control a legendary creature" => "controller.creatures.any?(&:legendary?)",
    "you control two or more other lands" => "controller.lands.count >= 2",
    "you control two or fewer other lands" => "controller.lands.count <= 2",
    "you control two or more basic lands" => "controller.lands.basic_lands.count >= 2",
    "you control three or more other Swamps" => 'by_any_type("Swamp").count >= 3',
    "you have two or more opponents" => "game.opponents(controller).count >= 2",
    "a player has 13 or less life" => "player.life <= 13",
    "your opponents control eight or more lands" => ">= 8"
  }.each do |condition, expected|
    it "supports 'unless #{condition}'" do
      expect(source_for(condition)).to include(expected)
    end
  end

  describe "behaviour" do
    include_context "two player game"

    before do
      text = "Parsed Fewlands Test\nLand\n~ enters tapped unless you control two or fewer other lands.\n{T}: Add {R}.\n"
      unless Magic::Cards.const_defined?(:ParsedFewlandsTest)
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
      go_to_main_phase!
    end

    it "enters untapped with two other lands" do
      2.times { ResolvePermanent("Island") }
      land = ResolvePermanent("Parsed Fewlands Test")
      expect(land).not_to be_tapped
    end

    it "enters tapped with three other lands" do
      3.times { ResolvePermanent("Island") }
      land = ResolvePermanent("Parsed Fewlands Test")
      expect(land).to be_tapped
    end
  end
end
