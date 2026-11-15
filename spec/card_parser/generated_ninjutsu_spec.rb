# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated ninjutsu, in play" do
  include CardParserHelpers
  include_context "two player game"

  NINJA_OF_THE_DEEP_HOURS = "Ninja of the Deep Hours {3}{U}\nCreature — Human Ninja\nNinjutsu {1}{U}\n" \
                            "Whenever this creature deals combat damage to a player, you may draw a card.\n2/2\n"

  it "generates ninjutsu with its cost" do
    expect(generate(NINJA_OF_THE_DEEP_HOURS)).to include("ninjutsu Costs::Mana.new(generic: 1, blue: 1)")
  end

  it "leaves commander ninjutsu unparsed: there is no command zone to activate it from" do
    report = Magic::CardParser::Coverage.check("Yuriko, the Tiger's Shadow {1}{U}{B}\nLegendary Creature — Human Ninja\n" \
                                               "Commander ninjutsu {U}{B}\n1/3\n")
    expect(report.unsupported.map(&:text)).to eq(["Commander ninjutsu {U}{B}"])
  end

  context "Ninja of the Deep Hours" do
    before { load_card(NINJA_OF_THE_DEEP_HOURS) }

    let!(:ninja) { Card("Ninja Of The Deep Hours", owner: p1).tap { p1.hand.add(_1) } }
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

    def attack!
      skip_to_combat!
      current_turn.declare_attackers!
      current_turn.declare_attacker(bears, target: p2)
      current_turn.attackers_declared!
    end

    def ninjutsu!
      p1.add_mana(blue: 2)
      p1.ninjutsu(card: ninja, attacker: bears) { _1.pay_mana(generic: { blue: 1 }, blue: 1) }
    end

    it "returns the unblocked attacker and enters tapped and attacking the same player, then draws on combat damage" do
      attack!
      ninjutsu!
      expect(bears.card.zone).to be_hand
      game.stack.resolve!
      game.settle!

      entered = p1.creatures.find { _1.card == ninja }
      expect(entered).to be_tapped
      expect(current_turn.combat.attack_for_attacker(entered).target).to eq(p2)

      hand_size = p1.hand.cards.size
      go_to_combat_damage!
      game.settle!
      game.resolve_choice! if game.choices.any?
      game.settle!

      expect(p2.life).to eq(18)
      expect(p1.hand.cards.size).to eq(hand_size + 1)
    end

    it "can't be activated before blockers are declared" do
      skip_to_combat!
      current_turn.declare_attackers!
      current_turn.declare_attacker(bears, target: p2)

      expect { ninjutsu! }.to raise_error(Magic::IllegalAction)
      expect(ninja.zone).to be_hand
    end

    it "can't return a blocked attacker" do
      blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      attack!
      current_turn.declare_blocker(blocker, attacker: bears)

      expect { ninjutsu! }.to raise_error(Magic::IllegalAction)
      expect(bears.zone).to be_battlefield
    end

    it "can still be activated in the combat damage step, for an attacker that has dealt its damage" do
      attack!
      go_to_combat_damage!
      game.settle!
      expect(p2.life).to eq(18)

      ninjutsu!
      game.stack.resolve!
      game.settle!

      expect(bears.card.zone).to be_hand
      expect(p1.creatures.map(&:card)).to include(ninja)
      expect(p2.life).to eq(18)
    end
  end
end
