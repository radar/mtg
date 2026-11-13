# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::GrantDiesReturn do
  include CardParserHelpers
  include_context "two player game"

  let(:malice) do
    "Parsed Undying Malice {B}\nInstant\n" \
      "Until end of turn, target creature gains \"When ~ dies, return it to the battlefield tapped under its owner's control with a +1/+1 counter on it.\"\n"
  end

  let(:fake) do
    "Parsed Fake Your Own Death {1}{B}\nInstant\n" \
      "Until end of turn, target creature gets +2/+0 and gains \"When ~ dies, return it to the battlefield tapped under its owner's control and you create a Treasure token.\"\n"
  end

  before do
    load_card(malice) unless Magic::Cards.const_defined?(:ParsedUndyingMalice)
    load_card(fake) unless Magic::Cards.const_defined?(:ParsedFakeYourOwnDeath)
  end

  def cast!(name, target)
    card = Card(name, owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(black: 2)
    p1.cast(card:) do |action|
      card.mana_value == 1 ? action.pay_mana(black: 1) : action.pay_mana(generic: { black: 1 }, black: 1)
      action.targeting(target)
    end
    game.stack.resolve!
    game.settle!
  end

  def kill!(permanent)
    permanent.destroy!
    game.settle!
  end

  def bears(player) = player.creatures.select { _1.name == "Grizzly Bears" }
  def treasures(player) = player.permanents.select { _1.name == "Treasure" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(malice)).to be_supported
    expect(Magic::CardParser::Coverage.check(fake)).to be_supported
  end

  context "Undying Malice" do
    it "returns the creature tapped with a +1/+1 counter when it dies this turn" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      cast!("Parsed Undying Malice", bear)
      kill!(bear)

      returned = bears(p1).first
      expect(returned).not_to be_nil
      expect(returned).not_to eq(bear)
      expect(returned.tapped?).to be(true)
      expect(returned.power).to eq(3)
      expect(p1.graveyard.cards.map(&:name)).not_to include("Grizzly Bears")
    end

    it "returns an opponent's creature under its owner's control" do
      bear = ResolvePermanent("Grizzly Bears", owner: p2)
      cast!("Parsed Undying Malice", bear)
      kill!(bear)

      expect(bears(p2).size).to eq(1)
      expect(bears(p1)).to be_empty
    end

    it "does nothing once the turn is over" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      cast!("Parsed Undying Malice", bear)
      current_turn.end!
      current_turn.cleanup!
      game.next_turn
      kill!(bear)

      expect(bears(p1)).to be_empty
      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    end

    context "the granted trigger uses the stack" do
      let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }

      before do
        cast!("Parsed Undying Malice", bear)
        bear.destroy!
        game.check_state_based_actions!
      end

      def triggers = game.stack.select { _1.is_a?(Magic::Cards::ParsedUndyingMalice::GrantedDiesReturnTrigger) }

      it "goes on the stack when the creature dies, with the card still in the graveyard" do
        expect(triggers.size).to eq(1)
        expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
        expect(bears(p1)).to be_empty
      end

      it "doesn't return the creature if its card is exiled from the graveyard in response" do
        p1.graveyard.cards.find { _1.name == "Grizzly Bears" }.exile!
        game.settle!

        expect(game.stack).to be_empty
        expect(bears(p1)).to be_empty
        expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
      end

      it "returns it tapped with a +1/+1 counter when nothing responds" do
        game.settle!

        returned = bears(p1).first
        expect(returned).not_to be_nil
        expect(returned.tapped?).to be(true)
        expect(returned.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
        expect(p1.graveyard.cards.map(&:name)).not_to include("Grizzly Bears")
      end
    end

    context "with queue_triggers: false" do
      let(:game) { Magic::Game.new(queue_triggers: false) }

      it "still returns the creature tapped with a +1/+1 counter" do
        bear = ResolvePermanent("Grizzly Bears", owner: p1)
        cast!("Parsed Undying Malice", bear)
        kill!(bear)

        returned = bears(p1).first
        expect(returned).not_to be_nil
        expect(returned.tapped?).to be(true)
        expect(returned.power).to eq(3)
        expect(p1.graveyard.cards.map(&:name)).not_to include("Grizzly Bears")
      end
    end

    it "doesn't affect other creatures" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      other = ResolvePermanent("Grizzly Bears", owner: p1)
      cast!("Parsed Undying Malice", bear)
      kill!(other)

      expect(bears(p1)).to eq([bear])
    end
  end

  context "Fake Your Own Death" do
    it "pumps, and on death returns it tapped and its controller creates a Treasure" do
      bear = ResolvePermanent("Grizzly Bears", owner: p1)
      cast!("Parsed Fake Your Own Death", bear)
      expect(bear.power).to eq(4)
      expect(bear.toughness).to eq(2)

      kill!(bear)

      returned = bears(p1).first
      expect(returned.tapped?).to be(true)
      expect(returned.power).to eq(2)
      expect(treasures(p1).size).to eq(1)
    end

    it "gives the Treasure to the controller of the creature that died" do
      bear = ResolvePermanent("Grizzly Bears", owner: p2)
      cast!("Parsed Fake Your Own Death", bear)
      kill!(bear)

      expect(bears(p2).size).to eq(1)
      expect(treasures(p2).size).to eq(1)
      expect(treasures(p1)).to be_empty
    end
  end
end
