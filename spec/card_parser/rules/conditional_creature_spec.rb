# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As long as ~ has eight or more +1/+1 counters on it, it's a 0/0 creature in addition to its other types and it has annihilator 2." do
  include_context "two player game"

  let(:text) do
    "Parsed Counter Idol {2}\nArtifact\nAs long as ~ has eight or more +1/+1 counters on it, it's a 0/0 creature in addition to its other types and it has annihilator 2.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCounterIdol)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:idol) { ResolvePermanent("Parsed Counter Idol", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is not a creature below eight counters" do
    idol.add_counter(Magic::Counters::Plus1Plus1, amount: 7)
    game.settle!
    expect(idol).not_to be_creature
  end

  it "is a creature with annihilator at eight counters, with the counters as its power" do
    idol.add_counter(Magic::Counters::Plus1Plus1, amount: 8)
    game.settle!
    expect(idol).to be_creature
    expect(idol).to be_artifact
    expect(idol.power).to eq(8)
    expect(idol.keywords.grep(Magic::Cards::Keywords::Annihilator).map(&:amount)).to eq([2])
  end
end
