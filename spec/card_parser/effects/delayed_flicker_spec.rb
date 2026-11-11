# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Exile another target creature ... Return it to the battlefield ... at the beginning of the next end step." do
  include CardParserHelpers
  include_context "two player game"

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  def named(player, name) = player.creatures.select { _1.name == name }

  describe "you control, under its owner's control (Kykar)" do
    let(:text) do
      "Parsed Kykar Flicker {2}{W}{U}\nLegendary Creature — Bird Wizard\nFlying\n" \
        "Whenever you cast a noncreature spell, choose one —\n" \
        "• Exile another target creature you control. Return that card to the battlefield under its owner's control at the beginning of the next end step.\n" \
        "• Create a 1/1 white Spirit creature token with flying.\n3/4\n"
    end

    let!(:kykar) { load_card(text) && ResolvePermanent("Parsed Kykar Flicker", owner: p1) }
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

    before { go_to_main_phase! }

    def cast_bolt!
      p1.add_mana(red: 1)
      p1.cast(card: Card("Lightning Bolt", owner: p1)) { _1.pay_mana(red: 1).targeting(p2) }
      game.stack.resolve!
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "exiles your other creature and returns it at the next end step" do
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)
      cast_bolt!
      expect(game.choices.first.choices).to eq([0, 1])
      game.resolve_choice!(mode: 0)

      expect(bears.zone).to be_nil
      expect(theirs.zone).to be_battlefield
      expect(kykar.zone).to be_battlefield
      expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")

      end_step!
      expect(named(p1, "Grizzly Bears").size).to eq(1)
      expect(game.exile.cards).to be_empty
    end

    it "does not bring back a token" do
      cast_bolt!
      game.resolve_choice!(mode: 1)
      bears.destroy!
      game.settle!
      cast_bolt!
      game.resolve_choice!(mode: 0)
      expect(named(p1, "Spirit")).to be_empty

      end_step!
      expect(named(p1, "Spirit")).to be_empty
    end
  end

  describe "you own, under your control (Charming Prince)" do
    let(:text) do
      "Parsed Prince {1}{W}\nCreature — Human Noble\nWhen this creature enters, choose one —\n" \
        "• Scry 2.\n• You gain 3 life.\n" \
        "• Exile another target creature you own. Return it to the battlefield under your control at the beginning of the next end step.\n2/2\n"
    end

    before { load_card(text) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "offers only creatures you own, and returns the chosen one under your control" do
      mine = ResolvePermanent("Grizzly Bears", owner: p1)
      elves = ResolvePermanent("Llanowar Elves", owner: p1)
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)
      prince = ResolvePermanent("Parsed Prince", owner: p1)
      game.resolve_choice!(mode: 2)

      expect(game.choices.first.choices).to contain_exactly(mine, elves)
      expect(game.choices.first.choices).not_to include(theirs, prince)
      game.resolve_choice!(target: elves)
      expect(elves.zone).to be_nil

      end_step!
      returned = named(p1, "Llanowar Elves")
      expect(returned.size).to eq(1)
      expect(returned.first.controller).to eq(p1)
    end

    it "gains 3 life with the second mode" do
      ResolvePermanent("Parsed Prince", owner: p1)
      game.resolve_choice!(mode: 1)
      expect(p1.life).to eq(23)
    end
  end
end
