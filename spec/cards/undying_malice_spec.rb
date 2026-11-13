# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Cards::UndyingMalice do
  include_context "two player game"

  def cast_malice!(target)
    card = Card("Undying Malice", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(black: 1)
    p1.cast(card:) do |action|
      action.pay_mana(black: 1)
      action.targeting(target)
    end
    game.stack.resolve!
    game.settle!
  end

  def bears(player) = player.creatures.select { _1.name == "Grizzly Bears" }
  def triggers = game.stack.select { _1.is_a?(described_class::GrantedDiesReturnTrigger) }

  def kill_and_check_sbas!(permanent)
    permanent.destroy!
    game.check_state_based_actions!
  end

  context "Until end of turn, target creature gains \"When this creature dies, return it to the battlefield tapped under its owner's control with a +1/+1 counter on it.\"" do
    it "puts the trigger on the stack when the target dies, then returns it tapped with a +1/+1 counter" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      cast_malice!(bear)
      kill_and_check_sbas!(bear)

      expect(triggers.size).to eq(1)
      expect(bears(p1)).to be_empty
      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")

      game.settle!

      returned = bears(p1).first
      expect(returned).not_to be_nil
      expect(returned).not_to eq(bear)
      expect(returned.tapped?).to be(true)
      expect(returned.controller).to eq(p1)
      expect(returned.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
      expect(returned.power).to eq(3)
      expect(returned.toughness).to eq(3)
      expect(p1.graveyard.cards.map(&:name)).not_to include("Grizzly Bears")
      entered = game.current_turn.events.select { _1.is_a?(Magic::Events::EnteredTheBattlefield) && _1.permanent == returned }
      expect(entered.map(&:from)).to eq([p1.graveyard])
    end

    it "returns it under its owner's control, not its controller's" do
      bear = ResolvePermanent("Grizzly Bears", owner: p2)
      bear.gain_control_until_eot!(p1)
      expect(bear.controller).to eq(p1)

      cast_malice!(bear)
      kill_and_check_sbas!(bear)
      game.settle!

      expect(bears(p2).size).to eq(1)
      expect(bears(p1)).to be_empty
    end

    it "doesn't return the creature if its card is exiled from the graveyard in response" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      cast_malice!(bear)
      kill_and_check_sbas!(bear)
      expect(triggers.size).to eq(1)

      p1.graveyard.cards.find { _1.name == "Grizzly Bears" }.exile!
      game.settle!

      expect(bears(p1)).to be_empty
      expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
    end

    it "doesn't return a creature that wasn't targeted" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      other = ResolvePermanent("Grizzly Bears", owner: p1)
      cast_malice!(bear)
      kill_and_check_sbas!(other)

      expect(triggers).to be_empty
      game.settle!

      expect(bears(p1)).to eq([bear])
      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    end

    it "ends at end of turn: the target dying on a later turn stays dead" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      cast_malice!(bear)
      current_turn.end!
      current_turn.cleanup!
      game.next_turn
      kill_and_check_sbas!(bear)

      expect(triggers).to be_empty
      game.settle!

      expect(bears(p1)).to be_empty
      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    end

    it "doesn't return a token" do
      token = ResolvePermanent("Grizzly Bears", owner: p1, token: true)
      cast_malice!(token)
      kill_and_check_sbas!(token)
      game.settle!

      expect(bears(p1)).to be_empty
    end
  end
end
