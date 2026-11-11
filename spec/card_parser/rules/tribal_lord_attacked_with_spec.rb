# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'As long as you attacked with three or more Merfolk this turn, Merfolk you control get +1/+0.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Navigator {2}{U}\nCreature — Merfolk\nAs long as you attacked with three or more Merfolk this turn, Merfolk you control get +1/+0.\n2/2\n"
  end
  let(:fish_text) { "Parsed Fish {U}\nCreature — Merfolk\n1/1\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card(fish_text)
    go_to_main_phase!
  end

  let!(:navigator) { ResolvePermanent("Parsed Navigator", owner: p1) }
  let!(:fish1) { ResolvePermanent("Parsed Fish", owner: p1) }
  let!(:fish2) { ResolvePermanent("Parsed Fish", owner: p1) }

  def attack_with(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
  end

  it "buffs every Merfolk, itself included, once three Merfolk attacked" do
    attack_with(navigator, fish1, fish2)

    expect(navigator.power).to eq(3)
    expect(fish1.power).to eq(2)
  end

  it "does nothing when only two Merfolk attacked" do
    attack_with(navigator, fish1)

    expect(navigator.power).to eq(2)
    expect(fish1.power).to eq(1)
  end

  it "does nothing before any attack" do
    expect(fish1.power).to eq(1)
  end
end
