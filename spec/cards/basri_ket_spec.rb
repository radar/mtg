require 'spec_helper'

RSpec.describe Magic::Cards::BasriKet do
  include_context "two player game"
  before { go_to_main_phase! }

  let(:card) { Card("Basri Ket") }
  subject(:planeswalker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: card) }

  context "+1 triggered ability" do
    let(:ability) { planeswalker.loyalty_abilities.first }
    let!(:wood_elves) { ResolvePermanent("Wood Elves", owner: p1) }

    it "targets the wood elves" do
      p1.activate_loyalty_ability(ability: ability) do
        _1.targeting(wood_elves)
      end
      game.stack.resolve!
      game.tick!

      expect(planeswalker.loyalty).to eq(4)
      expect(wood_elves.power).to eq(2)
      expect(wood_elves.toughness).to eq(2)
      expect(wood_elves.indestructible?).to eq(true)
    end
  end

  context "-2 triggered ability" do
    let(:ability) { planeswalker.loyalty_abilities[1] }

    it "registers a turn trigger for PreliminaryAttackersDeclared" do
      p1.activate_loyalty_ability(ability: ability)
      game.stack.resolve!
      game.tick!

      expect(subject.loyalty).to eq(1)
      expect(subject.instance_variable_get(:@turn_triggers)).to include(
        Magic::Events::PreliminaryAttackersDeclared => [Magic::Cards::BasriKet::SoldierTokensTrigger]
      )
    end

    it "creates a tapped, attacking Soldier for each nontoken attacker" do
      bears = Array.new(2) { ResolvePermanent("Grizzly Bears", owner: p1) }
      token_bear = ResolvePermanent("Grizzly Bears", owner: p1, token: true)
      p1.activate_loyalty_ability(ability: ability)
      game.stack.resolve!

      skip_to_combat!
      current_turn.declare_attackers!
      [*bears, token_bear].each { p1.declare_attacker(attacker: _1, target: p2) }
      current_turn.attackers_declared!
      game.tick!

      soldiers = p1.creatures.select { _1.name == "Soldier" }
      expect(soldiers.size).to eq(2)
      expect(soldiers).to all(be_tapped)
      expect(soldiers.map { current_turn.combat.attacking?(_1) }).to all(be(true))
    end

    it "creates no Soldiers when only tokens attack" do
      token_bear = ResolvePermanent("Grizzly Bears", owner: p1, token: true)
      p1.activate_loyalty_ability(ability: ability)
      game.stack.resolve!

      skip_to_combat!
      current_turn.declare_attackers!
      p1.declare_attacker(attacker: token_bear, target: p2)
      current_turn.attackers_declared!
      game.tick!

      expect(p1.creatures.select { _1.name == "Soldier" }).to be_empty
    end
  end

  context "-6 triggered ability" do
    let(:ability) { planeswalker.loyalty_abilities[2] }

    it "emblem for creating white soldier creature tokens and putting counters on all creatures" do

      planeswalker.change_loyalty!(6)
      p1.activate_loyalty_ability(ability: ability)
      game.stack.resolve!
      game.tick!

      expect(game.emblems.count).to eq(1)
    end
  end
end
