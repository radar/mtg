# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, each creature target opponent controls loses all abilities, becomes a Coward in addition to its other types, and has base power and toughness 1/1." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Colossus {5}{W}{W}
      Creature — Giant Warrior
      When ~ enters, each creature target opponent controls loses all abilities, becomes a Coward in addition to its other types, and has base power and toughness 1/1.
      7/7
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  it "shrinks and strips each of the opponent's creatures, for good" do
    flyer = ResolvePermanent("Shinestriker", owner: p2)
    courser = ResolvePermanent("Courser Of Kruphix", owner: p2)
    ResolvePermanent("Parsed Colossus", owner: p1)
    game.settle!
    game.resolve_choice!(target: p2) if game.choices.any?
    current_turn.end!
    current_turn.cleanup!
    game.tick!

    [flyer, courser].each do |creature|
      expect([creature.power, creature.toughness]).to eq([1, 1])
      expect(creature.type?("Coward")).to be(true)
    end
    expect(flyer).not_to be_flying
    expect(flyer.type?("Elemental")).to be(true)
  end

  it "leaves your own creatures alone" do
    mine = ResolvePermanent("Courser Of Kruphix", owner: p1)
    ResolvePermanent("Parsed Colossus", owner: p1)
    game.settle!
    game.resolve_choice!(target: p2) if game.choices.any?
    game.tick!

    expect(mine.power).to eq(2)
  end
end
