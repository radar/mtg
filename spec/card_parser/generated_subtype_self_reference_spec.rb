# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# "When this <own subtype> enters": a card calling itself by one of its own subtypes. Real cards say this
# Class / Case / Spacecraft / Siege / Vehicle (Wedgelight Rammer: "When this Spacecraft enters, create a 2/2
# colorless Robot artifact creature token."; Case of the Burning Masks: "When this Case enters, it deals 3
# damage to target creature an opponent controls."), but none of those generates yet: the generator
# refuses non-creature subtypes and battles, and the rest of each card ("Station", "To solve", "Level 2",
# "Crew N") is unparsed. These specs play the same lines on creatures that call themselves by their
# creature subtype, which goes through the same normalisation (`CardParser.self_reference`).
RSpec.describe "CardParser self-reference by subtype in play" do
  include CardParserHelpers
  include_context "two player game"

  it "creates the Robot token when this Construct enters" do
    load_card("Parsed Rammer {3}{W}\nArtifact Creature — Construct\nWhen this Construct enters, create a 2/2 colorless Robot artifact creature token.\n3/4\n")
    ResolvePermanent("Parsed Rammer", owner: p1)

    robot = p1.creatures.find { _1.name == "Robot" }
    expect(robot).not_to be_nil
    expect(robot.power).to eq(2)
  end

  it "has the card itself deal the damage (\"When this Wizard enters, it deals ...\")" do
    load_card("Parsed Masks {1}{R}{R}\nCreature — Human Wizard\nWhen this Wizard enters, it deals 3 damage to target creature an opponent controls.\n1/1\n")
    ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Parsed Masks", owner: p1)

    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end
end
