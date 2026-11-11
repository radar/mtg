# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever equipped creature deals combat damage to a player, create a Treasure token." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Goldvein Pick {2}\nArtifact — Equipment\nEquipped creature gets +1/+1.\n" \
      "Whenever equipped creature deals combat damage to a player, create a Treasure token.\nEquip {1}\n"
  end

  before { load_card(text) }

  let!(:pick) { ResolvePermanent("Parsed Goldvein Pick", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other_bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def treasures = p1.permanents.select { _1.name == "Treasure" }

  def attack_with(attacker)
    go_to_main_phase!
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
    go_to_combat_damage!
    game.settle!
  end

  before do
    pick.attach_to!(bears)
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates a Treasure when the equipped creature deals combat damage to a player" do
    attack_with(bears)
    expect(p2.life).to eq(17)
    expect(treasures.size).to eq(1)
  end

  it "creates nothing when another creature deals the damage" do
    attack_with(other_bears)
    expect(p2.life).to eq(18)
    expect(treasures).to be_empty
  end
end
