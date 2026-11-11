# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ or another <creature/Type> you control dies" do
  include CardParserHelpers
  include_context "two player game"

  describe "Vengeful Bloodwitch" do
    let(:text) do
      "Parsed Vengeful Bloodwitch {1}{B}\nCreature — Vampire Warlock\n" \
        "Whenever this creature or another creature you control dies, target opponent loses 1 life and you gain 1 life.\n1/1\n"
    end

    before { load_card(text) }

    let!(:witch) { ResolvePermanent("Parsed Vengeful Bloodwitch", owner: p1) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "drains when another creature you control dies" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      bears.destroy!
      game.settle!
      expect(p2.life).to eq(19)
      expect(p1.life).to eq(21)
    end

    it "drains when it dies itself" do
      witch.destroy!
      game.settle!
      expect(p2.life).to eq(19)
      expect(p1.life).to eq(21)
    end

    it "ignores an opponent's creature dying" do
      bears = ResolvePermanent("Grizzly Bears", owner: p2)
      bears.destroy!
      game.settle!
      expect(p2.life).to eq(20)
      expect(p1.life).to eq(20)
    end
  end

  describe "Kalastria Highborn" do
    let(:text) do
      "Parsed Kalastria Highborn {B}{B}\nCreature — Vampire Shaman\n" \
        "Whenever this creature or another Vampire you control dies, you may pay {B}. If you do, target player loses 2 life and you gain 2 life.\n2/2\n"
    end

    before { load_card(text) }

    let!(:highborn) { ResolvePermanent("Parsed Kalastria Highborn", owner: p1) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "drains the chosen player when it dies and {B} is paid" do
      p1.add_mana(black: 1)
      highborn.destroy!
      game.settle!
      game.resolve_choice!
      game.resolve_choice!(target: p2)
      expect(p2.life).to eq(18)
      expect(p1.life).to eq(22)
    end

    it "triggers for another Vampire you control" do
      p1.add_mana(black: 1)
      vampire = ResolvePermanent("Vampire Nighthawk", owner: p1)
      vampire.destroy!
      game.settle!
      game.resolve_choice!
      game.resolve_choice!(target: p2)
      expect(p2.life).to eq(18)
    end

    it "does nothing when declined" do
      p1.add_mana(black: 1)
      highborn.destroy!
      game.settle!
      game.skip_choice!
      expect(game.choices).to be_empty
      expect(p2.life).to eq(20)
      expect(p1.life).to eq(20)
    end

    it "ignores a non-Vampire creature" do
      p1.add_mana(black: 1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      bears.destroy!
      game.settle!
      expect(game.choices).to be_empty
    end
  end
end
