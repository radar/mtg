# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Players can't untap more than one nonbasic land during their untap steps.\"" do
  include_context "two player game"

  let(:text) { "Parsed Frost Moon {2}\nArtifact\nPlayers can't untap more than one nonbasic land during their untap steps.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedFrostMoon)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "untaps one nonbasic land and all basics" do
    ResolvePermanent("Parsed Frost Moon", owner: p1)
    towers = Array.new(3) { ResolvePermanent("Command Tower", owner: p1) }
    forests = Array.new(2) { ResolvePermanent("Forest", owner: p1) }
    (towers + forests).each(&:tap!)

    2.times do
      current_turn.end!
      current_turn.cleanup!
      game.next_turn
      current_turn.untap!
    end

    expect(towers.count(&:tapped?)).to eq(2)
    expect(forests).to all(be_untapped)
  end
end
