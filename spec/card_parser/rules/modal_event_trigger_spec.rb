# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# "<event trigger>[, if <condition>], choose one[ that hasn't been chosen] —" plus bullets.
RSpec.describe "CardParser modal event triggers" do
  include CardParserHelpers
  include_context "two player game"

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  describe "At the beginning of your end step, if a creature died this turn, choose one —" do
    let(:text) do
      "Parsed Wardens {1}{B}{G}{G}\nCreature — Elf Warlock\n" \
        "Morbid — At the beginning of your end step, if a creature died this turn, choose one —\n" \
        "• You gain 2 life.\n• You draw a card and you lose 1 life.\n3/4\n"
    end

    before do
      load_card(text)
      ResolvePermanent("Parsed Wardens", owner: p1)
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "does nothing if no creature died" do
      end_step!
      expect(game.choices).to be_empty
      expect(p1.life).to eq(20)
    end

    context "after a creature died" do
      before do
        ResolvePermanent("Grizzly Bears", owner: p2).destroy!
        game.settle!
        end_step!
      end

      it "gains 2 life with the first mode" do
        game.resolve_choice!(mode: 0)
        expect(p1.life).to eq(22)
      end

      it "draws and loses 1 life with the second mode" do
        expect { game.resolve_choice!(mode: 1) }.to change { p1.hand.count }.by(1)
        expect(p1.life).to eq(19)
      end
    end

    it "does nothing in the opponent's end step" do
      ResolvePermanent("Grizzly Bears", owner: p2).destroy!
      game.settle!
      game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p2))
      game.settle!
      expect(game.choices).to be_empty
    end
  end

  describe "Whenever a land you control enters, choose one —" do
    let(:text) do
      "Parsed Retreat {3}{W}\nEnchantment\nLandfall — Whenever a land you control enters, choose one —\n" \
        "• Create a 2/2 white Cat Beast creature token.\n• You gain 3 life.\n"
    end

    before do
      load_card(text)
      ResolvePermanent("Parsed Retreat", owner: p1)
    end

    it "offers the modes for your land only" do
      ResolvePermanent("Forest", owner: p2)
      expect(game.choices).to be_empty

      ResolvePermanent("Forest", owner: p1)
      game.resolve_choice!(mode: 0)
      expect(p1.creatures.map(&:name)).to eq(["Cat Beast"])

      ResolvePermanent("Forest", owner: p1)
      game.resolve_choice!(mode: 1)
      expect(p1.life).to eq(23)
    end
  end

  describe "Whenever you cast a noncreature spell, choose one —" do
    let(:text) do
      "Parsed Kykar {2}{W}{U}\nLegendary Creature — Bird Wizard\nFlying\nWhenever you cast a noncreature spell, choose one —\n" \
        "• Draw a card.\n• Create a 1/1 white Spirit creature token with flying.\n3/4\n"
    end

    before do
      load_card(text)
      ResolvePermanent("Parsed Kykar", owner: p1)
      go_to_main_phase!
    end

    it "triggers on a noncreature spell" do
      p1.add_mana(red: 1)
      p1.cast(card: Card("Lightning Bolt", owner: p1)) { _1.pay_mana(red: 1).targeting(p2) }
      game.stack.resolve!
      game.resolve_choice!(mode: 1)
      expect(p1.creatures.map(&:name)).to include("Spirit")
    end

    it "does not trigger on a creature spell" do
      p1.add_mana(green: 2)
      p1.cast(card: Card("Grizzly Bears", owner: p1)) { _1.pay_mana(generic: { green: 1 }, green: 1) }
      game.stack.resolve!
      expect(game.choices).to be_empty
    end
  end

  describe "At the beginning of your upkeep, choose one that hasn't been chosen —" do
    let(:text) do
      "Parsed Pact {2}{B}{B}\nEnchantment\nAt the beginning of your upkeep, choose one that hasn't been chosen —\n" \
        "• ~ deals 4 damage to any target and you gain 4 life.\n• Target opponent discards two cards.\n" \
        "• Draw two cards.\n• You lose the game.\n"
    end

    before do
      load_card(text)
      ResolvePermanent("Parsed Pact", owner: p1)
    end

    def upkeep!
      current_turn.untap!
      current_turn.upkeep!
      game.settle!
    end

    def next_own_turn! = 2.times { game.next_turn }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "never offers a mode twice, and the last one loses the game" do
      upkeep!
      expect(game.choices.first.choices).to eq([0, 1, 2, 3])
      expect { game.resolve_choice!(mode: 2) }.to change { p1.hand.count }.by(2)

      next_own_turn!
      upkeep!
      expect(game.choices.first.choices).to eq([0, 1, 3])
      game.resolve_choice!(mode: 0)
      game.resolve_choice!(target: p2)
      expect(p2.life).to eq(16)
      expect(p1.life).to eq(24)

      next_own_turn!
      upkeep!
      expect(game.choices.first.choices).to eq([1, 3])
      expect { game.choices.first.resolve!(mode: 2) }.to raise_error(ArgumentError)
      game.resolve_choice!(mode: 1)
      expect(game.choices.size).to eq(2)
      2.times { game.resolve_choice!(card: p2.hand.cards.first) }

      next_own_turn!
      upkeep!
      expect(game.choices.first.choices).to eq([3])
      game.skip_choice!
      expect(p1).to be_lost
    end
  end
end
