# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks for the first time each turn, untap all creatures you control. After this phase, there is an additional combat phase." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Aurelia {2}{R}{R}{W}{W}\nLegendary Creature — Angel\nFlying, haste\n" \
      "Whenever Parsed Aurelia attacks for the first time each turn, untap all creatures you control. " \
      "After this phase, there is an additional combat phase.\n3/4\n"
  end

  before { load_card(text) }

  let!(:aurelia) { ResolvePermanent("Parsed Aurelia", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def attack_with(*attackers)
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "untaps your creatures and adds one extra combat, only the first time" do
    skip_to_combat!
    attack_with(aurelia, bears)
    expect(aurelia).not_to be_tapped
    expect(bears).not_to be_tapped
    expect(current_turn.additional_combat_pending?).to be true

    go_to_combat_damage!
    current_turn.end_of_combat!
    current_turn.second_main!
    expect(current_turn).to be_beginning_of_combat
    expect(p2.life).to eq(15)

    attack_with(aurelia, bears)
    expect(aurelia).to be_tapped
    expect(current_turn.additional_combat_pending?).to be false
  end

  it "doesn't trigger when only another creature attacks" do
    skip_to_combat!
    attack_with(bears)
    expect(bears).to be_tapped
    expect(current_turn.additional_combat_pending?).to be false
  end
end
