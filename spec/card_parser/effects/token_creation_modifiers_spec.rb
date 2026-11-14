# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "CardParser generated token creation modifiers" do
  include CardParserHelpers
  include_context "two player game"

  def tokens(name) = p1.creatures.select { _1.name == name }

  def attack_with(attacker)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  context "\"that are tapped and attacking\" (Hero of Bladehold)" do
    let!(:hero) do
      load_card("Parsed Hero {2}{W}{W}\nLegendary Creature — Human Knight\nWhenever ~ attacks, create two 1/1 white Soldier creature tokens that are tapped and attacking.\n3/4\n")
      ResolvePermanent("Parsed Hero", owner: p1)
    end

    it "creates tapped tokens attacking the defending player, which deal combat damage" do
      attack_with(hero)

      soldiers = tokens("Soldier")
      expect(soldiers.size).to eq(2)
      expect(soldiers).to all(be_tapped)
      expect(current_turn.attacks.select { soldiers.include?(_1.attacker) }.map(&:target)).to eq([p2, p2])

      expect { go_to_combat_damage! }.to change { p2.life }.by(-5)
    end

    it "doesn't fire \"whenever a creature you control attacks\" for the tokens, which were never declared" do
      load_card("Parsed Drummer {1}{W}\nCreature — Human\nWhenever a creature you control attacks, you gain 1 life.\n1/1\n")
      ResolvePermanent("Parsed Drummer", owner: p1)

      expect { attack_with(hero) }.to change { p1.life }.by(1)
      expect(tokens("Soldier").size).to eq(2)
    end
  end

  it "reads the singular \"that's tapped and attacking\" (Skyknight Vanguard)" do
    load_card("Parsed Skyknight {R}{W}\nCreature — Human Knight\nFlying\nWhenever ~ attacks, create a 1/1 white Soldier creature token that's tapped and attacking.\n1/2\n")
    skyknight = ResolvePermanent("Parsed Skyknight", owner: p1)
    attack_with(skyknight)

    expect(tokens("Soldier").size).to eq(1)
    expect { go_to_combat_damage! }.to change { p2.life }.by(-2)
  end

  context "X from the spell's cost" do
    before { go_to_main_phase! }

    it "creates X X/X tokens (Gelatinous Genesis)" do
      load_card("Parsed Genesis {X}{X}{G}\nSorcery\nCreate X X/X green Ooze creature tokens.\n")
      card = Card("Parsed Genesis", owner: p1)
      p1.hand.add(card)
      p1.add_mana(green: 7)
      p1.cast(card:, value_for_x: 3) { |a| a.pay_mana(x: { green: 6 }, green: 1) }
      game.stack.resolve!
      game.settle!

      oozes = tokens("Ooze")
      expect(oozes.size).to eq(3)
      expect(oozes.map { [_1.power, _1.toughness] }.uniq).to eq([[3, 3]])
    end

    it "creates X land creature tokens with a basic land type (Awaken the Woods)" do
      load_card("Parsed Woods {X}{G}{G}\nSorcery\nCreate X 1/1 green Forest Dryad land creature tokens.\n")
      card = Card("Parsed Woods", owner: p1)
      p1.hand.add(card)
      p1.add_mana(green: 4)
      p1.cast(card:, value_for_x: 2) { |a| a.pay_mana(x: { green: 2 }, green: 2) }
      game.stack.resolve!
      game.settle!

      dryads = tokens("Forest Dryad")
      expect(dryads.size).to eq(2)
      expect(dryads).to all(be_land)
      expect(dryads.map { [_1.power, _1.toughness] }.uniq).to eq([[1, 1]])
      expect(dryads.first.type?("Dryad")).to be(true)
      expect(dryads.first.type?("Forest")).to be(true)
    end
  end
end
