# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Targets of one of two colours" do
  include_context "two player game"
  include CardParserHelpers

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) } # green
  let!(:nighthawk) { ResolvePermanent("Vampire Nighthawk", owner: p2) } # black

  before { go_to_main_phase! }

  describe "Destroy target green or white creature. (Deathmark)" do
    let(:text) { "Parsed Deathmark {B}\nSorcery\nDestroy target green or white creature.\n" }
    let!(:card_class) { load_card(text) }
    let(:card) { Card("Parsed Deathmark", owner: p1) }

    def cast_at(target)
      p1.hand.add(card)
      p1.add_mana(black: 1)
      p1.cast(card:) do |action|
        action.pay_mana(black: 1)
        action.targeting(target)
      end
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "destroys a green creature" do
      cast_at(bears)
      game.stack.resolve!
      game.settle!

      expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
    end

    it "cannot target a black creature" do
      expect { cast_at(nighthawk) }.to raise_error(StandardError)
      expect(nighthawk.zone).to be_battlefield
    end
  end

  describe "Exile target creature or planeswalker that's black or red. Scry 1. (Devout Decree)" do
    let(:text) do
      "Parsed Devout Decree {1}{W}\nSorcery\nExile target creature or planeswalker that's black or red. Scry 1.\n"
    end
    let!(:card_class) { load_card(text) }
    let(:card) { Card("Parsed Devout Decree", owner: p1) }

    def cast_at(target)
      p1.hand.add(card)
      p1.add_mana(white: 2)
      p1.cast(card:) do |action|
        action.pay_mana(white: 1, generic: { white: 1 })
        action.targeting(target)
      end
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "exiles a black creature, then scries 1" do
      cast_at(nighthawk)
      game.stack.resolve!

      expect(game.exile.cards.map(&:name)).to include("Vampire Nighthawk")
      expect(game.choices.last).to be_a(Magic::Choice::Scry)
    end

    it "cannot target a green creature" do
      expect { cast_at(bears) }.to raise_error(StandardError)
    end
  end
end
