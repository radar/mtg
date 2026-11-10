# frozen_string_literal: true

require "spec_helper"

RSpec.describe "undying" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedUndyingGhoul)
      text = "Parsed Undying Ghoul {1}{B}\nCreature — Zombie\nUndying\n2/2\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:ghoul) { ResolvePermanent("Parsed Undying Ghoul", owner: p1) }

  def ghouls = p1.creatures.select { _1.name == "Parsed Undying Ghoul" }

  it "returns with a +1/+1 counter the first time it dies" do
    ghoul.destroy!
    game.settle!

    expect(ghouls.size).to eq(1)
    expect(ghouls.first.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
  end

  it "stays dead when it dies with a +1/+1 counter" do
    ghoul.destroy!
    game.settle!
    ghouls.first.destroy!
    game.settle!

    expect(ghouls).to be_empty
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Undying Ghoul")
  end
end
