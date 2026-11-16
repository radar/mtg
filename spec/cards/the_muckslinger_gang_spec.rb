# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Cards::TheMuckslingerGang do
  include_context "two player game"

  let!(:gang) { ResolvePermanent("The Muckslinger Gang", owner: p1) }

  it "is a 3/3 legendary Goblin Lizard Beast" do
    expect(gang.power).to eq(3)
    expect(gang.toughness).to eq(3)
    expect(gang).to be_legendary
  end

  context "each other creature you control" do
    let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:opponent_bear) { ResolvePermanent("Grizzly Bears", owner: p2) }

    before { game.tick! }

    it "gets +3/+3 while not attacking or blocking" do
      expect(bear.power).to eq(5)
      expect(bear.toughness).to eq(5)
    end

    it "does not buff the Gang itself or an opponent's creature" do
      expect(gang.power).to eq(3)
      expect(opponent_bear.power).to eq(2)
    end

    it "loses the bonus while attacking" do
      skip_to_combat!
      current_turn.declare_attackers!
      current_turn.declare_attacker(bear, target: p2)
      current_turn.attackers_declared!
      game.tick!

      expect(bear.power).to eq(2)
      expect(bear.toughness).to eq(2)
      expect(gang.power).to eq(3)
    end

    it "loses the bonus while blocking" do
      ResolvePermanent("The Muckslinger Gang", owner: p2)
      game.tick!
      expect(opponent_bear.power).to eq(5)

      skip_to_combat!
      current_turn.declare_attackers!
      current_turn.declare_attacker(bear, target: p2)
      current_turn.attackers_declared!
      current_turn.declare_blocker(opponent_bear, attacker: bear)
      game.tick!

      expect(opponent_bear.power).to eq(2)
    end
  end

  context "creature cards off the battlefield" do
    let(:card) { Card("Grizzly Bears", owner: p1) }

    it "gives creature cards you own in hand, graveyard and library +3/+3" do
      p1.hand.add(card)
      expect(card.power).to eq(5)
      expect(card.toughness).to eq(5)

      card.move_to_graveyard!
      expect(card.power).to eq(5)
    end

    it "does not affect an opponent's creature cards" do
      opponent_card = Card("Grizzly Bears", owner: p2)
      p2.hand.add(opponent_card)

      expect(opponent_card.power).to eq(2)
    end

    it "gives creature spells you control +3/+3" do
      go_to_main_phase!
      p1.hand.add(card)
      p1.add_mana(green: 2)
      p1.cast(card:) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }

      expect(card.zone).to be_stack
      expect(card.power).to eq(5)
    end
  end
end
