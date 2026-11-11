# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever you attack with three or more creatures, put a +1/+1 counter on target creature you control." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Armasaur {4}{W}\nCreature — Dinosaur\nVigilance\n" \
      "Whenever you attack with three or more creatures, put a +1/+1 counter on target creature you control.\n4/4\n"
  end

  before { load_card(text) }

  let!(:guide) { ResolvePermanent("Parsed Armasaur", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:ogre) { ResolvePermanent("Onakke Ogre", owner: p1) }

  def attack_with(*attackers)
    go_to_main_phase!
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a counter on the target with three attackers" do
    attack_with(guide, bears, ogre)
    game.resolve_choice!(target: bears)
    expect(bears.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
  end

  it "does nothing with two attackers" do
    attack_with(guide, bears)
    expect(game.choices).to be_empty
    expect(p1.creatures.sum { _1.counters.of_type(Magic::Counters::Plus1Plus1).count }).to eq(0)
  end
end
