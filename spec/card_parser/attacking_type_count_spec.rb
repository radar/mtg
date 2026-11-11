# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "\"Whenever ~ attacks, you gain 1 life for each attacking Elf you control.\" (Dwynen, Gilt-Leaf Daen)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Daen {2}{G}{G}\nLegendary Creature — Elf Warrior\nReach\nOther Elf creatures you control get +1/+1.\n" \
      "Whenever ~ attacks, you gain 1 life for each attacking Elf you control.\n3/4\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:daen) { ResolvePermanent("Parsed Daen", owner: p1) }
  let!(:elf) { ResolvePermanent("Llanowar Elves", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def attack_with(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
  end

  it "gains 1 life for each attacking Elf, itself included" do
    attack_with(daen, elf, bears)
    expect(p1.life).to eq(22)
  end

  it "doesn't count Elves that stay home" do
    attack_with(daen, bears)
    expect(p1.life).to eq(21)
  end
end
