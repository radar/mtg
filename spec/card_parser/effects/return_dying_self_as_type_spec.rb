# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ dies, if it wasn't a Demon, return it to the battlefield under its owner's control with two +1/+1 counters on it. It's a Demon in addition to its other types." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Infernal Vessel {2}{B}\nCreature — Human Cleric\n" \
      "When this creature dies, if it wasn't a Demon, return it to the battlefield under its owner's control with two +1/+1 counters on it. " \
      "It's a Demon in addition to its other types.\n2/1\n"
  end

  before { load_card(text) }

  let!(:vessel) { ResolvePermanent("Parsed Infernal Vessel", owner: p1) }

  def returned = p1.creatures.find { _1.name == "Parsed Infernal Vessel" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns as a Demon with two +1/+1 counters, and stays dead the second time" do
    vessel.destroy!
    game.settle!

    expect(returned).not_to be_nil
    expect(returned.type?("Demon")).to be(true)
    expect(returned.type?("Human")).to be(true)
    expect(returned.power).to eq(4)
    expect(returned.toughness).to eq(3)

    returned.destroy!
    game.settle!
    expect(returned).to be_nil
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Infernal Vessel")
  end
end
