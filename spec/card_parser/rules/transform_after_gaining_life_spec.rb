# frozen_string_literal: true

require "spec_helper"

RSpec.describe "At the beginning of each of your postcombat main phases, if you gained 3 or more life this turn, exile ~, then return him to the battlefield transformed under his owner's control." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Neophyte {1}{W}{B}
      Legendary Creature — Vampire
      At the beginning of each of your postcombat main phases, if you gained 3 or more life this turn, exile ~, then return him to the battlefield transformed under his owner's control.
      3/3
      ----
      Parsed Neonate
      Color Indicator: White, Black
      Legendary Creature — Vampire
      4/4
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedNeophyte)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:neophyte) { ResolvePermanent("Parsed Neophyte", owner: p1) }

  def second_main!
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    current_turn.end_of_combat!
    current_turn.second_main!
    game.settle!
  end

  def names = p1.creatures.map(&:name)

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "transforms after gaining 3 or more life" do
    p1.gain_life(3)
    game.settle!
    second_main!

    expect(names).to eq(["Parsed Neonate"])
  end

  it "stays put after gaining less than 3 life" do
    p1.gain_life(2)
    game.settle!
    second_main!

    expect(names).to eq(["Parsed Neophyte"])
  end
end
