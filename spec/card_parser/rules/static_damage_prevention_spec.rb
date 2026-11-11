# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::StaticDamagePrevention do
  include CardParserHelpers
  include_context "two player game"

  def attack_with_bear_blocked_by!(blocker)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(bear, target: p2)
    game.settle!
    current_turn.attackers_declared!
    current_turn.declare_blocker(blocker, attacker: bear)
    current_turn.combat_damage!
    game.settle!
  end

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }

  describe "combat damage dealt to and dealt by ~ (Fog Bank)" do
    # A 3/2 instead of Fog Bank's 0/2, so the damage it deals shows.
    let(:text) do
      "Parsed Fog Wall {1}{U}\nCreature — Wall\nDefender\nFlying\n" \
        "Prevent all combat damage that would be dealt to and dealt by ~.\n3/2\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    it "prevents the combat damage both ways" do
      wall = ResolvePermanent("Parsed Fog Wall", owner: p2)
      attack_with_bear_blocked_by!(wall)

      expect(wall.damage).to eq(0)
      expect(bear.damage).to eq(0)
    end

    it "doesn't prevent noncombat damage to it" do
      wall = ResolvePermanent("Parsed Fog Wall", owner: p2)
      bear.trigger_effect(:deal_damage, source: bear, target: wall, damage: 1)

      expect(wall.damage).to eq(1)
    end
  end

  describe "noncombat damage dealt to other creatures you control (Crystal Barricade)" do
    let(:text) do
      "Parsed Barricade Wall {1}{W}\nArtifact Creature — Wall\nDefender\n" \
        "Prevent all noncombat damage that would be dealt to other creatures you control.\n0/4\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    it "prevents noncombat damage to its controller's other creatures only, until it leaves" do
      barricade = ResolvePermanent("Parsed Barricade Wall", owner: p1)
      angel = ResolvePermanent("Serra Angel", owner: p2)

      [bear, barricade, angel].each { |creature| angel.trigger_effect(:deal_damage, source: angel, target: creature, damage: 1) }

      expect([bear.damage, barricade.damage, angel.damage]).to eq([0, 1, 1])

      barricade.destroy!
      game.settle!
      angel.trigger_effect(:deal_damage, source: angel, target: bear, damage: 1)

      expect(bear.damage).to eq(1)
    end

    it "doesn't prevent combat damage" do
      ResolvePermanent("Parsed Barricade Wall", owner: p1)
      angel = ResolvePermanent("Serra Angel", owner: p2)
      attack_with_bear_blocked_by!(angel)

      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    end
  end
end
