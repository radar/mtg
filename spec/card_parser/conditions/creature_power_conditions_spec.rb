# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Beginning-of-combat triggers with creature power conditions" do
  include CardParserHelpers
  include_context "two player game"

  def begin_combat
    go_to_main_phase!
    current_turn.beginning_of_combat!
    game.settle!
  end

  context "if you control another creature with power 4 or greater (Nessian Hornbeetle)" do
    let(:text) do
      "Parsed Hornbeetle {1}{G}\nCreature — Insect\n" \
        "At the beginning of combat on your turn, if you control another creature with power 4 or greater, " \
        "put a +1/+1 counter on this creature.\n2/2\n"
    end

    before { load_card(text) }

    let!(:beetle) { ResolvePermanent("Parsed Hornbeetle", owner: p1) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "gets a counter with another 4-power creature" do
      ResolvePermanent("Onakke Ogre", owner: p1)
      begin_combat
      expect(beetle.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
    end

    it "gets nothing with only small creatures" do
      ResolvePermanent("Grizzly Bears", owner: p1)
      begin_combat
      expect(beetle.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(0)
    end

    it "doesn't count itself" do
      beetle.add_counter(Magic::Counters::Plus1Plus1, amount: 2)
      begin_combat
      expect(beetle.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(2)
    end
  end

  context "if creatures you control have total power 8 or greater (Surrak, the Hunt Caller)" do
    let(:text) do
      "Parsed Surrak {2}{G}{G}\nLegendary Creature — Human Warrior\n" \
        "Formidable — At the beginning of combat on your turn, if creatures you control have total power 8 or greater, " \
        "target creature you control gains haste until end of turn.\n5/4\n"
    end

    before { load_card(text) }

    let!(:surrak) { ResolvePermanent("Parsed Surrak", owner: p1) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "gives haste when the total power is 8" do
      ogre = ResolvePermanent("Onakke Ogre", owner: p1, summoning_sick: true)
      begin_combat
      game.resolve_choice!(target: ogre)
      expect(ogre.haste?).to be(true)
    end

    it "does nothing below 8 total power" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1, summoning_sick: true)
      begin_combat
      expect(game.choices).to be_empty
      expect(bears.haste?).to be(false)
    end
  end
end
