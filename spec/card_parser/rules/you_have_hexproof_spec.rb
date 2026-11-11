# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::YouHaveHexproof do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Barricade {1}{W}\nArtifact Creature — Wall\nDefender\nYou have hexproof.\n0/4\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "stops the opponent's spells targeting its controller, until it leaves" do
    barricade = ResolvePermanent("Parsed Barricade", owner: p1)
    shock = Card("Shock", owner: p2)
    own_shock = Card("Shock", owner: p1)

    expect(p1.can_be_targeted_by?(shock)).to be(false)
    expect(p1.can_be_targeted_by?(own_shock)).to be(true)
    expect(p2.can_be_targeted_by?(own_shock)).to be(true)

    barricade.destroy!
    game.settle!

    expect(p1.can_be_targeted_by?(shock)).to be(true)
  end
end
